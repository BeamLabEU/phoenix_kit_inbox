# PR #25 — Fix the letters left in a recipient field after a suggestion is picked

**Author:** timujinne · **Reviewer:** Claude · **Reviewed:** 2026-12-30 (head `40d65c7`, open, on top of `main`
`caf6f00`) · **Verdict:** approve; no bugs found, nothing in the PR's code was changed

## Checked and fine

- **The cause is real.** LiveView (1.2.18) patches a focused input with `mergeFocusedInput`, which leaves `value`
  out, and a suggestion keeps the focus in the field (`data-pki-keep-focus`). So the server's empty `value` never
  reached the browser.
- **The event does what the form needs.** Core's `phoenix_kit:set_input` (3.14.1, the floor in `mix.exs`) sets the
  value by element id and fires `input`. The id the form builds (`compose-<id>-<role>-input`) is the one both layouts
  render. LiveView dispatches pushed events after the DOM patch.
- **The echo is harmless.** The `input` event restarts the field's 300 ms debounce, and an older pending timer no
  longer fires; the form is read when the timer fires, so the search sent is the empty one. The new clause of
  `suggest` answers it without closing a list opened since. Pressing "+" blurs the field, which sends a waiting echo
  before the click.
- **A search that crosses the pick.** If it reaches the server after the pick, it puts the old text back in
  `inputs` and opens a list. The echo then finds a non-empty server copy, takes the normal path and closes it.
- **The new clause is narrow.** It needs the query *and* the server's copy to be empty. Deleting typed text still
  closes its list. An error is cleared only on its own line; before, an empty search on one line also closed the
  list of another line and cleared its error.
- **`is_nil(list)` as "the pick was used".** `pick` needs an open list, and only `finish_add/2` closes it on that
  path. A full line and an entry without an address leave it open. A person already on the line counts as used,
  as before. `tick` (the compact menu) does not go through `empty_field/2` and keeps the text.
- **No other page has the bug.** The compose form is the only place with rows that keep the focus. The search in
  the Mailboxes page's Access panel is a plain form with a select.
- **The tests hold the change.** Each of four mutations fails at least one of the new tests: always emptying,
  no early return, returning on every empty query, and no event at all.

## Findings

### NITPICK — AGENTS.md does not mention the event (open, for after the merge)

"Content-Security-Policy" in `AGENTS.md` lists which browser behaviour comes from core and which from this package.
The form now also depends on core's `phoenix_kit:set_input`; the README says so, AGENTS.md does not. One sentence
beside `data-pki-keep-focus` is enough: a row that keeps the focus needs the event to empty its field. Not added
here, because it would describe code that is not on `main` yet.

### Accepted — Letters typed between the press and the answer are emptied too

The PR names this limit. Emptying the field in the browser at the press would avoid it, but would lose the text of a
pick the server refuses, which the PR keeps on purpose. A conditional version of the event belongs in core.

## Found on `main` while running the gate (fixed)

`mix precommit` failed at `hex.audit`: `mint` 1.12.1 has the advisory EEF-CVE-2026-155482 (medium). It is in
`main`'s lock and has nothing to do with this PR. Updated to 1.12.2 in the commit "Update mint to 1.12.2 for its
security advisory".

## Verification

On `main` with the `mint` update and the PR merged locally (not pushed): `mix precommit` passes and `mix test` gives
1542 tests, 0 failures. The browser half was checked by reading LiveView's and core's client code, not in a browser;
the author tested it in Chrome.
