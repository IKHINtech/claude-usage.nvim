# claude-usage.nvim v1.1.0 — User guide

Native Neovim Lua usage monitor for Claude Code. This independent project focuses on monitoring, without copying the VS Code extension's artwork, interface, games, or source code.

## Implemented

- Local daily token totals (input, output, cache creation, cache read) and request count.
- Deduplication of streamed response snapshots by message ID + request ID, using per-field maxima, also across files.
- Incremental transcript scanning in short scheduled batches; no synchronous network operations.
- Opt-in Python statusline bridge for Claude Code's documented 5-hour, 7-day and context metrics.
- Lualine component, native statusline function, colored thresholds, quick summary, manual refresh and diagnostics.
- Separate configuration and cache paths for different Claude accounts.
- Native floating dashboard and docked left/right sidebar with progress meters, local token breakdown and reset countdown.
- Live dashboard redraw from engine changes; one-second countdown while the panel is open.
- Colorscheme-compatible highlights, configurable sizes, ASCII fallback, buffer-local keyboard shortcuts.

## Requirements

- Neovim 0.10+.
- Claude Code with a signed-in account for usage limits. Some account types do not expose rate limits.
- Python 3.8+ only for the optional statusline bridge. No third-party Python packages.
- Lualine optional. Linux/macOS are the initial target; Windows support is not verified.

## Install locally (Linux / macOS)

Extract the source archive. From the directory containing the extracted folder:

```sh
mkdir -p ~/.local/share/nvim/local-plugins
cp -r claude-usage.nvim ~/.local/share/nvim/local-plugins/
```

For Lazy.nvim create `~/.config/nvim/lua/plugins/claude-usage.lua` (adjust for your distribution):

```lua
return {
  {
    dir = vim.fn.expand("~/.local/share/nvim/local-plugins/claude-usage.nvim"),
    name = "claude-usage.nvim",
    main = "claude-usage",
    lazy = false,
    opts = {
      refresh_interval = 30,
      stale_after = 900,
      python = "python3",
    },
  },
}
```

Without a plugin manager:

```lua
vim.opt.runtimepath:prepend(vim.fn.expand("~/.local/share/nvim/local-plugins/claude-usage.nvim"))
require("claude-usage").setup()
```

Restart Neovim. Run `:ClaudeUsageHealth` to verify the local Claude directory and transcript scan.

## Upgrade from v0.1.0 through v0.7.0

Close Neovim and copy the extracted folder over the existing local plugin directory, keeping that path unchanged. Your existing setup options and statusLine command remain compatible; no new Claude login or configuration is needed if the Phase 1 bridge works.

```sh
cp -r claude-usage.nvim ~/.local/share/nvim/local-plugins/
```

Restart Neovim and run `:ClaudeUsage`. If you had bound the Phase 1 notification to a shortcut, use `:ClaudeUsageSummary` to retain that behavior.

## LazyVim (recommended)

Copy the included spec instead of replacing your existing Lualine configuration:

```sh
cp ~/.local/share/nvim/local-plugins/claude-usage.nvim/examples/lazyvim.lua \
  ~/.config/nvim/lua/plugins/claude-usage.lua
```

If you already have a Claude Usage plugin spec in another file, remove the duplicate spec or merge your personal options into the new one. The bundled spec includes ClaudeUsageAgents, ClaudeUsageForecast, ClaudeUsageReindex, ClaudeUsageRoom and profile/workspace switching commands and loads on VeryLazy, on a command, or as a dependency of Lualine. It appends a compact 5h/7d component while preserving LazyVim's existing Lualine sections and options; it will hide in narrow terminals (<100 columns), and clicking it toggles the panel. No global keymaps are imposed. Previous examples using <leader>cs can conflict with LazyVim's symbols mapping; remove those mappings if they were installed. Use :ClaudeUsageToggle or add a checked, unused key locally. The plugin does not require LazyVim.

Run :Lazy to verify loading, then :ClaudeUsageHealth and :ClaudeUsageAnalytics. A specification contract test is included; the real LazyVim runtime is not available in the build environment.

## Configure usage limits (one-time, opt-in)

