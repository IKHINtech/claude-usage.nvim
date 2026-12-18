# claude-usage.nvim v1.0.0

The first stable release of claude-usage.nvim, a native Claude Code usage monitor for Neovim and LazyVim.

## Features

- Session (5-hour) and weekly (7-day) usage monitoring.
- Context window monitoring.
- Daily and weekly token analytics.
- Model and project breakdown.
- Subagent monitoring.
- Usage forecasting and notifications.
- Multi-account profiles and workspace filtering.
- Floating dashboard and docked sidebar.
- Orbit Room with animated mascot, XP, levels, streaks and achievements.
- Optional Lualine integration.
- Native health checks and transcript recovery.

## Compatibility

- Neovim 0.10+
- LazyVim and lazy.nvim
- Linux and macOS

All four GitHub Actions compatibility jobs passed.

## Privacy

All monitoring is performed locally. No credential extraction, external telemetry, or additional API requests.

## Known limitations

Usage limits depend on data provided by Claude Code. Agent activity is inferred from local transcripts, and malformed transcript records may result in partial usage totals.

Released under the MIT License.
