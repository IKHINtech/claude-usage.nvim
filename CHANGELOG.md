# Changelog

## 1.1.0 — Integrated Sidebar & UX Improvements (2026-12-18, candidate)

- Native integrated panel below Snacks Explorer split root, neo-tree or nvim-tree; fall back to standard sidebar when no appropriate anchor exists.
- Automatic compact usage and Orbit Room, plus manual compact toggle.
- Page menu with keyboard/mouse navigation; existing shortcuts retained.
- Optional once-per-terminal auto-open without focus stealing and local layout preference persistence.
- Added Explorer detection, render and native split/terminal lifecycle regression tests; actual LazyVim Explorer acceptance remains required.

## GitHub publication preparation (2026-12-17)

- Public README, complete user guide, remote LazyVim spec for IKHINtech/claude-usage.nvim, contribution and security policies, issue/PR templates.
- Staged-file preflight, remote spec regression, and release candidate/stable publication checklist.
- No runtime feature changes relative to Phase 8; repository publication and native CI are pending.

## 1.0.0 — Phase 8 (2026-12-16, source release; runtime acceptance pending)

- Bounded JSONL framing, overflow recovery, malformed row accounting, concurrent truncate/replace detection and stricter timestamp/token validation.
- Partial coverage warnings; suppress local-data alerts on incomplete scans.
- Transactional option validation, native checkhealth, manual reindex, and lighter read-only dashboard views.
- Exclusive room history write lock and bounded bridge input, subsecond snapshots, deterministic legacy tie breaks.
- Portable test runner, GitHub Actions Linux/macOS Neovim matrix, native lazy.nvim/Lualine smoke test and release checklist.

Validated here: standalone Lua, Python bridge, Lua syntax and archive integrity. Native Neovim, actual LazyVim and remote CI acceptance are pending.

## 0.7.0 — Phase 7 (2026-12-16)

- Original Orbit Room mascot, animated inferred activity, crew desk visualization and minimal theme.
- Profile-wide rolling 365-day progression: capped daily XP, levels, streaks and five achievements.
- Validated, profile-bound date history with merged atomic persistence; no raw transcript content or additional network calls.
- New ClaudeUsageRoom command and buffer-local 9 shortcut, included in LazyVim spec.
- Renderer, storage, duplicate prevention, progression and profile isolation tests.

Known limits: inferred activity is not a live heartbeat; progression depends on retained observed logs, may expire, and concurrent writers are not locked. Real Neovim/LazyVim runtime remains unverified here.

## 0.6.0 — Phase 6 (2026-12-16)

- Named monitoring profiles with distinct configuration/cache directories and explicit tagged bridge snapshots.
- Profile picker, workspace picker, directory-boundary filtering, remembered workspace selection and cwd mode.
- Generation-scoped scan/timer cancellation on profile/workspace switch; account-level quota and alerts separated from scoped views.
- Validated, atomic numeric forecast-history storage per profile; legacy single-profile mode remains compatible.
- LazyVim commands/spec updated; tests for profile isolation, bridge guard, history storage, and mocked switching orchestration.

Known limits: one active profile per Neovim instance, no authentication switching, alert state stays in memory, multiple instances use last-writer-wins history. Real Neovim/LazyVim runtime has not been verified here.

## 0.5.0 — Phase 5 (2026-12-16)

- Quota forecast using distinct fresh snapshots per reset window, with conservative insufficient/steady/stale states.
- Native forecast dashboard, daily local token target and recent request spike detection.
- Deduplicated threshold, projected exhaustion, target and confirmed agent outcome notifications via vim.notify.
- LazyVim spec includes ClaudeUsageForecast; keyboard 7/f; no additional dependencies or API calls.
- Unit tests for forecast validity, notification suppression, target and spike calculation, and renderer layout.

Known limitations: forecast and alert dedupe are in-memory per Neovim instance, quota information depends on Claude bridge observations, and actual Neovim/LazyVim runtime remains untested here.

## 0.4.0 — Phase 4 (2026-12-16)

- Transcript-based Agent/Task invocation tracking and synchronous/background completion matching.
- Crew dashboard, observed/requested model, reported or local token totals, duration and terminal states.
- Explicit linking to local agent transcripts where ID metadata is available; unlinked logs shown separately.
- Stale/unresolved runs marked unknown, recent activity remains explicitly inferred.
- Optional compact W~ and A~ counts in statusline; LazyVim spec updated with ClaudeUsageAgents.
- Fixture tests covering agent lifecycle, privacy and token correlation; expanded headless fixture.

Known limitation: local transcript formats are unofficial; no process heartbeat and no real Neovim/LazyVim runtime verification in the build environment.

## 0.3.0 — Phase 3 (2026-12-16)

- Seven-local-day and today-hourly token analytics; model/project breakdowns.
- Configurable standard API-equivalent pricing with missing-rate and assumed-cache reporting.
- Analytics pages in native dashboard, keyboard navigation and ClaudeUsageAnalytics command.
- Ready-to-copy LazyVim spec, compact Lualine append-only integration and no default global mappings.
- Tests for aggregation, pricing, responsive analytics layout, and LazyVim spec contract.
- History scan widened to nine days, aggregation yields periodically.

Known limitation: Neovim/LazyVim runtime integration has not been executed in the build environment.

## 0.2.0 — Phase 2 (2026-12-16)

- Native floating dashboard and configurable left/right sidebar.
- Usage meters with colorscheme-linked severity, reset countdown and local daily token breakdown.
- Responsive layout, keyboard navigation, ASCII fallback and live redraw.
- Dashboard timer cleanup when closed; existing background engine and bridge remain compatible.
- New dashboard renderer tests and extended headless integration tests.
- The original notification is now available as ClaudeUsageSummary.

Known limitation: Neovim runtime window integration is not verified in the build environment; renderer tests and static checks pass.

## 0.1.0 — Phase 1 (2026-12-16)

- Local transcript scanner and current-day usage aggregation.
- Optional official Claude Code statusline bridge.
- Native and Lualine statusline integrations.
- Summary, refresh, configuration helper, and health commands.
- Unit tests plus a Neovim headless integration test.

Known limitations: no independent quota polling; no released dashboard yet; Neovim runtime integration not verified in the build environment.
