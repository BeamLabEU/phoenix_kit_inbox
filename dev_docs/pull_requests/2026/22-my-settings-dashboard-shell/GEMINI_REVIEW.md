# PR #22 — Fix the Mail settings page: draw the user dashboard shell

**Author:** timujinne · **Reviewer:** Gemini · **Reviewed:** 2026-12-07 · **Verdict:** approve, no changes

Merged into `main` as `7d26a88` (2026-11-23). Switches `Web.MySettingsLive` from `LayoutWrapper.app_layout` (which only applies the admin shell to admin paths) to `<PhoenixKitWeb.Layouts.dashboard {dashboard_assigns(assigns)}>`.

## Checked and fine

- **Matches core's dashboard pattern.** Core's `PhoenixKitWeb.Live.Dashboard.Index` renders `<PhoenixKitWeb.Layouts.dashboard {dashboard_assigns(assigns)}>` with `PhoenixKitWeb.LayoutHelpers.dashboard_assigns/1` (present since core 3.5.0), scoping layout diffs strictly to `@dashboard_layout_keys`.
- **Dead code removed cleanly.** Dropping `:project_title`, `project_title/0`, and the `PhoenixKit.Settings` alias is right: `dashboard.html.heex` falls back to `PhoenixKit.Settings.get_project_title()` itself.
- **Scope refresh compatibility.** `dashboard.html.heex` reads `:phoenix_kit_current_scope` (which core updates on scope refresh), while `MySettingsLive` keeps its own `:scope` updated via `ScopeRefresh.assign_scope/1` and avoids double navigation when `core_evicts?/2` triggers.
- **Padding and docs.** Dropping `px-4 py-6` avoids double padding inside `<main class="flex-1 px-4 py-8">`, `AGENTS.md` was updated, and `my_settings_live_test.exs` verifies `#dashboard-theme-dropdown`.

## Left as is

### NITPICK — No in-body page header under `Layouts.dashboard`

Unlike the admin shell (which displays `@page_title` in the layout chrome), `PhoenixKitWeb.Layouts.dashboard` uses `@page_title` only in `<.live_title>`; core dashboard pages like `Dashboard.Index` render `<.user_dashboard_header title={@page_title} />` inside the body. `MySettingsLive` had no visible `<h1>` before this PR either, so PR #22 introduces no regression; left as is.

### NITPICK — Redundant `:url_path` assign in `mount/3`

`mount/3` assigns `url_path: Paths.my_settings()`, which core's `handle_params` hook overwrites with the request path. Pre-existing and harmless; left as is.
