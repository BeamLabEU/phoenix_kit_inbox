defmodule PhoenixKitInboxTest do
  use ExUnit.Case, async: true

  @moduledoc """
  Module-contract tests: the callbacks PhoenixKit's discovery, routing, and
  permissions machinery reads at startup. These are pure — no DB — so they run
  even when the test database is absent.
  """

  alias PhoenixKit.Dashboard.Tab
  alias PhoenixKit.Users.Permissions

  test "module_key is the lowercase underscore key used everywhere" do
    assert PhoenixKitInbox.module_key() == "inbox"
  end

  test "module_name is the human-readable label" do
    assert PhoenixKitInbox.module_name() == "Inbox"
  end

  test "the module, Hex package and latest changelog entry agree on the version" do
    version = PhoenixKitInbox.version()
    assert version == "0.8.0"
    assert version == Mix.Project.config()[:version]

    changelog = File.read!(Path.expand("../CHANGELOG.md", __DIR__))

    assert [_, ^version] =
             Regex.run(~r/^## (\S+) - \d{4}-\d{2}-\d{2}$/m, changelog)
  end

  test "permission_metadata key matches module_key (validated by core at startup)" do
    metadata = PhoenixKitInbox.permission_metadata()

    assert metadata.key == PhoenixKitInbox.module_key()
    assert is_binary(metadata.label)
    assert String.starts_with?(metadata.icon, "hero-")
    assert is_binary(metadata.description)
  end

  test "permission_metadata declares the send_external and manage_shared sub-permissions" do
    subs = PhoenixKitInbox.permission_metadata().sub_permissions

    assert Enum.map(subs, & &1.key) == ["send_external", "manage_shared"]

    for sub <- subs do
      assert sub.key =~ ~r/^[a-z][a-z0-9_]*$/
      assert is_binary(sub.label)
      assert is_binary(sub.description)
    end
  end

  test "core composes the sub-permissions under the inbox key" do
    assert Permissions.parent_key("inbox.manage_shared") == "inbox"
    assert Permissions.parent_key("inbox.send_external") == "inbox"
  end

  test "css_sources returns this OTP app so Tailwind scans our templates" do
    assert PhoenixKitInbox.css_sources() == [:phoenix_kit_inbox]
  end

  test "migration_module points at this module's own coordinator" do
    assert PhoenixKitInbox.migration_module() == PhoenixKitInbox.Migrations
    assert PhoenixKitInbox.Migrations.current_version() == 7
  end

  describe "admin_tabs/0" do
    setup do
      %{tabs: PhoenixKitInbox.admin_tabs()}
    end

    test "every tab is a Tab struct with a live_view and our permission", %{tabs: tabs} do
      assert length(tabs) == 4

      for tab <- tabs do
        assert %Tab{} = tab
        assert tab.permission == "inbox"
        assert match?({mod, _action} when is_atom(mod), tab.live_view)
      end
    end

    test "tab ids are unique and prefixed with :admin_inbox", %{tabs: tabs} do
      ids = Enum.map(tabs, & &1.id)

      assert ids == Enum.uniq(ids)
      assert Enum.all?(ids, &String.starts_with?(Atom.to_string(&1), "admin_inbox"))
    end

    test "paths use hyphens, never underscores", %{tabs: tabs} do
      for %Tab{path: path} <- tabs do
        refute String.contains?(path, "_")
      end
    end

    test "compose is hidden — reached from the New message button, not the sidebar", %{tabs: tabs} do
      compose = Enum.find(tabs, &(&1.id == :admin_inbox_compose))

      assert compose.visible == false
      assert compose.parent == :admin_inbox
    end

    test "subtabs hang off the parent tab", %{tabs: tabs} do
      subtabs = Enum.filter(tabs, &(&1.parent != nil))

      assert length(subtabs) == 3
      assert Enum.all?(subtabs, &(&1.parent == :admin_inbox))
    end

    test "the settings page is no longer a tab of the module's menu", %{tabs: tabs} do
      refute Enum.any?(tabs, &(&1.id == :admin_inbox_settings))
      refute Enum.any?(tabs, &(&1.live_view == {PhoenixKitInbox.Web.SettingsLive, :index}))
    end
  end

  describe "settings_tabs/0" do
    test "the mail settings are a page of core's Settings section" do
      assert [%Tab{} = tab] = PhoenixKitInbox.settings_tabs()

      assert tab.id == :admin_settings_inbox
      assert tab.parent == :admin_settings
      assert tab.path == "inbox"
      assert tab.permission == "inbox.manage_shared"
      assert tab.live_view == {PhoenixKitInbox.Web.SettingsLive, :index}
    end

    test "Paths.settings/0 points at the Settings section" do
      assert PhoenixKitInbox.Paths.settings() =~ "/admin/settings/inbox"
      assert PhoenixKitInbox.Paths.settings() =~ PhoenixKitInbox.Paths.settings_section()
    end

    # Core's Settings overview (`/admin/settings`) reads the tab's `metadata`.
    # The tab is gated by a sub-permission, which is no module's key, so the
    # overview finds no description for it anywhere else.
    test "core's Settings overview describes the page and finds it by what it changes" do
      alias PhoenixKitWeb.Live.Settings.Sections

      sections = fn ->
        Sections.from_tabs(PhoenixKitInbox.settings_tabs(),
          module_tab_ids: [:admin_settings_inbox],
          module_descriptions: %{}
        )
      end

      assert [%{id: :admin_settings_inbox, module?: true} = section] = sections.()
      assert section.description == "Mail inside the application and the shared senders"

      assert [
               %{msgid: "Mail inside the application", items: []},
               %{msgid: "Shared mail", items: [_ | _] = items}
             ] = section.groups

      assert "Who may send from it" in Enum.map(items, & &1.msgid)

      # By a technical word nobody translates, by a setting, by the page.
      assert [%{kind: :group, label: "Shared mail"} | _] = Sections.search(sections.(), "smtp")

      assert [%{kind: :item, label: "Name shown to recipients"} | _] =
               Sections.search(sections.(), "name shown")

      assert [%{kind: :section, label: "Mail"} | _] = Sections.search(sections.(), "mail")

      Gettext.with_locale(PhoenixKitInbox.Gettext, "ru", fn ->
        assert [%{description: "Почта внутри приложения и общие отправители"} = section] =
                 sections.()

        assert [%{label: "Почта внутри приложения"}, %{label: "Общая почта"}] = section.groups

        # In the reader's language, and by the English name on a Russian site.
        assert [%{label: "Общая почта"} | _] = Sections.search(sections.(), "общая")
        assert [%{label: "Общая почта"} | _] = Sections.search(sections.(), "shared mail")
      end)
    end

    # A label the page no longer shows would send a search to a setting that
    # is not there, and would be missing from the catalogues.
    test "every label of the overview's metadata is a string the settings page shows" do
      [%Tab{metadata: %{search: groups}}] = PhoenixKitInbox.settings_tabs()

      page =
        File.read!(Path.expand("../lib/phoenix_kit_inbox/web/settings_live.ex", __DIR__)) <>
          File.read!(Path.expand("../lib/phoenix_kit_inbox/web/identity_editor.ex", __DIR__))

      labels = Enum.flat_map(groups, fn group -> [group.label | Map.get(group, :items, [])] end)
      assert length(labels) == 6

      for label <- labels do
        assert page =~ ~s|gettext("#{label}")|,
               "the settings page does not show #{inspect(label)} (settings_tabs/0 metadata)"
      end
    end
  end

  test "notification_types actions match what Notify actually emits" do
    [type, undelivered] = PhoenixKitInbox.notification_types()

    assert type.key == "inbox"
    assert "inbox.message_received" in type.actions

    assert undelivered.key == "inbox_undelivered"
    assert undelivered.actions == ["inbox.send_failed"]
  end

  test "notification types are shown in the reader's language, through this module's catalogue" do
    alias PhoenixKit.Notifications.Types

    for type <- PhoenixKitInbox.notification_types() do
      assert type.gettext_backend == PhoenixKitInbox.Gettext
    end

    [type, undelivered] = PhoenixKitInbox.notification_types()

    Gettext.with_locale(PhoenixKitInbox.Gettext, "ru", fn ->
      assert Types.translate(undelivered, :label) == "Недоставленные письма"

      assert Types.translate(undelivered, :description) ==
               "Ваше письмо на внешние адреса не доставлено"

      assert Types.translate(type, :description) == "Новые письма в ваших ящиках"
    end)

    Gettext.with_locale(PhoenixKitInbox.Gettext, "et", fn ->
      assert Types.translate(undelivered, :label) == "Kohale toimetamata e-kiri"
    end)
  end

  test "enabled? degrades to false rather than raising when the DB is unavailable" do
    assert is_boolean(PhoenixKitInbox.enabled?())
  end
end
