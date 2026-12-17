# claude-usage.nvim v1.0.0-rc.1

First public release candidate for the v1.0.0 line.

## Highlights

- Native usage dashboard, floating window, sidebar and optional Lualine integration.
- Local hourly and seven-day token analytics, model/project breakdown and API-equivalent cost estimate.
- Transcript-based subagent monitor, quota forecast, notifications and profile/workspace selection.
- Original Orbit Room with activity visualization, locally persisted date-based XP, levels and achievements.
- Bounded transcript parser, recovery from malformed data, reindex command and native Neovim health checks.
- Local-only monitoring: no direct API calls, credential access or automated settings edits.

## Installation

See the README and examples/lazyvim-github.lua. This candidate is intended for early testing; stable release is gated on CI and manual runtime validation. If migrating from the earlier local install, regenerate the optional bridge with :ClaudeUsageSetup.

## Known limitations

Agent status is inferred, not a process heartbeat. Rate-limit data depends on the Claude statusline. Local transcripts may be incomplete. Forecast history remains last-writer-wins across simultaneous Neovim instances. Neovim 0.10+ Linux/macOS are intended targets, not a completed compatibility certification. Windows remains unverified.
