# PR #24 — Tell the sender when an external send failed

**Author:** timujinne · **Reviewer:** Claude · **Reviewed:** 2026-12-07 (open, head `1421a64`) · **Verdict:**
approve after two changes on the branch

The PR is still open and its branch is in the author's fork. I applied none of the findings below: they are for the
branch. The base differs from `main` only in `mix.lock`. With the diff applied to `main`,
`external_send_test.exs` and `phoenix_kit_inbox_test.exs` pass: 88 tests, 0 failures, against core 3.11.0.

## Checked and fine

- **Only failures recorded in this attempt notify.** `record_outcome/3` returns `:failed` only when the
  `pending → failed` `update_all` moved at least one row and the result was an error. A send that went out says
  `:recorded`, and so does a row another attempt already took. An outcome that could not be written says
  `:unrecorded` and tells nobody, which is right: it may have gone out. A retry claims `failed` rows in one
  `UPDATE … RETURNING`, so two retries cannot both tell.
- **Who is told.** The person told is whoever made the attempt (`attempt_user/1`, from the scope's user). That is
  the sender, or the writer who pressed "Send again". It falls back to `sender_user_uuid`. `actor_uuid: nil` is
  needed: core does not notify a user of their own action. Nobody else with access to a shared mailbox is told,
  which is the stated design.
- **Nothing private in the activity.** The metadata holds the subject, which is the same as `inbox.message_received`
  stores, plus the text and the link. It has no address and no transport answer, in line with `ExternalReason`. The
  test checks for the relay host, the address and the word "refused".
- **The link** is `Paths.message_path/3` for the sending mailbox, in the reader's locale. The host's
  `notification_link` is not applied, because that hook is about readers of received mail. A sender who has since
  lost the mailbox gets a link that `InboxLive` sends to their personal mailbox, not an error.
- **Order.** The notification is logged before the broadcast, so a page that reacts to
  `{:inbox_external_updated, _}` finds it. `log_send_failed/2` rescues *and* catches, so a failure cannot cost the
  pages their update.
- **A type of its own.** Core's channel routing is per type, so a separate `inbox_undelivered` stays on when
  "Inbox" is muted. Core accepts any key without a `.`. A sub-type of `inbox` would be muted with its parent, which
  is not what this PR wants.

## Findings

### IMPROVEMENT - MEDIUM — The new type's label and description are shown in English to everyone

Core shows a type's `:label` and `:description` through `PhoenixKit.Notifications.Types.translate/2`, with
`Gettext.gettext(type[:gettext_backend] || PhoenixKitWeb.Gettext, text)`. Without `gettext_backend:`, "Undelivered
email" and "An email you sent to outside addresses was not delivered" are looked up in core's catalogue, which does
not have them. An `et` or `ru` user sees them in English on their notification settings page. The PR translates the
notification text but not this line. The existing "Inbox" / "New messages in your mailboxes" type has had the same
gap since before this PR.

Fix on the branch, for both types: add `gettext_backend: PhoenixKitInbox.Gettext` and wrap the label and
description in `gettext_noop/1`. That puts them in `default.pot` through `mix gettext.extract --merge`, after which
`et` and `ru` need filling in (`gettext_catalogue_test.exs` enforces this). `gettext_backend:` is in core since 3.0,
below the 3.5.0 floor.

### IMPROVEMENT - MEDIUM — AGENTS.md is out of date with the change

- "Critical Conventions" says the module key `"inbox"` is the same across `module_key/0`, …, **the notification
  type key** …. There are now two keys: say `inbox` and `inbox_undelivered`.
- The "Outbound mail" / external recipients paragraph should say that a failed attempt (rows moved to `failed`
  now) logs `inbox.send_failed` for the user who made it, and that an unrecorded outcome tells nobody. A later change
  to `finish/4` or `record_outcome/3` needs to know that their return value now drives a notification.

## Left as is

### NITPICK — The `:not_started` path writes the activity in the caller's process

When the task supervisor refuses the task, `finish/4` runs in the sending process. If a host calls `send_message/4`
inside its own transaction, `Activity.log` joins that transaction. A failing insert there would abort the host's
transaction even though the error is rescued. `record_outcome/3` already does the same on this path, so the PR adds
no new exposure. It needs a supervisor that is down and a host transaction around the send. Not worth a change.

### NITPICK — A send still pending after 15 minutes is never reported

The PR says so and leaves it out on purpose, since it needs a periodic job. I agree.