1. In Neovim run `:ClaudeUsageSetup` and inspect the printed JSON. Alternatively copy the JSON using `:lua vim.fn.setreg("+", require("claude-usage").setup_info())` if your clipboard provider is available.
2. **Back up** your existing Claude settings file (usually `~/.claude/settings.json`; for custom accounts use the matching configuration directory).
3. Merge only the printed `statusLine` property into that JSON. Do not overwrite unrelated settings. If a custom statusLine is already configured, this replaces it; save the old command first or leave this bridge disabled.
4. Start/restart Claude Code and complete a turn. Run `:ClaudeUsageRefresh` in Neovim.

The bridge also outputs a small statusline in Claude Code. The Claude Code statusline is called by Claude itself, not by Neovim. No new OAuth login, token handling, or HTTP calls are performed by this plugin. If metrics are missing they show `--`, never an invented 0. `~` means the last snapshot is older than `stale_after`. An expired rate-limit window shows `--` until Claude supplies new data. Context is shown for a matching workspace; if several sessions use it, the newest context snapshot is used.

For an existing Claude statusline that must stay untouched, do not change the settings; daily transcript totals still work. A custom wrapper can call the bridge while retaining your own renderer; it must pass the same JSON input to both commands.

## Lualine

Add the following component to your existing section (not a replacement for your whole config):

```lua
require("lualine").setup({
  sections = {
    lualine_x = {
      require("claude-usage.statusline").component(),
      "encoding", "filetype",
    },
  },
})
```

Make sure the plugin loads before Lualine (e.g. set it as a dependency in the Lualine spec).
For LazyVim or an existing Lualine spec, append this component to the existing `opts.sections.lualine_x` list instead of reinitializing Lualine. Example display: `Claude 5h 42% | 7d 68% | CTX 31% | Today 2.48M`.

Native statusline alternative (replaces the existing statusline; append if desired):

```lua
vim.o.statusline = "%!v:lua.require('claude-usage').native_statusline()"
```

## Commands

| Command | Action |
| --- | --- |
| `:ClaudeUsage` | Open configured dashboard (float by default) |
| `:ClaudeUsageFloat` | Open floating dashboard |
| `:ClaudeUsageAnalytics` | Open seven-day analytics dashboard |
| `:ClaudeUsageAgents` | Open local subagent monitor |
| `:ClaudeUsageRoom` | Open Orbit Room |
| `:ClaudeUsageForecast` | Open quota forecast, burn and daily target |
| `:ClaudeUsageAccounts` | Show profile/workspace panel |
| `:ClaudeUsageAccount [name]` | Choose/switch monitoring profile |
| `:ClaudeUsageWorkspace [name or path]` | Choose/filter workspace |
| `:ClaudeUsageSidebar` | Open docked sidebar |
| `:ClaudeUsageIntegrated` | Open below the active Explorer |
| `:ClaudeUsageMenu` | Select dashboard page |
| `:ClaudeUsageToggle` | Toggle the dashboard |
| `:ClaudeUsageClose` | Close the dashboard |
| `:ClaudeUsageSummary` | Show the Phase 1 notification summary |
| `:ClaudeUsageRefresh` | Reload bridge snapshots and scan local transcript changes |
| `:ClaudeUsageReindex` | Rebuild the current transcript index |
| `:ClaudeUsageSetup` | Show the statusLine config; never edits settings |
| `:ClaudeUsageHealth` | Show configuration, availability and scan status |

## Dashboard

- `1`: main usage panel.
- `2`: hourly token chart (today).
- `3`: seven local calendar days token chart.
- `4`: model breakdown (seven days).
- `5`: project breakdown (seven days).
- `6` / `g`: local agent crew and session activity.
- `7` / `f`: forecast, daily target, recent token spike.
- `8`: profile/workspace panel.
- `9`: Orbit Room.
- `p`: select monitoring profile.
- `w`: choose workspace filter.
- `a`: toggle between usage and weekly analytics.
- `r`: Refresh limits and transcript scan.
- `s`: Switch between floating window and sidebar.
- `q` / Esc: Close panel.
- `h`: View health diagnostic.
- `?`: Help. Scroll with standard Neovim keys (`j`, `k`, Ctrl-d, Ctrl-u).

Only one dashboard is open at a time. The dashboard refreshes from the existing engine and counts down locally once per second; closing it stops that countdown timer but does not disable statusline monitoring. The window uses a scratch buffer and does not alter project files. If you use a very small terminal, scroll to see all rows.

