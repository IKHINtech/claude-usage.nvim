# claude-usage.nvim

Native Neovim usage monitor for Claude Code, designed to fit into a terminal-first workflow and LazyVim.

**Development:** v1.1.0 — Integrated Sidebar & UX Improvements. Run the CI matrix and target-machine Explorer acceptance before publishing this version. This is an independent community project; it is not affiliated with or endorsed by Anthropic, Claude Code, or the Crab Usage VS Code extension.

## Features

- **Usage:** 5-hour and 7-day rate-limit snapshots, context window and daily local token usage.
- **Analytics:** hourly and seven-calendar-day usage, model and project breakdown, optional API-equivalent cost estimates.
- **Agents:** recent transcript-based session and subagent activity. Not a process heartbeat.
- **Forecast:** observed quota pace and optional notifications.
- **Profiles/workspaces:** isolated Claude configuration directories and cache, with workspace filtering.
- **Orbit Room:** original ASCII mascot, inferred activity, levels, XP, daily streaks and achievements.
- **Native UI:** floating window, sidebar, buffer-local shortcuts and colorscheme-linked highlights.
- **LazyVim:** ready-to-copy spec and optional compact Lualine integration without replacing existing sections.

No background HTTP requests, OAuth credential extraction, external database, or Node.js runtime. The optional Python bridge reads the Claude Code statusline JSON and saves only allowlisted data locally.

## Preview

Representative text output with synthetic fixture data, not a live screenshot:

```text
CLAUDE USAGE
Profile: work | all
Session / 5h  42%
[===============---------------------]
Weekly / 7d  68%
[========================------------]
Context window  31%
[===========-------------------------]

TODAY / LOCAL TOKENS
Total                          2,480,000
Requests                             186
```

Orbit Room (press `9`):

```text
ORBIT ROOM / LOCAL
work / api
 +--------------------+
 |       .-^-.        |
 |      [o_o]         |
 |      /|+|\  .      |
 |       / \          |
 +--------------------+
Activity observed ~
Crew desks: [A~] [A~] [--]
Work? 1 | Agent? 2 | ? 0

PROFILE PROGRESS / 365 DAYS
Level 2 | 60 XP
[##--------] 40 XP to next
Streak 5d | Active 5d
Achievements 3/5
[+] First Signal
[+] Crew Link
[+] Steady Orbit
```

Actual layout adapts to terminal size and uses Neovim's highlight groups. Missing/stale metrics are clearly marked; all quotas depend on the data Claude Code supplies.

## Requirements

- Neovim 0.10+ is the plugin's intended minimum; your LazyVim version may require a newer editor.
- Claude Code with retained local transcripts; some accounts do not expose usage limits.
- Python 3.8+ only for the optional rate-limit bridge.
- Lualine is optional. Linux and macOS are primary targets; Windows is unverified.

## Install with LazyVim / lazy.nvim

After the GitHub repository is published, create `~/.config/nvim/lua/plugins/claude-usage.lua`:

```lua
return {
  {
    "IKHINtech/claude-usage.nvim",
    main = "claude-usage",
    branch = "main", -- replace with tag = "v1.1.0" once published
    event = "VeryLazy",
    cmd = { "ClaudeUsage", "ClaudeUsageRoom", "ClaudeUsageSetup", "ClaudeUsageHealth" },
    opts = {
      refresh_interval = 30,
      dashboard = { style = "float" },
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

[![CI](https://github.com/IKHINtech/claude-usage.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/IKHINtech/claude-usage.nvim/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/IKHINtech/claude-usage.nvim)](https://github.com/IKHINtech/claude-usage.nvim/releases/latest)
![Neovim](https://img.shields.io/badge/Neovim-0.10%2B-green)
![License](https://img.shields.io/badge/License-MIT-blue)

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

## License

[MIT](LICENSE). All bundled code and the Orbit Room artwork are an independent implementation; no source or proprietary artwork from the VS Code extension is included.
