# PR #21 — Compose form as a host's one letter window: all three lines, a compact layout with a menu to tick people in, retext

**Author:** timujinne · **Reviewer:** Claude · **Reviewed:** 2026-12-07 · **Verdict:** approve; one fix applied

Merged into `main` with `01d344b` (2026-11-19). Codex and Grok reviewed it before me, and the follow-ups
`8ed47e8` (Escape debounce, keep-focus on rows) and `328869a` (the inline `onmousedown` moved into
`phoenix_kit_inbox.js` as `data-pki-keep-focus`) are on `main`. I reviewed the code as it stands now, not
only the PR's diff.

## Checked and fine

- **Every id is the server's.** `tick` and `pick` look the id up in the list that is open now, take the entry and
  the line from it, and ignore anything else. `picker_tab` only filters the open list, and `picker_search` is cut to
  320 characters. `tick`, `picker_tab` and `picker_search` do nothing outside the compact layout.
- **`Mailboxes.recipient_addresses/2`.** It is called only with user uuids from the sources' suggestions, which are
  server-side, never from the browser. It selects three columns. It gives the same answer as
  `recipient_address/2`, which the chip uses, so the address the menu shows is the address the chip gets.
- **The letter rules (`draft_verdict/3`).** A new key wins first. Then come the held draft and the drafts a retext
  replaced. Then the same key, not sent yet, is a retext. Everything else is a new letter. A retext or new draft
  during a send waits, a new draft beats a waiting retext, and a retext after a send that went is dropped. The
  retext memory is capped at 32 digests, and the digest leaves the file bytes out.
- **One person per line** (`elsewhere_off/3`) applies only in the compact layout, and only to what the person adds.
  A host draft that names the same person in two lines is shown as given, and the menu marks the other line.
- **The CSP follow-up.** The delegated `mousedown` listener is keyed on the package's own attribute, is safe to
  load twice, and `csp_inline_tags_test.exs` guards against a new inline handler.

## Findings

### BUG - MEDIUM — A refresh emptied an open menu's search and tab (fixed)

`resuggest/1` rebuilds an open list when the scope, the sources or `compact` change, and after
`send_update(…, refresh: true)`. For the compact menu it called `open_picker(socket, role)`, which searches with `""`
and drops `:tab` and `:query`. The menu then listed everyone in the "All" tab. LiveView does not overwrite a focused
input, so if the search field had focus it still showed the typed text over that list. Otherwise the field went
blank.

`resuggest/1` now asks the open menu again with its own query and tab, through `reopen_picker/3`. `picker_search` uses
the same helper. The new test, "a refresh asks the open menu again with its search and tab" in
`compose_form_compact_test.exs`, searches and picks a tab. It then refreshes, and then changes the scope. It fails
without the fix (`left: [""]`, `right: ["dave"]`).

## Left as is

### NITPICK — `send_lost` does not open a draft that waited for the send

`send_result` runs `open_pending_draft/1` on success and on failure. `send_lost` (the worker died, or the watcher
timed out) only applies a waiting retext. A draft the host passed during that send stays in `pending_draft` until the
host renders again. Until then, a later `retext` from the host is applied to the interrupted letter.

Keeping the interrupted letter on screen is defensible. The person is told to check Sent before sending again, and a
retry keeps the idempotency key. A late `send_result` for the same ref is still accepted, because `send_ref` is not
cleared, and that opens the waiting draft. This case needs a crashed or timed-out worker *and* a host that swaps
drafts during that send, so I left it unchanged and recorded it here.

### NITPICK — Menu rows resolve addresses per route, chips per user

When a draft opens, `chips/4` calls `resolved_address/2` once per account (N queries), while the menu makes one query
per route. This was already the case before the PR. A host draft rarely names many accounts.

## Verification

- `mix test test/phoenix_kit_inbox/web/compose_form_compact_test.exs`: 40 tests, 0 failures. The new test fails on
  the old code.
- `mix precommit` passed, and the full suite passed: 1,513 tests, 0 failures.
- I did not check focus, menu position or narrow screens in a browser.