The usage thresholds are below 50% (normal), 50–79% (warning), and 80% or more (critical); stale/missing values use muted highlights. Colors link to the current Neovim theme's Title, Comment, DiagnosticOk, DiagnosticWarn and DiagnosticError. You can override `ClaudeUsageHeading`, `ClaudeUsageMuted`, `ClaudeUsageNormal`, `ClaudeUsageWarning`, and `ClaudeUsageCritical` in your colorscheme.

Optional keymaps:

```lua
-- Check :map for conflicts before choosing your own global shortcuts.
-- Default: no global keys. Use :ClaudeUsageToggle or :ClaudeUsageAnalytics.
```

## Configuration

```lua
require("claude-usage").setup({
  refresh_interval = 30, -- seconds, minimum 5
  stale_after = 900, -- seconds
  python = "python3",
  config_dir = "~/.claude", -- optional; env CLAUDE_CONFIG_DIR otherwise
  -- cache_dir = "/absolute/path/custom-usage-cache", -- optional
  agents = {
    enabled = true,
    history_hours = 24, -- 1..168 hours from local transcripts
    stale_after = 600, -- unresolved agents become UNKNOWN after this silence
    session_stale_after = 150,
    session_tool_stale_after = 600,
    show_statusline = true,
  },
  pricing = {
    enabled = true,
    rates = {}, -- custom USD rates per million tokens, by exact model ID
  },
  dashboard = {
    style = "float", -- or "sidebar"
    width = 52,
    height = 29,
    sidebar_width = 40,
    side = "right", -- or "left"
    border = "rounded",
    unicode = true, -- false forces ASCII meters
  },
})
```

Default bridge location is Neovim's cache folder, with a hash of the resolved Claude configuration directory to distinguish accounts. Use a different cache directory for each account, and configure Claude's corresponding statusline bridge with that path. Rate limits refer to the account; token totals are local to the selected transcript directory. On Windows set `python = "python"` if that is the executable name and check the shell quoting in the generated command.

## Phase 6: profile and workspace isolation

Existing single-profile installations continue to work with the original config_dir/cache_dir options and untagged statusline snapshots. Multiple profiles are opt-in. Use distinct Claude Code configuration directories (and separate logins) to monitor personal and work usage:

```lua
profiles = {
  personal = {
    config_dir = "~/.claude",
  },
  work = {
    config_dir = "~/.claude-work",
    workspaces = {
      api = "~/Projects/api",
      eps = "~/Project/eps",
    },
  },
},
active_profile = "personal",
workspace = "all",
persist_forecast = true,
```

These are monitoring profiles, not authenticated identity records. Claude Code must actually be launched with the matching CLAUDE_CONFIG_DIR and account. From a shell, e.g.:

```sh
CLAUDE_CONFIG_DIR="$HOME/.claude" claude
CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude
```

For each profile, select it with :ClaudeUsageAccount personal or :ClaudeUsageAccount work, run :ClaudeUsageSetup, and merge the generated statusLine key into that profile's settings.json (back up existing config). Run a Claude turn in the matching directory environment. Named profiles require tagged snapshots written by this v0.6.0 bridge, so legacy untagged cache entries are ignored for explicit profiles. The bridge refuses a configured directory mismatch.

