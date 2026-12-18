# claude-usage.nvim

Native Neovim usage monitor for Claude Code, designed to fit into a terminal-first workflow and LazyVim.

[![CI](https://github.com/IKHINtech/claude-usage.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/IKHINtech/claude-usage.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/IKHINtech/claude-usage.nvim)](https://github.com/IKHINtech/claude-usage.nvim/releases/latest)
![Neovim](https://img.shields.io/badge/Neovim-0.10%2B-green)
![License](https://img.shields.io/badge/License-MIT-blue)

**Development:** v1.1.0 — Integrated Sidebar & UX Improvements. Run the CI matrix and target-machine Explorer acceptance before publishing this version. This is an independent community project; it is not affiliated with or endorsed by Anthropic, Claude Code, or the Crab Usage VS Code extension.

[Install](#install-with-lazyvim--lazynvim) · [Dashboard gallery](#dashboard-gallery) · [Dashboard pages](#explore-the-dashboard-pages) · [Lualine](#enable-lualine-integration-optional) · [Commands](#commands)

## Features

- **Usage:** 5-hour and 7-day rate-limit snapshots, context window and daily local token usage.
- **Analytics:** hourly and seven-calendar-day usage, model and project breakdown, optional API-equivalent cost estimates.
- **Agents:** recent transcript-based session and subagent activity. Not a process heartbeat.
- **Forecast:** observed quota pace and optional notifications.
- **Profiles/workspaces:** isolated Claude configuration directories and cache, with workspace filtering.
- **Orbit Room:** original ASCII mascot, inferred activity, levels, XP, daily streaks and achievements.
- **Native UI:** floating window, standalone sidebar, integrated Explorer sidebar, buffer-local shortcuts and colorscheme-linked highlights.
- **LazyVim:** ready-to-copy spec and optional compact Lualine integration without replacing existing sections.

No background HTTP requests, OAuth credential extraction, external database, or Node.js runtime. The optional Python bridge reads the Claude Code statusline JSON and saves only allowlisted data locally.

## Dashboard gallery

All previews below are **illustrations using synthetic data**, not screenshots of a live account. Panel text and progress bars are produced by the plugin's own Lua renderers; the surrounding editor, menu and Lualine appearances are illustrative. Actual colors and available space depend on your colorscheme, terminal and installed UI plugins.

### Integrated sidebar (v1.1.0)

![Integrated Claude Usage dashboard below the Explorer with a compact quota view and Lualine status](docs/previews/integrated.png)

Keep the file tree above Claude Usage in a single editor column. With Snacks Explorer, neo-tree or nvim-tree open as a supported native split, the dashboard attaches beneath it. A standalone sidebar is used if the Explorer is absent, floating or too short.

```lua
dashboard = {
  style = "integrated",
  integrated_height = 16,
  sidebar_width = 36, -- fallback width
  side = "right",     -- fallback side
  compact = "auto",
}
```

Open with `:ClaudeUsageIntegrated`. The `i` key switches between integrated and standalone sidebar layouts.

### Floating dashboard

![Full Claude Usage dashboard displayed as a floating window over the editor](docs/previews/float.png)

A temporary, centered window with the full usage breakdown, reset countdowns and context-window data. Ideal for checking quotas without permanently allocating editor space.

```lua
dashboard = {
  style = "float",
  width = 52,
  height = 29,
  border = "rounded",
  compact = false,
}
```

Open with `:ClaudeUsageFloat`. Press `q` or Esc to close.

### Standalone sidebar

![Claude Usage in a right-hand standalone native split next to the code editor](docs/previews/sidebar.png)

Keep an always-visible dashboard on the left or right edge. The native vertical split is independent of the file Explorer, so it works even without an Explorer plugin.

```lua
dashboard = {
  style = "sidebar",
  side = "right", -- or "left"
  sidebar_width = 36,
  compact = "auto",
}
```

Open with `:ClaudeUsageSidebar`. The `s` key toggles float/sidebar.

### Compact and expanded views

| Setting | Behavior |
| --- | --- |
| `compact = "auto"` | Compact in integrated or small windows, full otherwise. |
| `compact = true` | Quotas, context, total tokens and requests in fewer lines. |
| `compact = false` | Full breakdown, including input, output, cache creation and cache read. |

Press `c` to switch between compact and expanded views in the current panel. The float and standalone sidebar illustrations above show expanded usage; the integrated illustration shows compact usage. All dashboard pages remain scrollable.

The floating border can be configured separately with `border = "rounded"`, `"single"`, `"double"`, `"solid"`, `"shadow"` or `"none"`. These are Neovim window borders, not additional dashboard layout modes.

## Explore the dashboard pages

Open a dashboard and use the numbered keys or `:ClaudeUsageMenu` to switch between pages.

### Usage — `1`

The main screen (shown in the layout gallery) combines the 5-hour session allowance, 7-day allowance, context window, reset times and today's local token counts. A zero is a reported zero; unavailable values are not treated as zero, and stale or partial values are explicitly marked.

### Hourly and weekly analytics — `2` / `3`

| Hourly usage | Seven-day usage |
| --- | --- |
| ![Hourly token distribution with 24 local-hour bars](docs/previews/hourly.png) | ![Weekly token distribution with seven local-calendar-day bars](docs/previews/weekly.png) |
| Spot peak hours and changes in daily activity. | Compare the last seven local calendar days, token totals and request volume. |

The bars are relative to the peak of each period. The API-equivalent cost is an optional pricing estimate of locally recorded tokens, **not your Claude subscription bill**.

### Model and project breakdown — `4` / `5`

| Models | Projects |
| --- | --- |
| ![Token and request totals grouped by model](docs/previews/models.png) | ![Token and request totals grouped by project](docs/previews/projects.png) |
| Compare consumption across recorded model IDs. | Find which local workspaces contribute to token usage. |

Both pages group the currently selected profile/workspace records across seven calendar days. Unpriced models and incomplete logs are identified rather than guessed.

### Agent activity — `6`

![Claude Crew panel showing inferred session activity and recent demo agent runs](docs/previews/agents.png)

See inferred working or idle sessions, observed subagent runs, model, elapsed time, logged tokens and tool counts when available. Activity is derived from local transcript events; **it is not a live process heartbeat**.

Open directly with `:ClaudeUsageAgents`.

### Forecast and daily targets — `7`

![Forecast panel showing sample count, observed rate of usage and progress against a daily token target](docs/previews/forecast.png)

Use observed quota changes to estimate pace, see whether a limit may be reached before reset, and monitor an optional daily token target or unusual token spikes. A trend is not a guarantee of available capacity.

Open directly with `:ClaudeUsageForecast`. Set `monitoring.daily_target_tokens` to a positive value to enable the daily target.

### Profiles and workspaces — `8`

![Profiles and workspaces panel with personal and work monitoring profiles](docs/previews/profiles.png)

Switch between separately configured Claude directories and select a workspace filter. Quota snapshots and alerts apply to the selected monitoring profile; local analytics can be restricted to a workspace. This does not log into accounts or change credentials.

Open directly with `:ClaudeUsageAccounts`; use `p` for profiles and `w` for workspaces.

### Orbit Room — `9`

| Orbit view | Compact room |
| --- | --- |
| ![Orbit Room ASCII mascot with agent desks, level, XP, streak and achievements](docs/previews/room.png) | ![Compact Orbit Room with condensed mascot and progress](docs/previews/room_compact.png) |

An original ASCII room with activity inferred from local logs, profile-wide levels, daily streaks and achievements. XP is bounded per date; repeated scans do not add duplicate XP.

Open directly with `:ClaudeUsageRoom`. Use `room.theme = "minimal"` to prefer the small mascot even in larger layouts; compact mode also condenses Orbit Room.

### Navigation menu

![Illustration of a Claude Usage page selection menu listing all nine pages](docs/previews/menu.png)

Press `m` or Enter on the Menu row, or click it when mouse support is enabled. The menu uses `vim.ui.select`, so its appearance depends on your selected provider (for example, Snacks or Neovim's default selection UI).

### Lualine statusline

![Illustrative Lualine statusline with Claude 5h and 7d quota indicators on the lower right](docs/previews/lualine.png)

Show the 5-hour and 7-day allowances directly in the editor's statusline. Click the component to toggle the dashboard. This is optional: the dashboard and bridge work without Lualine, and the compact component is hidden in narrow windows and when the Claude Usage buffer is focused.

See [Enable Lualine integration](#enable-lualine-integration-optional) for a copy-ready configuration.

## Requirements

- Neovim 0.10+ is the plugin's intended minimum; your LazyVim version may require a newer editor.
- Claude Code with retained local transcripts; some accounts do not expose usage limits.
- Python 3.8+ only for the optional rate-limit bridge.
- Lualine is optional. Linux and macOS are primary targets; Windows is unverified.

## Install with LazyVim / lazy.nvim

Create `~/.config/nvim/lua/plugins/claude-usage.lua`. Select a revision that contains v1.1.0: use its development branch until merged to `main`, then pin `tag = "v1.1.0"` only after that tag is published:

```lua
return {
  {
    "IKHINtech/claude-usage.nvim",
    main = "claude-usage",
    branch = "main", -- requires v1.1.0 to be merged; pin tag after release
    event = "VeryLazy",
    cmd = {
      "ClaudeUsage", "ClaudeUsageToggle", "ClaudeUsageIntegrated",
      "ClaudeUsageFloat", "ClaudeUsageSidebar", "ClaudeUsageMenu",
      "ClaudeUsageRoom", "ClaudeUsageSetup", "ClaudeUsageHealth",
    },
    opts = {
      refresh_interval = 30,
      dashboard = {
        style = "integrated",
        integrated_height = 16,
        sidebar_width = 36,
        side = "right",
        compact = "auto",
        auto_open = false,
        remember_layout = false,
        unicode = true,
      },
      room = { enabled = true, animate = true, theme = "orbit" },
    },
  },
}
```

For all lazy commands, profile examples and an append-only Lualine integration, use [examples/lazyvim-github.lua](examples/lazyvim-github.lua) instead. If upgrading from a local ZIP, replace the previous local plugin spec (do not leave duplicate declarations), merge custom options, run `:Lazy sync`, restart, and regenerate the bridge command if the install path changed.

For offline/local installation, use [examples/lazyvim.lua](examples/lazyvim.lua) and the [full user guide](docs/USER_GUIDE.md#install-locally-linux--macos).

The v1.0.0 baseline passed the Linux/macOS Neovim compatibility matrix. v1.1.0 adds a new integration test and requires fresh acceptance.

## Integrated sidebar & UX (v1.1.0)

Open your Explorer, then run `:ClaudeUsageIntegrated`. The plugin attaches a native
horizontal split **below** a supported visible Explorer (Snacks Explorer split root,
neo-tree or nvim-tree), without replacing its buffer. If no suitable split exists,
or the Explorer is too short, it opens the normal side panel instead. Closing the
attached Explorer also closes the usage panel. Floating Explorer layouts are not anchors.

Recommended configuration for LazyVim (merge into your existing plugin opts):

```lua
dashboard = {
  style = "integrated", -- "float" and "sidebar" remain supported
  integrated_height = 16,
  sidebar_width = 36,   -- fallback width
  side = "right",       -- fallback side
  compact = "auto",     -- true, false, or auto for small/integrated panels
  auto_open = false,   -- opt in: a newly visible terminal running claude
  remember_layout = false, -- opt in: last mode and per-mode dimensions
},
```

Compact usage shows quota, context, total and requests; press `c` to expand
and see the full breakdown. All pages remain scrollable. Click the Menu row
(if Neovim mouse input is enabled), press Enter on it, or use `m`.
With auto-open enabled, only a terminal whose command is directly `claude`
(or its executable path) is detected, once per buffer, without stealing focus.
External terminals and shell-launched Claude processes are not detected.
Layout preferences store only dimensions and mode in
`stdpath("cache")/claude-usage-layout.json`; an explicit mode command overrides
the saved mode, and configured side still controls standalone docking.

## Enable Lualine integration (optional)

The dashboard spec alone does not insert a statusline component. Add the following **second plugin spec** inside the same returned LazyVim table, after the Claude Usage spec above. It preserves current Lualine sections and avoids inserting the same component twice.

```lua
{
  "nvim-lualine/lualine.nvim",
  optional = true,
  dependencies = { "IKHINtech/claude-usage.nvim" },
  opts = function(_, opts)
    opts.sections = opts.sections or {}
    opts.sections.lualine_x = opts.sections.lualine_x or {}
    local statusline = require("claude-usage.statusline")

    for _, item in ipairs(opts.sections.lualine_x) do
      if type(item) == "table" and item[1] == statusline.compact_text then
        return
      end
    end

    table.insert(opts.sections.lualine_x, 1, statusline.compact_component())
  end,
},
```

Run `:Lazy sync` and restart Neovim. If the component is still missing, verify that your window is at least 100 columns wide and the focus is on a normal editor buffer. This is the compact component's visibility condition. A custom Lualine setup that replaces sections later must insert the component in its final configuration instead.

For troubleshooting, run `:lua print(require("claude-usage").statusline())`. If it reports quota data, the bridge is working; check Lualine's final configuration.

The complete copy-ready configuration is available at [examples/lazyvim-github.lua](examples/lazyvim-github.lua).

## Enable Claude usage limits (optional)

1. Run `:ClaudeUsageSetup` in Neovim.
2. Back up your Claude Code settings JSON, usually `~/.claude/settings.json`.
3. Merge the generated `statusLine` property into the existing JSON. It replaces an existing custom statusline command; preserve that command or skip the bridge if you prefer.
4. Restart Claude Code, complete a turn, then run `:ClaudeUsageRefresh`.

**When switching from a local installation to GitHub/lazy.nvim, run `:ClaudeUsageSetup` again.** The old bridge may refer to the former local plugin path. Repeat for every configured monitoring profile. Local token analytics works without this bridge.

## Commands

| Command                                            | Description                        |
| -------------------------------------------------- | ---------------------------------- |
| `:ClaudeUsage`                                     | Open usage dashboard               |
| `:ClaudeUsageAnalytics`                            | Analytics pages                    |
| `:ClaudeUsageAgents`                               | Agent monitor                      |
| `:ClaudeUsageForecast`                             | Forecast and targets               |
| `:ClaudeUsageAccounts`                             | Profile/workspace panel            |
| `:ClaudeUsageAccount [name]`                       | Switch monitoring profile          |
| `:ClaudeUsageWorkspace [name/path]`                | Select workspace filter            |
| `:ClaudeUsageRoom`                                 | Orbit Room                         |
| `:ClaudeUsageToggle`                               | Toggle panel                       |
| `:ClaudeUsageFloat` / `:ClaudeUsageSidebar`        | Switch presentation                |
| `:ClaudeUsageIntegrated`                          | Open below an active Explorer      |
| `:ClaudeUsageMenu`                                | Choose a dashboard page             |
| `:ClaudeUsageRefresh` / `:ClaudeUsageReindex`      | Refresh / rebuild transcript index |
| `:ClaudeUsageSetup`                                | Print statusline bridge config     |
| `:ClaudeUsageHealth` / `:checkhealth claude-usage` | Diagnostics                        |

Dashboard keys: `1`–`9` switch pages, `r` refreshes, `s` toggles sidebar/float, `i` switches integrated/sidebar, `c` toggles compact, `m` opens the navigation menu, `p` selects profile, `w` selects workspace, `q` or Esc closes, `?` shows help. No default global keymaps.

## Privacy and limitations

The plugin reads recent local JSONL transcripts and maintains profile-specific numerical history. It never edits Claude settings automatically. Transcript-derived metrics are local observations, not subscription billing or complete cloud usage. Agent activity is inferred. XP is capped per active date and uses a rolling 365-day record. Missing, oversized or malformed logs can result in partial coverage. Forecast history is atomic but last-writer-wins across simultaneous instances. See the [user guide](docs/USER_GUIDE.md#data-privacy-and-limitations) and [security policy](SECURITY.md).

## Documentation and development

- [Full user guide](docs/USER_GUIDE.md)
- [Configuration examples](examples/)
- [Release and acceptance checklist](RELEASE.md)
- [Panduan publikasi GitHub (Indonesia)](docs/PUBLISH_ID.md)
- [Changelog](CHANGELOG.md)
- [Contributing](CONTRIBUTING.md)
- Native help: `:help claude-usage.txt`

Run `./scripts/test.sh` from the project root. The source candidate has passed standalone Lua and Python tests, but native editor integration and CI must still be executed on target systems.

### Regenerate documentation previews

The PNGs in `docs/previews/` are reproducible synthetic illustrations. To regenerate, install Lua (or texlua), Pillow and DejaVu Sans Mono, then run:

```sh
python3 scripts/render_readme_previews.py
```

No Claude Code process, credentials, live transcript, or network connection is required.

## License

[MIT](LICENSE). All bundled code and the Orbit Room artwork are an independent implementation; no source or proprietary artwork from the VS Code extension is included.
