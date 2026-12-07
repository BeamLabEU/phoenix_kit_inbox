# PR #24 — Tell the sender when an external send failed

**Author:** timujinne · **Reviewer:** Gemini · **Reviewed:** 2026-12-07 (open, branch `pr-24`, head `1421a64`) · **Verdict:** approve after Claude's two requested changes on the branch

Reviewed the diff on `pr-24` (`929ef46..1421a64`) alongside Claude's review. No changes were applied to `main` because the PR is still open on its own branch.

## Checked and fine

- **Exact-once notification per recorded failure.** `External.record_outcome/3` returns `:failed` only when the `pending -> failed` `update_all` updates at least one row on an `{:error, _}` result. An `:unrecorded` outcome (DB rescue) notifies nobody because the email may have gone out, and concurrent retries cannot double-notify because retry claims `failed` rows atomically.
- **Target resolution and self-notification bypass.** `attempt_user/1` targets whoever triggered the attempt (sender or retrying writer), falling back to `message.sender_user_uuid`, and passes `actor_uuid: nil` so core delivers the notification (verified against `PhoenixKit.Notifications.Render` and `DigestWorker`, both of which handle `nil` `actor_uuid`).
- **Privacy and link safety.** Metadata contains only `subject`, localized `notification_text`, icon, and `Paths.message_path/3` for the sending mailbox; recipient addresses and transport error text are excluded.
- **Resilience and ordering.** `Notify.send_failed/2` runs before `broadcast/1` and both rescues and catches, so notification failures cannot prevent live UI updates.
- **Separate notification type (`inbox_undelivered`).** Keeping it as a top-level type rather than a sub-type of `inbox` prevents muting new-message notifications from silencing delivery failures.

## Concurrence with Claude's findings

- **IMPROVEMENT - MEDIUM — Missing `gettext_backend` on `notification_types/0`.** Confirmed in `PhoenixKit.Notifications.Types.translate/2`: without `gettext_backend: PhoenixKitInbox.Gettext` and `gettext_noop/1` around `:label` and `:description`, core looks them up in `PhoenixKitWeb.Gettext` and renders English for `et`/`ru` users (affecting both `"inbox"` and `"inbox_undelivered"`).
- **IMPROVEMENT - MEDIUM — `AGENTS.md` updates.** Confirmed: "Critical Conventions" still states a single notification type key matching `"inbox"`, and the outbound/external section should document `inbox.send_failed` on recorded failures and the `record_outcome/3` return-value contract.

## Additional notes (left as is)

### NITPICK — Whitespace-only subjects are not treated as "(no subject)"

`send_failed_text/2` checks `nil` and `""` (matching `notification_text/3` for `inbox.message_received`). Consistent with existing code; left as is.
