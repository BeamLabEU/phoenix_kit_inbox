# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## 0.8.1 - 2027-01-01

### Changed

- **Core floor raised to `>= 3.14.1 and < 4.0.0`** (was `>= 3.12.0`). A host on an older core updates core together with this release.
- JSON goes through Elixir's built-in `JSON` instead of Jason.

### Fixed

- **The letters typed into a recipient field go away once a suggestion is picked** (#25). They stayed after the new recipient, and the next search ran with them. A pick from the host's own lists clears them too; a pick that added nobody leaves the text and its message alone.

## 0.8.0 - 2026-12-12

PhoenixKit 3.12.0 is the minimum core. PR #24 and its review fixes.

### Upgrade notes

- **Core pin raised: `>= 3.12.0 and < 4.0.0`** (was `>= 3.5.0`). A host on an
  older core updates both together: `mix deps.update phoenix_kit phoenix_kit_inbox`,
  then `mix phoenix_kit.update` for core's own migrations (V239 in 3.12.0).
- No migration of this module (still V07).
- **A second notification type, "Undelivered email"** (`inbox_undelivered`),
  on by default: people can mute it on their notification settings without
  muting new messages.

### Added

- **The sender is told when an email to outside addresses was not delivered**
  (PR #24). A failed external send showed only on the Inbox pages (the Outbox
  badge, the letter's "not delivered" state); a sender who had left them
  learned nothing. The send now logs an `inbox.send_failed` activity for the
  person who made the attempt (the sender, or the writer who pressed "Retry"),
  which core turns into their notification, in-app and on the channels they
  chose. It leads to the message in the sending mailbox, where the reason and
  "Retry" are. Only when this attempt wrote the rows as failed: a send that
  went, rows another attempt took, and an outcome that could not be recorded
  (it may have gone out) tell nobody. The notification carries the subject
  only: no address, nothing of the mail server's answer. Not covered: a send
  still pending after 15 minutes.
- **The Mail settings page is on core's Settings overview with a sentence, and
  the overview's search finds it by what it changes** ("shared mail", "smtp",
  "who may send from it"; core 3.11). The tab is gated by `inbox.manage_shared`,
  a sub-permission, so the overview had no description for it. The page's
  header shows the Settings section, with core's ▾ to the other sections.
- **Typing a letter while the connection is down asks before the page is
  left** (the compose page; core 3.12's unsent-work guard). When the
  connection is back LiveView sends the form again and the question goes.
- `PhoenixKitInbox.Paths.settings_section/0`.

### Changed

- **Confirmations open core's dialog with the action on its button** (core
  3.12's `confirm_attrs/2`): "Delete forever", "Delete", "Discard draft",
  "Archive" instead of a generic "Confirm", and a red button for what cannot
  be undone (a message deleted for good, a sender, a signature, a draft).
- Dependencies updated in `mix.lock` (development and tests only; a host
  resolves its own): the suite runs against core 3.12.0.
- Documentation and messages no longer describe cores older than the floor:
  the "older core" notes on the scope refresh and the Content-Security-Policy
  helper are gone, and the log line of a core without hidden libraries names
  3.5.0.

### Fixed

- **The "Inbox" notification type was shown in English to every reader.** It
  and the new "Undelivered email" name this module's catalogue, so core's
  notification settings show them in Estonian and Russian too.
- **An open recipient menu of the compact compose form lost its search and tab
  on a refresh.** A scope refresh, an access change or new recipient sources
  asked the menu again with an empty search, so it listed everyone under a
  field that still showed the typed text. It is now asked again with its own
  search and tab.
- **Switching the compose form out of the compact layout kept the menu's
  search** as a filter on the default picker, which has no search field to
  show or clear it.
- **A parent that returned to the draft the form already holds during a send**
  left the retext it had offered by `letter_key` queued, so the form was
  retexted once the send ended.
- Returning to the original `letter_key` with a different template during a
  send now cancels the queued letter. The form stays on the sent message
  after success and applies the new template if the send fails.
- The embedded compose form now ignores delayed clicks from a previous
  draft that could add the wrong recipient or remove a recipient or file
  from the new draft.
- `mix test.setup` and `mix test.reset` now select the test environment
  automatically so Mix can load the test repository.

## 0.7.1 - 2026-11-29

The module works under a nonce-based Content-Security-Policy
(`script-src 'self' 'nonce-…'`), issue #23.

### Upgrade notes

- No migration. Core pin unchanged (`>= 3.5.0 and < 4.0.0`).
- **The module now ships JavaScript** (`priv/static/assets/phoenix_kit_inbox.js`,
  declared by `js_sources/0`). It reaches the page in `phoenix_kit_modules.js`,
  which core's `:phoenix_kit_js_sources` compiler builds and the installer adds
  to the root layout. A host that never set that up has to
  (`mix phoenix_kit.update`), on every page that carries the compose form:
  without the file a click on a recipient suggestion can miss, because the
  field loses the focus first.
- **The Mail settings page (`/dashboard/inbox-settings`) now draws core's user
  dashboard shell** instead of the host's layout chrome (PR #22). A host that
  styled this page through its own layout sees core's header and sidebar there,
  as on core's other `/dashboard/…` pages.

### Fixed

- **Mail settings page without header and sidebar** (PR #22). The page went
  through `LayoutWrapper.app_layout`, which gives the admin shell to admin paths
  only and hands `/dashboard/…` to the host's layout, so a host whose layout is
  a bare `<main>` showed it with no navigation. It now renders
  `PhoenixKitWeb.Layouts.dashboard`, like core's own dashboard pages.

### Changed

- Dependencies updated in `mix.lock` (development and tests only; a host
  resolves its own): `db_connection` 2.10.3, which clears the advisory
  `mix hex.audit` reported for 2.10.2, and the suite now runs against core
  3.10.0.

- **No inline event handler is left.** The recipient suggestions and the rows
  of the recipient picker said `onmousedown="event.preventDefault()"`, which a
  policy without `'unsafe-inline'` blocks. They now carry `data-pki-keep-focus`,
  and one delegated `mousedown` listener in the module's own JavaScript does
  the same, on the published core as well.

### Added

- `test/phoenix_kit_inbox/web/csp_inline_tags_test.exs` fails on an inline event
  handler, or an inline `<script>`/`<style>` without a nonce, in `lib/` or the
  JavaScript file. The file's own tests (`test/js/`) run under `mix test`.

## 0.7.0 - 2026-11-23

PRs #19–#21 and their review fixes.

### Upgrade notes

- No new migration. Core pin unchanged (`>= 3.5.0 and < 4.0.0`).
- **New switch for mail inside the application** (`inbox_internal_enabled`,
  default on, or `config :phoenix_kit_inbox, internal_mail_default:`). Off,
  every email address is an outside address and `@name` addresses are refused.

### Added

- **Outbox folder** (#19). The sender's copy of a message with outside
  recipients waits in Outbox until every email went, then moves to Sent. A
  failed or long-pending recipient is flagged in the sidebar; Retry stays on
  the letter. Nobody can file a message into Outbox by hand
  (`{:error, :system_folder}`).
- **Failure reasons in words** (`PhoenixKitInbox.ExternalReason`). Pages show
  a label, never the transport's stored text (relay host, remote answer).
- **Internal-mail switch** (#20) on the Mail settings page, kept in step across
  open pages; compose, the recipient checks, `resolve_recipient_routes/2` and
  `record_sent/4` follow it.
- **`ComposeForm`** (#21): `recipient_lines`, a `compact` layout (lists hang
  under their field, a «+» menu to tick people in, `fit_height`), a
  `before_subject` slot, `retext` for another text of the same letter,
  `letter_key`, and click-away/Escape closing for menus.

### Fixed

- Escape debounce clash in the compact lists; a new letter after a send is a
  new draft; integer and atom `letter_key` accepted.
- The open settings switch re-reads a saved flip; pending keystrokes of the
  compact menu.
- Compose recipient and draft handling after PR #21.

## 0.6.0 - 2026-11-15

PRs #16–#18 and their Claude, Codex and Grok review fixes.

### Upgrade notes

- **Requires PhoenixKit core 3.5.0 or later** (was 2.64.0). The pin is
  `>= 3.5.0 and < 4.0.0`. 3.5.0 is the minimum core across the ecosystem.
- No new migration.

### Added

- **`member_suggestions` on `ComposeForm`** (#16). `member_suggestions={false}`
  takes the module's own members out of the typed suggestions, so the form
  offers only the host's `recipient_sources`. The send's recipient checks do
  not change. An address typed for someone inside is still refused, with
  "choose them from the list" when one of the host's sources offers that
  person (by address, account, `@username` or shared-mailbox slug).
- **`own_upload` on `ComposeForm`** (#17). `own_upload={false}` removes the
  form's own «Upload files» control, for a host whose `attachment_picker`
  already uploads. Picks still go through `authorize_attachments`.
- **The `footer_start` slot on `ComposeForm`** (#18) shows a control of the
  host's (a «Back», say) at the start of the last row. It gets
  `%{sending: sending?}`. A viewer without access still sees the control,
  so the host's window keeps its way back.

### Fixed

- An open suggestion list on `ComposeForm` outlived a change of
  `recipient_sources`, `scope` or `member_suggestions`, or an access refresh.
  A removed source or a revoked permission could still supply a recipient
  that could be picked. The list is now rebuilt with new ids, after the
  access check.
- Hiding the upload control while a file was still uploading removed the
  input that LiveView routes the progress through, so the upload could hang
  and block the send. The input stays mounted, hidden, until the upload
  finishes or is cancelled.

### Removed

- `Attachments.Maintenance.supported?/0` and the relink task's "this core
  cannot do it" exit. Every core this version admits has
  `Storage.relink_file/3` and `delete_unreferenced_keys/1`.

## 0.5.0 - 2026-11-11

PRs #12–#15 and their Claude and Codex review fixes.

### Upgrade notes

- **One new migration, V07.** Run `mix phoenix_kit.update`, then
  `mix ecto.migrate`. It adds `phoenix_kit_inbox_message_links`,
  `phoenix_kit_inbox_send_keys` and the `personalize_from_name` column of
  `phoenix_kit_inbox_identities` (off for every existing row).
- A database migrated from `main` with V07 before 2026-11-03 must be repaired
  first. No release ever shipped that earlier V07. The repair is in
  `AGENTS.md`, under "Database & Migrations".

### Added

- **Links from messages to objects of the host** (#12):
  `send_message/4` takes `links: [%{kind:, ref:}]`. A reply inherits the links
  of its conversation. Host resolvers (`LinkResolver`) can find objects named
  in the subject.
- **Idempotent sends** (#12): `idempotency_key:` makes a repeated send
  return the first message and do nothing else.
- **More server-side send options** (#12): `reply_to_trusted:` and
  `html_body:` (the HTML of the email to external recipients, never shown to
  readers). A bound shared identity can put the sender's name in its From
  name (`personalize_from_name`).
- `Messages.resolve_recipient_routes/2` and `Outbound.preview/2` tell a host
  what a send would do before it runs.
- **The mail of an object** (#13): `ObjectMail` lists an object's mail as one
  viewer may read it. The embeddable `Web.Components.MailExplorer` shows that
  list, has a picker for linking a message to the object, and updates live.
- **Embedded compose** (#14, #15): `ComposeDraft`, `ComposePipeline.run/4`
  (re-checks on the server a send made from a host's own form) and the
  `RecipientSource` behaviour (suggestions for To/Cc/Bcc). The
  `Web.Components.ComposeForm` LiveComponent handles recipient chips, the
  sender, uploads and a supervised send task. See "Embedding" in the README.

### Fixed

- A change to the recipient circle between `ComposePipeline`'s route check and
  the send could send a checked internal recipient to the wrong route or
  mailbox. The check and the send now use the same lookup.
- A host wrapper that caught an interrupted `send_fun` could call it again and
  send twice.
- An open MailExplorer picker could link a message to an object the host had
  just changed to. The picker now closes when its target changes.
- Review fixes for PRs #10–#15 (ComposeForm upload handling with several
  forms on one page, the route of accounts named by handle, recipient input
  with a NUL byte or invalid UTF-8, folder-name limits).

### Changed

- Ecto 3.14.3 in the lock file (CVE-2026-118391).

## 0.4.0 - 2026-10-27

### Changed

- **Core pin widened to accept core 3.x** (ceiling `< 4.0.0`; the floor is unchanged).

- Tests build `phoenix_kit_email_logs` by running the Emails module's chain (`phoenix_kit_emails` is a test-only dependency); core 3.0 no longer creates it. Hosts without Emails are unaffected.

## 0.3.0 - 2026-10-24

PRs #1–#7 and their Claude and Codex review fixes.

### Upgrade notes

- **Five new migrations, V02–V06.** Run `mix phoenix_kit.update`, then
  `mix ecto.migrate`.
  - **V02 can stop on existing data.** It adds a case-insensitive unique
    index on shared-mailbox addresses. If two shared mailboxes already share
    an address (ignoring case), the migration raises and lists them. Nothing
    is renamed automatically: give each one a distinct address, or clear one,
    and run it again. Check before upgrading:
    `SELECT lower(address), count(*) FROM phoenix_kit_inbox_mailboxes WHERE kind = 'shared' AND address IS NOT NULL GROUP BY 1 HAVING count(*) > 1;`
  - V02's `down` refuses while any mailbox has lost its owner.
  - V06 seeds data once, on the step from 5 to 6: every existing common
    sender is opened to the roles that hold `inbox.send_external` or `"*"`,
    so nobody loses a sender they could use before.
- **Requires `phoenix_kit ~> 2.16`** (was `~> 2.0`): sub-permissions and
  `Scope.can?/2`, the `before_user_delete/1` callback and
  `Activity.log(permanent:)`. Adds a `gettext ~> 1.0` dependency.
- **Attachments need core 2.64.0 or later** (hidden system libraries and
  `store_file_in_buckets/7` `dedup: false`). The requirement is not
  enforced: on an older core every attachment is refused with
  `{:error, :storage_unsupported}` and messages without attachments work as
  before.
- **Breaking: every context function that changes data takes the caller's
  `%Scope{}` and checks it** (#1): `Mailboxes.create_shared_mailbox/2`,
  `grant_access/4`, `revoke_access/3`, `update_mailbox/3`,
  `archive_mailbox/2`, `restore_mailbox/2`; `Messages.save_draft/4`,
  `delete_draft/3`, `mark_seen/3`, `mark_unseen/3`, `toggle_star/3`,
  `move_to_folder/4` and `purge/3` now take `(scope, %Mailbox{}, …)`
  instead of mailbox uuids or a bare owner uuid. `send_message/3` with a
  sender uuid still works and checks the same grant, but refuses
  attachments and external addresses.
- **Email nudges need a nudge sender now.** A nudge goes out only when
  `inbox_email_nudges_enabled` is on, a shared identity is set as the nudge
  sender (`set_nudge_identity/2`, `inbox_nudge_identity_uuid`), external
  sending is open (`inbox_external_enabled`) and the host has configured
  `outbound_filter` (or set it to `:none` explicitly). A host that had nudges
  on under 0.2.x sends none after upgrading until those are set.
- **Only members can be addressed.** Recipients and suggestions are limited
  to users with a role carrying `"inbox"` or `"*"`, plus the Owner. To
  change the rule, set `config :phoenix_kit_inbox, recipient_filter: {Mod, :fun}`.

### Added

- **Attachments** (#2, V03): uploads, existing Storage files (core's media
  picker, limited to the user's own Media files), host-provided files and
  bytes, and forwards. Each one is kept as a snapshot in the module's hidden
  Storage library and downloaded through the module's route,
  `GET /admin/inbox/files/:attachment_uuid`, only by people on the message.
  At most 50 files per message (`inbox_max_upload_bytes` each). Compose
  uploads stay out of Storage until the draft is saved or the message sent.
  A host can set `attachment_policy` to refuse files for chosen readers.
- **Sending identities, Reply-To and signatures** (#3, V04): shared and
  personal sending identities backed by mail integrations, checked on every
  send; Reply-To choices; per-mailbox Markdown signatures with one default,
  inserted after a `-- ` line and swapped while untouched. Message bodies are
  written in Markdown and shown sanitized, with remote images as links.
- **External recipients** (#4, V05): email addresses in To/Cc/Bcc next to
  internal recipients, sent as one email through the sender's integration
  after the message commits, with a status per address and a retry that
  never sends twice (`retry_external/3`). Every email the module sends goes
  through `PhoenixKitInbox.Outbound` and the host's `outbound_filter`. New
  settings `inbox_external_enabled` (off by default) and
  `inbox_external_max_bytes` (25 MB of base64 by default). Host-sent mail can
  be recorded in Sent with `Messages.record_sent/4`.
- **Shared mail opened to chosen roles** (#7, V06): a common sender bound to
  no mailbox has its own list of roles, edited on a new "Mail" page in core's
  admin Settings (`/admin/settings/inbox`). Shared-mailbox signatures are
  edited from the mailbox's row on the Mailboxes page. Users get "Mail" and
  "Mail settings" (`/dashboard/inbox-settings`: signatures, default Reply-To,
  personal senders) in the avatar menu.
- **`@username` addressing**, a recipient circle limited to members, and
  sub-permissions `inbox.manage_shared` and `inbox.send_external` (#1).
- **Correspondence survives user deletion** (#1, V02): a deleted user's
  mailboxes are archived, or a shared one is handed to an active admin
  (`before_user_delete/1`). A mailbox with mail in it can be archived but no
  longer deleted.
- Each send records a snapshot of its sender and recipients, and one
  permanent `inbox.message_sent` activity.
- **Translations** (#5): the module's own Gettext backend with `en`, `et`
  and `ru` catalogues, including permission labels. Notifications and nudges
  use the recipient's locale.

### Fixed

- **Bcc recipients were shown to every reader.** They are now visible only
  in the sender's copy, in the recipient list, the snapshot and the
  external-status pane.
- **Access checks**: `send_message` no longer trusts the sender passed in;
  Compose, Inbox and Mailboxes re-check grants on every navigation and panel
  open instead of trusting the list loaded at mount, so a revoked or demoted
  user can no longer load new drafts, messages, grants or signatures from an
  open page; a disabled module stops serving open sockets; Inbox no longer
  creates a mailbox for a user without Inbox access; the grants panel is
  admin-only and no longer crashes on a non-uuid.
- **Drafts**: saving keeps the recipients and the typed text; save, send and
  discard lock and recheck the draft, so a competing send cannot be
  overwritten, sent twice or have its attachments replaced; a draft uuid
  that does not name a draft in the sending mailbox is refused; discarding no
  longer reports success when the delete was refused; saved drafts can be
  reopened from the UI.
- Replies from another mailbox no longer fail the parent check, and a reply
  to a reply stays in the root's thread. Threads with messages inserted in
  the same second keep their order.
- Shared-mailbox notifications reach every grantee, not only the creator.
- A nil caller metadata no longer crashes send and save draft.
- `%` and `_` in a search term are matched literally.
- Colleague search accepts the `@username` form its hint advertises.
- Line breaks in a subject or generated From name can no longer add mail
  headers.
- External sends and retries refuse an archived sending mailbox.
- The only available Reply-To is submitted when the picker is hidden, so it
  is no longer lost.
- Concurrent edits of a shared sender's roles no longer merge into the union
  of both lists.
- The sidebar mailbox switcher works: picking another mailbox did nothing
  (#6).

### Changed

- Dependency refresh: `phoenix_kit` 2.64.1 and its transitive set.

## 0.2.1 - 2026-08-11

### Changed

- Dependency updates: `phoenix_kit` 2.2.0 and the transitive set it pulls
  (`phoenix` 1.8.10, `hackney` 4.7.3). No source changes in this package.

## [0.2.0] - 2026-08-10

### Changed

- **⚠️ Requires `phoenix_kit ~> 2.0`.** The core pin moved to `~> 2.0`, so this
  release no longer resolves against core 1.7.

  Core 2.0.0 squashes the migration chain into a single `V135` baseline and makes
  V135 the chain's floor: `mix ecto.migrate` now *refuses* on a database below it
  rather than migrating. Check `mix phoenix_kit.status` **before** upgrading. A
  host below V135 must install `phoenix_kit 1.7.236` — the migration bridge, the
  last release carrying the full pre-squash chain — migrate until the reported
  version is at least V135, and only then move to 2.0.

  This package does not call migration internals, so the change is the pin
  itself.

## [0.1.0] - 2026-08-02

Initial release.

### Added

- **Mailboxes** — one personal mailbox per user, created lazily on first visit;
  shared mailboxes (`support@`, `sales@`, …) with per-user `read` / `write` /
  `admin` grants. Ownership implies `admin`.
- **Messages** — a message body is stored once and delivered as one row per
  recipient mailbox, so folder / seen / starred state is per person.
- **Folders** — Inbox, Sent, Drafts, Spam, Trash, Archive.
- **Compose, reply, forward** — quoted bodies, `Re:` / `Fwd:` subjects,
  threading inherited from the parent message.
- **Drafts** — saved as real messages and promoted in place on send, so the
  uuid stays stable for anything already linking to them.
- **Search** — case-insensitive over subject and body, plus an unseen-only
  filter.
- **Recipient resolution accepts usernames, emails, and shared mailbox names**,
  and reaches users who have never opened Inbox.

  Resolution originally matched a mailbox's `address` or `slug` only. A
  personal mailbox's slug is `"u-" <> uuid` and the username lives on the user
  record, never on the mailbox — so typing a colleague's username resolved to
  nothing while their full email worked, with no hint which was expected.
  Worse, personal mailboxes are created lazily on first visit, so a user who
  had not yet clicked into Inbox had no mailbox row at all and was
  unaddressable by *any* spelling.

  `fetch_mailbox_by_recipient/1` now falls back to an active-user lookup by
  username or email and creates that user's mailbox on demand, so an account is
  reachable from the moment it exists. Shared mailboxes also resolve by display
  name, not only by derived slug.

- **Compose suggests recipients.** To/Cc/Bcc are backed by a `<datalist>`
  populated from `Mailboxes.search_recipients/3`, which covers users *and*
  shared mailboxes — including users with no mailbox yet, which is exactly when
  a suggestion is most needed. A plain datalist rather than a JS picker: no
  hook to register and it survives `navigate/2`, which an inline `<script>`
  would not.
- **Admin UI** — `Web.InboxLive` (three-pane mailbox, patched navigation),
  `Web.ComposeLive`, `Web.MailboxesLive` (shared mailboxes and grants).
- **Notifications** — a delivered message raises an `inbox.message_received`
  activity event with a `target_uuid`, which core turns into that user's in-app
  notification with a deep link back to the message.
- **Optional email nudges** — when the host also runs `phoenix_kit_emails`, a
  short "you have a new message" email can be sent to the recipient's real
  address. Soft integration: no dependency in `mix.exs`, guarded with
  `Code.ensure_loaded?/1`, off by default behind
  `inbox_email_nudges_enabled`.
- **Module-owned versioned migrations** — `PhoenixKitInbox.Migrations` (+ `V01`)
  create the four tables, tracked by a `COMMENT ON TABLE` and applied by
  `mix phoenix_kit.update`. This module's schema does not live in core's
  versioned chain and does not require a core release to change.

  `migrated_version_runtime/1` catches `:exit` as well as rescuing — a dead
  connection pool exits rather than raising, and this function is called by
  `mix phoenix_kit.status` across every installed module, so an uncaught exit
  from one coordinator would take the whole report down.

- **Identifier-length conformance test** (`test/identifier_length_conformance_test.exs`)
  — fails the build when a migration would create a database identifier longer
  than Postgres' 63-character limit. Postgres does not reject those, it
  silently truncates and logs a notice, which leaves a name that is neither
  what the code says nor stable across hosts.

  The delivery folder index was the motivating case:
  `phoenix_kit_inbox_deliveries_mailbox_uuid_folder_inserted_at_index` is 66
  characters. It now has an explicit `name:`. The test checks explicit names
  *and* reconstructs the `<table>_<cols>_index` names Ecto derives for unnamed
  indexes, which is where the bug came from — nobody counts characters on a
  composite index over a long table name.

[0.1.0]: https://github.com/BeamLabEU/phoenix_kit_inbox/releases/tag/0.1.0