:ClaudeUsageAccount opens the Neovim UI selector (including LazyVim's configured picker). :ClaudeUsageWorkspace lets you choose all, cwd, named workspaces, or observed project paths; you can also pass an absolute directory, e.g. :ClaudeUsageWorkspace /home/me/Project/eps. The cwd mode follows the current working directory. Paths match at directory boundaries; unknown/inferred project paths are excluded when filtering. Project filtering applies to the local token/analytics/agent views, not the account-wide quota, forecast, daily target or notifications. Context uses the selected workspace root or current directory. The selected workspace is remembered per profile for this Neovim process; the initial profile on restart is configured by active_profile.

Only the selected profile is actively monitored. The plugin never changes Claude credentials, switches login sessions, reads OAuth tokens or changes CLAUDE_CONFIG_DIR. Keeping two different logins in the very same config directory cannot be distinguished. If you repurpose a directory for a different login, remove its dedicated bridge cache/history first or choose a fresh directory. Do not use two profiles with overlapping config or cache directories. No values are automatically uploaded, shared or summed between profiles.

Forecast persistence stores only numeric sample timestamps, percentages, reset timestamp and hashed configuration directory identity in forecast-history.json inside each profile's cache. The file is atomically replaced and only restored when profile identity, current reset horizon, trend continuity and freshness meet validation criteria. Set persist_forecast=false to disable reading/writing. Multiple Neovim processes using the same profile can independently notify; the latest atomic history writer wins, so this is not a shared alert ledger. Alert deduplication remains in-memory per activation. Forecast history normally restores only if the last observation is fresh enough (default 15 minutes) and has not crossed its reset. Old history is not interpreted as fresh quota.

## Phase 5: forecast, daily targets and notifications

Open `:ClaudeUsageForecast` or press 7/f in the dashboard. Existing bridge and configuration paths are unchanged. The forecast estimates percentage-point usage per hour from distinct statusline snapshots within the same observed reset window. Default minimum: 3 snapshots spanning 5 minutes, with at least one percentage point of net growth. The samples are persisted per profile in Phase 6 when enabled; validation discards stale/expired or invalid history. Repeated snapshots, stale data, decreases, changed reset timestamps and gaps do not fabricate usage. If a projection is already in the past, the UI requests a new sample.

Forecasts are linear trend estimates, not guarantees; they do not assume tokens map to account quota. A projected wall after reset does not promise remaining capacity. Claude's statusline only changes when Claude supplies snapshots; Neovim refresh does not request new account data.

Configure monitoring:

```lua
monitoring = {
  enabled = true,
  daily_target_tokens = 2000000, -- 0 disables target
  lookback_seconds = 3600,
  min_samples = 3,
  min_span_seconds = 300,
  min_delta_pp = 1,
  max_gap_seconds = 900,
  burn_multiplier = 3,
  burn_min_requests = 5,
  burn_min_tokens = 10000,
  burn_max_age_seconds = 600,
  agent_max_age_seconds = 600,
  notifications = {
    enabled = true,
    thresholds = {50, 80, 95},
    notify_initial = false,
    forecast = true,
    agents = true,
    burn = true,
    target = true,
  },
},
```

Daily target counts local input/output/cache tokens combined (not a quota, spending cap or billing limit). Target is opt-in; notifications use Neovim's existing vim.notify, so LazyVim's configured notification UI handles delivery. No additional dependency or external notification service. Quota alerts trigger only once per observed reset window/threshold; a jump across multiple thresholds reports the highest crossed. Forecast warning occurs at most once per observed window. Daily target alerts once per local date. Agent notifications aggregate confirmed terminal outcomes newly observed after the initial scan; historical completions and unresolved/stale agents do not generate completion alerts. A spike compares the most recent deduplicated request with the average of all earlier requests in the local day; by default at least 5 prior requests, 10k tokens and 3x growth. Multiple responses between scans may be missed by this latest-request detector. Deduplication is in-memory per active profile activation; multiple Neovim instances can independently notify. Setting notifications.enabled=false keeps forecast calculations but silences notifications. Setting monitoring.enabled=false disables the feature.

## Phase 4: local agent monitoring

Run `:ClaudeUsageAgents` or press 6/g in the dashboard. This scans the same local JSONL files used for usage analytics. Existing legacy statusLine configuration is compatible; named profiles use tagged bridge snapshots. No hooks, credentials, third-party server or extra API calls are required. For more frequent observation, set refresh_interval=10 (minimum 5). The default remains 30 seconds to limit overhead; duration counters update locally once per second while the crew panel is open.

Detection supports top-level Agent/Task tool-use records, matching tool-result IDs, background acknowledgements, and terminal task notifications in user, queue-operation and attachment records. Agent transcript files under subagents/agent-*.jsonl are matched only when an explicit agent ID connects them. Nested/unlinked logs can appear separately; they do not increase the count of known active calls.

Status meanings:
- ACTIVE?: a known invocation without a recorded terminal outcome, with recent observation. Not a process heartbeat or guaranteed currently executing.
- COMPLETED / FAILED / STOPPED: matching terminal evidence in the transcript.
- RECENT LOG: recent activity in an agent transcript without an explicit parent invocation link.
- UNKNOWN: unresolved and stale (no fresh matching observation within stale_after). This is not evidence of failure or a stuck agent.
- Session Working?/Idle/? counts refer to observed main-thread histories within history_hours, not live OS processes.
- W~N and A~N in statusline denote inferred recent working sessions and unresolved recent known agent calls. Absent labels are not proof of zero activity.

The crew shows model if observed in the linked agent log, requested model if present in the invocation, and otherwise unavailable. Token totals show the harness-reported total when available, otherwise deduplicated local agent log tokens. They are never added again to aggregate analytics totals. Reported and logged totals are different measures. Reported duration is preferred; otherwise use timestamps. Unknown/unlinked entries show observed span rather than a fabricated live countdown.

Only identifiers, agent type, model, timing, numeric usage and minimal state are retained in memory. No prompts, task descriptions, tool arguments or response text are saved by the agent monitor. Analytics already reads local logs and retains project paths. Monitoring covers recent retained logs under the configured Claude directory (all local projects), not remote/cloud agent processes or missing transcript files. Transcript schema is unofficial and may change. No exact percentage of agent progress is claimed.

## Analytics and pricing

The analytics page aggregates deduplicated local usage into today's 24 clock-hour buckets and seven local calendar dates (today plus six previous dates). Weekly history is **not** the rolling Claude subscription quota window. The bars are relative to the peak shown, not percentages of account limit. On DST fall-back, repeated clock hours combine in the same bucket. Model/project breakdowns use seven days. Project grouping uses the transcript's cwd (not necessarily a Git root), with directory name as fallback. Only retained transcripts can be counted.

API equivalent cost estimates use standard first-party token prices per model (USD per million tokens) from https://platform.claude.com/docs/en/about-claude/pricing (checked December 16, 2026). The bundled price list is deliberately limited to supported fixed-rate model IDs. Unknown models, including unsupported tiered models, remain unpriced; they are not counted as free. If some requests are unpriced, the known subtotal is explicitly marked partial. Cache writes with no TTL breakdown are estimated at the five-minute write rate and flagged. Actual subscription charges, fast mode, region/long context surcharges, tool fees, discounts and taxes are not represented. No external pricing fetch occurs.

Set pricing.enabled=false to turn off estimates or override rates with fields input, output, cache_5m, cache_1h, cache_read:

```lua
pricing = {
  enabled = true,
  rates = {
    ["claude-sonnet-4-6"] = {
      input = 3, output = 15, cache_5m = 3.75,
      cache_1h = 6, cache_read = 0.30,
    },
  },
}
```

## Phase 7: Orbit Room and progression

Open `:ClaudeUsageRoom` or press 9 in any dashboard. The original ASCII mascot and up to three crew desks depict recently observed sessions/agents in the selected workspace, with an overflow count when more than three known calls are recently active. A~ is inferred, not a process heartbeat; -- is an unoccupied display slot, not proof that Claude is inactive. The mascot animates each second only when activity is inferred and the room is visible. The minimal theme hides the detailed artwork.

```lua
room = {
  enabled = true,
  persist = true,
  animate = true,
  theme = "orbit", -- or "minimal"
},
```

Progress is account-wide for the selected monitoring profile, even when the workspace is filtered. It is a rolling 365-local-calendar-day record, not a productivity score, token counter or assessment of work quality. Each date with observed usage earns 10 XP; a date with at least one confirmed linked agent completion earns a single 5 XP bonus (completion also qualifies as activity). Failed, stopped and unlinked agents do not qualify for that bonus. Maximum 15 XP per date; repeated scans, additional requests and extra agent completions do not add XP. Level 1 starts at zero; every 50 XP advances a level. The current streak counts consecutive active dates through today or yesterday if today's activity has not yet been recorded. Achievement eligibility is based on the same rolling record: first active day, first confirmed completion day, 3- and 7-day streaks, and 30 active dates.

On initial scan, retained local usage from the preceding seven calendar dates (including today) can qualify; confirmed agent completion history is limited by agents.history_hours. Missing/deleted logs and offline activity outside the scan window cannot be backfilled. XP, levels and achievements can decrease when dates age out. Persistence stores only date flags and profile identity in room-progress.json within the existing profile-specific cache. Existing files are merged under an exclusive directory lock before atomic replacement. Other Neovim instances retry during subsequent scans; there is no blocking wait. An abrupt crash may leave an empty .room-progress.lock directory; after closing all Neovim instances using that cache, remove it to resume writes. Set room.persist=false for memory-only progression, or room.enabled=false to disable it. Disabling does not delete prior records. Delete room-progress.json while Neovim is closed to reset stored history; retained logs can repopulate progress on the next scan. No extra network calls, Python dependencies or global mappings.

## Data, privacy and limitations

- Read-only access to Claude transcripts beneath `projects/`; scans files modified in the last nine rolling days and reports seven local calendar days of recorded usage. Lines must end with a newline; appended partial lines are processed once complete.
- The initial scan of large active transcripts can take time. The in-memory index is rebuilt when Neovim restarts. No prompts or credentials are written to the plugin cache. Files changed in place while growing may require :ClaudeUsageReindex to rebuild the index; append-only transcripts are the supported normal case. Changed inode/device, truncation, and same-size rewrites detected during a suspended read discard suspect records and retry on the next scan. Symlink entries are not traversed. A configurable per-line limit (default 8 MiB, range 1 KiB–32 MiB) discards oversized lines until the next newline. Malformed and oversized rows and I/O failures mark coverage partial and suppress transcript-derived alerts until a clean scan; quotas remain independent. Partial daily totals are prefixed with ~. A missing projects directory is reported as unavailable rather than a known zero.
- Bridge snapshots contain only allowlisted rate/context values, model display name and local workspace path. Snapshots are written atomically, per hashed session key, using restrictive permissions where supported. Old snapshots are ignored after seven days; they are not automatically deleted in Phase 1. Delete the dedicated cache directory when no longer needed.
- No telemetry, outbound requests, OAuth credential access, or automatic editing of Claude settings.
- Session/weekly stats are not guaranteed to update while Claude is idle. Context data is selected by current working directory; multiple sessions in one project show the newest available snapshot.
- Usage record formats may change. Request count is deduplicated usage records, not necessarily number of user prompts. Token totals include cache creation and cache read.
- Phase 8 includes bounded input framing, scan recovery, diagnostics, non-blocking progress locking and CI. Forecast history remains atomic last-writer-wins; it is not a transaction-merged store. Local source validation passed; real-device and CI acceptance remain pending until run on the target machines.

## Phase 8: release and troubleshooting

- `:ClaudeUsageReindex`: cancel the current scan, rebuild the transcript index from disk, and restart periodic refresh without changing the profile or deleting cache/history.
- `:ClaudeUsageHealth`: notify scan coverage (including I/O, malformed and oversized counters), bridge and cache status.
- `:checkhealth claude-usage`: native Neovim diagnostics.
- `scanner = { max_line_bytes = 8 * 1024 * 1024 }`: optionally adjust the maximum JSONL line size. Larger limits can increase CPU/memory usage. Restart/reindex after adjustments.
- Invalid setup options are validated before replacing the working engine. The UI uses read-only internal view snapshots to avoid deep copying large analytics and crew histories every second.

See [RELEASE.md](../RELEASE.md) for the exact release gate, GitHub instructions and target-machine acceptance checks. The packaged source is versioned 1.1.0; CI and native runtime checks must pass before labeling the release stable. See the README integrated sidebar section for new configuration.

## Tests

```sh
./scripts/test.sh
# Or run the actual Neovim integration directly:
nvim --headless -u NONE -l tests/headless.lua
```

The standalone Lua tests can be run with `lua tests/test_usage.lua`, `lua tests/test_rates.lua`, `lua tests/test_dashboard_view.lua`, `lua tests/test_dashboard_lifecycle.lua`, `lua tests/test_analytics.lua` `lua tests/test_lazyvim.lua` `lua tests/test_agents.lua` `lua tests/test_monitor.lua`, `lua tests/test_profiles.lua`, `lua tests/test_profile_switch.lua` and `lua tests/test_history_store.lua`, `lua tests/test_progression.lua`, `lua tests/test_progression_store.lua` (or `texlua`). Python suite, syntax checks and standalone Lua tests (including the dashboard renderer and mocked window lifecycle) were executed in the build environment; Neovim and LazyVim were not installed there, so run the provided headless test on the target machine and then verify :ClaudeUsageAnalytics and :ClaudeUsageRoom inside your LazyVim configuration. The GitHub Actions workflow exercises Neovim 0.10.4 and stable on Ubuntu and macOS and a real lazy.nvim/Lualine smoke test; this workflow has not run in this environment.

Claude Code documentation: https://code.claude.com/docs/en/statusline
Neovim documentation: https://neovim.io/doc/user/lua.html

License: MIT (original implementation; no bundled VSIX assets).
