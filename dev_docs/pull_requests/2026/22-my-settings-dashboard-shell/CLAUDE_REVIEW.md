# PR #22 — Fix the Mail settings page: draw the user dashboard shell

**Author:** timujinne · **Reviewer:** Claude · **Reviewed:** 2026-12-07 · **Verdict:** approve, no changes

Merged as `7d26a88` (2026-11-23). `MySettingsLive` swaps `LayoutWrapper.app_layout`, which gives the admin shell to
admin paths only and passed `/dashboard/…` to the host's layout, for `<PhoenixKitWeb.Layouts.dashboard
{dashboard_assigns(assigns)}>`.

## Checked and fine

- **`dashboard_assigns/1`.** In core it is `Map.take(assigns, @dashboard_layout_keys)`
  (`PhoenixKitWeb.LayoutHelpers`, present at the 3.5.0 floor). The page takes only what the layout reads, so changes
  in the editors do not re-diff the shell.
- **Scope after a refresh.** The layout reads `:phoenix_kit_current_scope`, not the page's own `:scope`. Core
  re-assigns that key on a scope refresh, so the shell's avatar menu follows a role change. The page's own gates
  still come from `ScopeRefresh.assign_scope/1`.
- **`project_title`.** Dropping it and its `Settings` alias was correct: the dashboard layout falls back to core's
  branding.
- **Page padding.** `px-4 py-6` became `gap-4` only, because the dashboard shell pads its content. This matches the
  "no page-level width cap" rule.
- **The test** (`#dashboard-theme-dropdown`) checks an element only the dashboard shell renders.

## NITPICK — `:url_path` is assigned twice (left as is)

`mount/3` sets `url_path: Paths.my_settings()`. Core's on_mount `handle_params` hook (`set_routing_info/3`) then
overwrites it with the request path, which is what the sidebar compares against. The page's value is never used. It
is harmless and was there before this PR.
