# PR #21 — Compose form as a host's one letter window: all three lines, a compact layout with a menu to tick people in, retext

**Author:** timujinne · **Reviewer:** Gemini · **Reviewed:** 2026-12-07 · **Verdict:** approve; two fixes applied

Reviewed the merged code on `main` (`01d344b`), including the follow-ups (`8ed47e8`, `328869a`, and Claude's `43f0700` refresh fix).

## Checked and fine

- **Server-side recipient lookup (`Mailboxes.recipient_addresses/2`).** Batches lookup by route, selects only `[:uuid, :email, :username]`, casts UUIDs defensively, and delegates to the same `address_for/2` helper as `recipient_address/2` so menu addresses match chips.
- **CSP delegation (`priv/static/assets/phoenix_kit_inbox.js`).** Replaces the inline `onmousedown` with a single delegated `mousedown` listener for `[data-pki-keep-focus]`, guards against double loading, and is enforced by `csp_inline_tags_test.exs` and `inbox_handlers_test.cjs`.
- **Server-owned list ids and compact-only events.** `tick`, `picker_tab`, and `picker_search` are rejected when `compact: false`; `tick` and `pick` only resolve ids from the current `socket.assigns.list`; `picker_search` truncates queries to `@query_max`.
- **Retext and letter-key precedence (`draft_verdict/3`).** A new `letter_key` always starts a new letter; held/replaced drafts and sent keyed drafts stay `:same`; `retext_seen` and `keyed_drafts` are capped at 32 digests excluding attachment bytes.

## Findings

### BUG - MEDIUM — Leaving compact layout kept the compact menu's search filter on the default picker (fixed)

Claude's `43f0700` fix updated `resuggest/1` to call `reopen_picker(socket, list, list[:query] || "")` for any open `:picker`. Because `:compact` is part of `suggestion_options/1`, switching `compact: true` to `compact: false` while the compact menu had an active search query (`query: "dave"`) rebuilt the default layout's picker with `"dave"` still applied. The default picker (`<.suggestions>`) has no search input or tabs, leaving the user stuck with a filtered list and no UI to clear it.

**Fix:** Matched `compact: true` on the `reopen_picker/3` clause in `resuggest/1`, falling back to `open_picker(socket, role)` (empty query, no tab) when `compact: false`. Locked in with `"leaving the compact layout drops a searched menu's filter"` in `test/phoenix_kit_inbox/web/compose_form_compact_test.exs`.

### BUG - MEDIUM — A keyed retext taken back during an in-flight send was still applied (fixed)

When a send is running (`sending: true`), switching to another draft under the same `letter_key` queues `pending_retext: {draft, false}`. If the host then switches back to the held draft before the send finishes, `draft_verdict/3` returns `:same` and calls `forget_pending_draft/1`. Previously `forget_pending_draft/1` cleared only `:pending_draft`, leaving `pending_retext: {draft, false}` queued:

- If the send failed, `apply_pending_retext/1` overwrote the form with the taken-back draft.
- If the send succeeded, `apply_pending_retext/1` recorded the taken-back draft in `retext_seen`.

An imperative `send_update(retext: ...)` (`{draft, true}`), however, must survive an unrelated parent re-render because the parent's template still passes its original `draft`.

**Fix:** `forget_pending_draft/1` now clears `:pending_key` alongside `:pending_draft` and clears `:pending_retext` only when it matches `{_draft, false}`, preserving `{_draft, true}`. Locked in with `"a keyed retext taken back before the send finishes is not applied"` and `"an explicit retext survives a parent rerender during the send"` in `test/phoenix_kit_inbox/web/compose_form_retext_test.exs`.

## Left as is

### NITPICK — Switching `recipient_lines` off while Cc/Bcc has an open picker hides the list without clearing `@list`

If a host dynamically switches `recipient_lines` from `:all` to default while an empty Cc or Bcc line has an open picker, the line unmounts while `socket.assigns.list` still references that role (invisible and without click-away/Escape bindings). Hosts rarely toggle `recipient_lines` dynamically; left as is.

### NITPICK — Delegated `mousedown` listener skips Text node targets

`priv/static/assets/phoenix_kit_inbox.js` checks `typeof target.closest === "function"`, which is false for non-Element targets. Modern browsers dispatch `mousedown` on Elements rather than Text nodes, so this is not an issue in practice; left as is.

## Verification

- `mix test test/phoenix_kit_inbox/web/compose_form_compact_test.exs test/phoenix_kit_inbox/web/compose_form_retext_test.exs` — 71 tests, 0 failures.
- `mix precommit` passed (strict compilation, `hex.audit`, `credo --strict`, `dialyzer`).
- Full suite `mix test` — 1,516 tests, 0 failures.
