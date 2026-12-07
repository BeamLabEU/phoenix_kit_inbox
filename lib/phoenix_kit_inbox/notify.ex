defmodule PhoenixKitInbox.Notify do
  @moduledoc """
  Side effects that fire after a message is delivered — activity logging,
  in-app notifications, and the optional email nudge — and the sender's
  notification of an external send that failed (`send_failed/2`).

  Everything here is **best effort**. A notification that fails must never
  unsend a message that is already committed, so every function rescues, logs,
  and returns. Callers ignore the return value.

  ## Where a notification leads

  A reader's in-app notification links to the message in their mailbox. A host
  whose readers may not open the Inbox pages (a client portal, say) sends them
  elsewhere:

      config :phoenix_kit_inbox, notification_link: {MyApp.Inbox, :notification_link}

  The function gets the `%Message{}`, the recipient `%Mailbox{}` and the
  reader's user uuid, once per reader, and returns the path the reader's
  browser opens — stored and followed as given, so a host with a URL prefix
  or locale segments builds it with `PhoenixKit.Utils.Routes.path/2` — or
  `nil` for the module's own link. Anything that is not a path on this site
  (`"/..."`, not `"//..."`, no control characters), or a function that
  raises, exits or throws, keeps the module's link.

  The email nudge still links to the Inbox pages: a host with such readers
  keeps nudges off.

  ## The email nudge

  Inbox is an internal messaging system: messages live in this app's tables and
  are read in this app's UI. But a user who isn't looking at the app won't know
  a message arrived, so a short "you have a new message" email can go to the
  recipient's real address. It is off unless **all** of these hold:

    * the `inbox_email_nudges_enabled` setting is on;
    * a nudge sender is set — a shared identity named by the
      `inbox_nudge_identity_uuid` setting (`PhoenixKitInbox.set_nudge_identity/2`),
      whose system integration still works. Without one there is no nudge:
      it never falls back to core's default integration;
    * external sending is open (`PhoenixKitInbox.Outbound`) — a nudge is
      external mail and goes through the same filter.

  The nudges of a message are sent in one task under the module's task
  supervisor, after the commit, so the sender never waits for SMTP. When
  `phoenix_kit_emails` runs, it logs them like any other send.
  """

  use Gettext, backend: PhoenixKitInbox.Gettext

  import Ecto.Query, only: [from: 2]

  require Logger

  alias PhoenixKit.Users.Auth.User
  alias PhoenixKit.Utils.RecipientLocale
  alias PhoenixKitInbox.External
  alias PhoenixKitInbox.Identities
  alias PhoenixKitInbox.Mailboxes
  alias PhoenixKitInbox.Outbound
  alias PhoenixKitInbox.Paths
  alias PhoenixKitInbox.Schemas.Mailbox
  alias PhoenixKitInbox.Schemas.Message

  @doc """
  Announces a sent message: one permanent `inbox.message_sent` activity for
  the send itself, one activity event per recipient (which core turns into
  that user's in-app notification), plus the email nudges.

  `counts` — `%{external: n, attachments: n}` — goes into the activity next
  to the number of internal recipients.

  `bcc` recipients are notified like anyone else — they just don't appear in
  anyone else's recipient list.
  """
  @spec message_sent(Message.t(), Mailbox.t(), [%{role: String.t(), mailbox: Mailbox.t()}], map()) ::
          :ok
  def message_sent(%Message{} = message, %Mailbox{} = sender, recipients, counts \\ %{}) do
    log_sent(message, length(recipients), counts)

    Enum.each(recipients, fn %{mailbox: recipient_mailbox} ->
      notify_recipient(message, sender, recipient_mailbox)
    end)

    send_email_nudges(message, sender, recipients)
    :ok
  end

  @doc """
  Logs the `inbox.message_sent` activity of a message the host recorded
  (`Messages.record_sent/4`) — it has no internal recipients to notify.
  """
  @spec message_recorded(Message.t(), map()) :: :ok
  def message_recorded(%Message{} = message, counts) do
    log_sent(message, 0, counts)
    :ok
  end

  @doc """
  Tells the user whose send failed: an `inbox.send_failed` activity that core
  turns into their in-app notification, leading to the message in the
  sending mailbox — where the reason and, when a retry is on offer, "Retry"
  are. Without it a failure shows only on the Inbox pages (the Outbox badge),
  which the sender may have left.

  `user_uuid` is whoever made the attempt (the sender, or the writer who
  retried); with none, the message's sender. The activity has no actor: the
  send runs in a task, and core notifies nobody of their own action. Its
  metadata carries the subject and no address or transport answer.

  A send whose outcome could not be recorded stays pending and tells nobody
  — it may have gone out.
  """
  @spec send_failed(Message.t(), String.t() | nil) :: :ok
  def send_failed(%Message{} = message, user_uuid \\ nil) do
    case user_uuid || message.sender_user_uuid do
      nil -> :ok
      target -> log_send_failed(message, to_string(target))
    end

    :ok
  end

  defp log_send_failed(message, target_uuid) do
    if Code.ensure_loaded?(PhoenixKit.Activity) do
      locale = user_locale(target_uuid)

      PhoenixKit.Activity.log(%{
        action: "inbox.send_failed",
        module: "inbox",
        mode: "auto",
        actor_uuid: nil,
        resource_type: "inbox_message",
        resource_uuid: message.uuid,
        target_uuid: target_uuid,
        metadata: %{
          "subject" => message.subject,
          "notification_text" => send_failed_text(message, locale),
          "notification_icon" => "hero-exclamation-triangle",
          "notification_link" =>
            Paths.message_path(message.sender_mailbox_uuid, message.uuid, locale: locale)
        }
      })
    end
  rescue
    e ->
      Logger.warning("[Inbox] activity logging failed: #{Exception.message(e)}")
      :error
  catch
    # Called between a send's outcome and its broadcast (in the send task,
    # or in the sender's process when the task could not start): an exit or
    # a throw here must not cost the pages their update.
    kind, reason ->
      Logger.warning("[Inbox] activity logging failed: #{Exception.format_banner(kind, reason)}")
      :error
  end

  defp send_failed_text(message, locale) do
    RecipientLocale.in_locale(locale, fn ->
      subject =
        case message.subject do
          nil -> gettext("(no subject)")
          "" -> gettext("(no subject)")
          subject -> subject
        end

      gettext("Not delivered: %{subject}", subject: subject)
    end)
  end

  # The audit line for "this user sent a message": kept forever, and therefore
  # free of personal data — counts only, no subject, no addresses (those live
  # in the module's own tables, see `Messages.send_message/4`). No target, so
  # it notifies nobody.
  defp log_sent(message, internal, counts) do
    if Code.ensure_loaded?(PhoenixKit.Activity) do
      PhoenixKit.Activity.log(%{
        action: "inbox.message_sent",
        module: "inbox",
        mode: "auto",
        actor_uuid: message.sender_user_uuid,
        resource_type: "inbox_message",
        resource_uuid: message.uuid,
        target_uuid: nil,
        permanent: true,
        metadata: %{
          "internal_recipients" => internal,
          "external_recipients" => Map.get(counts, :external, 0),
          "attachments" => Map.get(counts, :attachments, 0)
        }
      })
    end
  rescue
    e ->
      Logger.warning("[Inbox] activity logging failed: #{Exception.message(e)}")
      :error
  end

  defp notify_recipient(message, sender, recipient_mailbox) do
    reader_uuids = readers(recipient_mailbox)
    locales = reader_locales(reader_uuids)

    Enum.each(reader_uuids, fn reader ->
      log_activity(message, sender, recipient_mailbox, reader, Map.fetch!(locales, reader))
    end)
  end

  # Everyone who reads the mailbox: its owner and, for a shared one, every
  # grantee — each grant is at least "read". An ownerless mailbox (its user
  # was deleted) has nobody left to tell.
  defp readers(%Mailbox{kind: "shared"} = mailbox) do
    grantees = mailbox.uuid |> Mailboxes.list_grants() |> Enum.map(& &1.user_uuid)

    [mailbox.owner_uuid | grantees] |> Enum.reject(&is_nil/1) |> Enum.uniq()
  rescue
    e ->
      Logger.warning("[Inbox] could not list mailbox readers: #{Exception.message(e)}")
      Enum.reject([mailbox.owner_uuid], &is_nil/1)
  end

  defp readers(%Mailbox{owner_uuid: nil}), do: []
  defp readers(%Mailbox{owner_uuid: owner_uuid}), do: [owner_uuid]

  # ── activity / in-app notification ──────────────────────────────────────────

  # The canonical PhoenixKit pattern: you never write to the notifications
  # table. You log an activity with a `target_uuid`, and core turns it into that
  # user's notification (when target_uuid != actor_uuid).
  defp log_activity(message, sender, recipient_mailbox, target_uuid, locale) do
    if Code.ensure_loaded?(PhoenixKit.Activity) do
      PhoenixKit.Activity.log(%{
        action: "inbox.message_received",
        module: "inbox",
        mode: "auto",
        actor_uuid: message.sender_user_uuid,
        resource_type: "inbox_message",
        resource_uuid: message.uuid,
        target_uuid: target_uuid,
        metadata: %{
          "subject" => message.subject,
          "sender_mailbox" => sender.name,
          "notification_text" => notification_text(message, sender, locale),
          "notification_icon" => "hero-envelope",
          "notification_link" =>
            notification_link(message, recipient_mailbox, target_uuid, locale)
        }
      })
    end
  rescue
    e ->
      Logger.warning("[Inbox] activity logging failed: #{Exception.message(e)}")
      :error
  end

  # Where the reader's notification leads: the message in the mailbox, or
  # where the host's `:notification_link` sends this reader. Anything but a
  # path on this site keeps the module's link, and so does a hook that fails —
  # the notification itself must still be written.
  defp notification_link(message, recipient_mailbox, reader_uuid, locale) do
    default = Paths.message_path(recipient_mailbox.uuid, message.uuid, locale: locale)

    case Application.get_env(:phoenix_kit_inbox, :notification_link) do
      {mod, fun} when is_atom(mod) and is_atom(fun) ->
        host_link(mod, fun, [message, recipient_mailbox, reader_uuid], default)

      _ ->
        default
    end
  end

  defp host_link(mod, fun, args, default) do
    case apply(mod, fun, args) do
      nil ->
        default

      answer ->
        if local_path?(answer) do
          answer
        else
          Logger.warning(
            "[Inbox] notification_link answered no path on this site, keeping the module's link: " <>
              inspect(answer, printable_limit: 200)
          )

          default
        end
    end
  catch
    kind, reason ->
      Logger.warning(
        "[Inbox] notification_link failed, keeping the module's link: " <>
          Exception.format_banner(kind, reason)
      )

      default
  end

  # A path on this site: a browser opens "//host", "/\\host" and a path with
  # a tab or newline after the slash as another site's address, so no control
  # character is allowed anywhere.
  defp local_path?("/" <> rest) do
    not String.starts_with?(rest, ["/", "\\"]) and
      not String.match?(rest, ~r/[\x00-\x1f\x7f]/)
  end

  defp local_path?(_answer), do: false

  # Stored with the notification, so it is rendered once, in the language of
  # the person it is for — not of whoever happens to be sending.
  defp notification_text(message, sender, locale) do
    RecipientLocale.in_locale(locale, fn ->
      subject =
        case message.subject do
          nil -> gettext("(no subject)")
          "" -> gettext("(no subject)")
          subject -> subject
        end

      "#{sender.name}: #{subject}"
    end)
  end

  # The locale each reader reads in, from one query for all of them: their
  # saved preference, else the site's default.
  defp reader_locales(user_uuids) do
    users =
      from(u in User, where: u.uuid in ^user_uuids)
      |> PhoenixKit.RepoHelper.repo().all()
      |> Map.new(&{&1.uuid, &1})

    Map.new(user_uuids, fn uuid -> {uuid, RecipientLocale.for_rendering(users[uuid])} end)
  rescue
    e ->
      Logger.debug("[Inbox] reader locale lookup failed: #{Exception.message(e)}")
      Map.new(user_uuids, &{&1, RecipientLocale.for_rendering(nil)})
  end

  # The nudge's recipient, when it is one person: the owner of a personal mailbox.
  defp user_locale(user_uuid) do
    user = if is_binary(user_uuid), do: PhoenixKit.RepoHelper.repo().get(User, user_uuid)
    RecipientLocale.for_rendering(user)
  rescue
    e ->
      Logger.debug("[Inbox] reader locale lookup failed: #{Exception.message(e)}")
      RecipientLocale.for_rendering(nil)
  end

  defp mailbox_locale(%Mailbox{kind: "user", owner_uuid: owner_uuid}), do: user_locale(owner_uuid)
  defp mailbox_locale(_mailbox), do: user_locale(nil)

  # ── email nudge ─────────────────────────────────────────────────────────────

  defp send_email_nudges(message, sender, recipients) do
    with {:ok, identity} <- nudge_sender(),
         [_ | _] = nudges <- nudge_targets(recipients) do
      External.start_task(fn -> deliver_nudges(nudges, message, sender, identity) end)
    end
  rescue
    e ->
      Logger.warning("[Inbox] email nudge failed: #{Exception.message(e)}")
      :error
  end

  defp deliver_nudges(nudges, message, sender, identity) do
    Enum.each(nudges, fn {address, mailbox} ->
      deliver_nudge(address, message, sender, mailbox, identity)
    end)
  end

  # The identity the setting names, if nudges are on, external mail is open
  # and the identity still works — else no nudge at all.
  defp nudge_sender do
    with true <- PhoenixKitInbox.email_nudges_enabled?(),
         uuid when is_binary(uuid) <- PhoenixKitInbox.nudge_identity_uuid(),
         :ok <- Outbound.check_open(),
         {:ok, identity} <- Identities.resolve_system(uuid) do
      {:ok, identity}
    else
      _ -> :none
    end
  end

  defp nudge_targets(recipients) do
    Enum.flat_map(recipients, fn %{mailbox: mailbox} ->
      case nudge_address(mailbox) do
        address when is_binary(address) -> [{address, mailbox}]
        nil -> []
      end
    end)
  end

  @doc """
  Where the email nudge for `mailbox` goes: the owner's **current** login
  email for a personal mailbox (its `address` is a snapshot taken when it
  was created), the `address` of a shared one. `nil` when there is none.
  """
  @spec nudge_address(Mailbox.t()) :: String.t() | nil
  def nudge_address(%Mailbox{kind: "user", owner_uuid: owner_uuid}) when is_binary(owner_uuid) do
    case PhoenixKit.RepoHelper.repo().get(User, owner_uuid) do
      %User{email: email} when is_binary(email) and email != "" -> email
      _ -> nil
    end
  end

  def nudge_address(%Mailbox{kind: "user"}), do: nil

  def nudge_address(%Mailbox{address: address}) when is_binary(address) and address != "",
    do: address

  def nudge_address(_), do: nil

  defp deliver_nudge(address, message, sender, recipient_mailbox, identity) do
    # The nudge runs in a task with no locale of its own: it is written in the
    # recipient's language (a shared mailbox has no one person — the site's).
    email =
      RecipientLocale.in_locale(mailbox_locale(recipient_mailbox), fn ->
        nudge_email(address, message, sender, recipient_mailbox, identity)
      end)

    email
    |> Outbound.deliver(%{
      kind: :nudge,
      integration_uuid: identity.integration_uuid,
      user_uuid: message.sender_user_uuid && to_string(message.sender_user_uuid),
      message_uuid: to_string(message.uuid),
      identity_uuid: identity.identity_uuid
    })
    |> case do
      {:ok, _} -> :ok
      {:error, reason} -> Logger.info("[Inbox] email nudge not sent: #{inspect(reason)}")
    end
  rescue
    e -> Logger.warning("[Inbox] email nudge failed: #{Exception.message(e)}")
  end

  defp nudge_email(address, message, sender, recipient_mailbox, identity) do
    subject = message.subject || gettext("(no subject)")

    body =
      Enum.join(
        [
          gettext("%{sender} sent you a message.", sender: sender.name),
          gettext("Subject: %{subject}", subject: subject),
          gettext("Read it: %{url}",
            url: Paths.inbox(mailbox: recipient_mailbox.uuid, message: message.uuid)
          )
        ],
        "\n\n"
      ) <> "\n"

    Swoosh.Email.new()
    |> Swoosh.Email.to(address)
    |> Swoosh.Email.from({identity.from_name, identity.from_address})
    |> Swoosh.Email.subject(gettext("New message: %{subject}", subject: subject))
    |> Swoosh.Email.text_body(body)
  end

  @doc """
  Whether the email nudge is wired up — a nudge sender is set and external
  sending is open — for a host's settings UI to explain why the toggle does or
  doesn't do anything on this host.
  """
  @spec email_nudges_available?() :: boolean()
  def email_nudges_available?,
    do: PhoenixKitInbox.nudge_identity_uuid() != nil and Outbound.open?()

  @doc """
  Names of recipients with no email address on file — for callers that want to
  warn "these people won't get an email nudge" before sending, rather than
  discovering it in the logs afterwards.
  """
  @spec unaddressable(list()) :: [String.t()]
  def unaddressable(recipients) do
    recipients
    |> Enum.filter(fn %{mailbox: mailbox} -> is_nil(nudge_address(mailbox)) end)
    |> Enum.map(fn %{mailbox: mailbox} -> mailbox.name end)
  end
end
