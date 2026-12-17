# v1.0.0 — Release & acceptance

This archive is the GitHub-ready Phase 8 source candidate, prepared for IKHINtech/claude-usage.nvim on 2026-12-17. It has not been published to a GitHub repository. Do not mark a public release stable until the runtime checks below pass.

## Local upgrade (Linux/macOS, LazyVim)

1. Close all Neovim instances.
2. Back up your installed plugin folder and ~/.config/nvim/lua/plugins/claude-usage.lua.
3. Extract the archive and copy the claude-usage.nvim folder into ~/.local/share/nvim/local-plugins/.
4. Keep existing Claude profile paths, cache paths and statusLine settings. Merge new commands/options from examples/lazyvim.lua instead of overwriting custom settings.
5. Start Neovim, run :Lazy sync, restart, then :checkhealth claude-usage and :ClaudeUsageHealth.
6. Run :ClaudeUsage, :ClaudeUsageAnalytics, :ClaudeUsageRoom and :ClaudeUsageReindex.

## Local release gate

From the extracted source directory:

```sh
nvim --version
python3 --version
./scripts/test.sh
```

The minimum editor version is Neovim 0.10. Python 3.8+ is optional at runtime for the Claude Code bridge; tests need Python. Most recent LazyVim versions may require a newer Neovim than this plugin itself.

For real lazy.nvim and Lualine integration (requires internet to fetch the test dependencies):

```sh
tmp="$(mktemp -d)"
git clone --depth 1 --branch stable https://github.com/folke/lazy.nvim.git "$tmp/lazy.nvim"
git clone --depth 1 https://github.com/nvim-lualine/lualine.nvim.git "$tmp/lualine.nvim"
CLAUDE_USAGE_TEST_LAZY="$tmp/lazy.nvim" CLAUDE_USAGE_TEST_LUALINE="$tmp/lualine.nvim" \
  nvim --headless -u NONE -l tests/lazy_headless.lua
```

The smoke test uses isolated temporary data and does not change your installed LazyVim config.

## Manual acceptance in your own LazyVim

Repeat on Linux and macOS if available:

- Verify startup has no errors, and existing Lualine components remain present. On a terminal under 100 columns the compact component intentionally hides.
- Open all nine dashboard pages and verify keyboard controls, float/sidebar resize, colorscheme change, closing and reopening.
- Run a real Claude Code turn, then :ClaudeUsageRefresh. Confirm local usage increases and 5h/7d metrics appear if exposed by the configured statusline bridge.
- Switch configured monitoring profiles and workspace; verify local analytics filter while quota/XP are profile-wide.
- Run :ClaudeUsageReindex; ensure results recover without duplicate tokens or XP.
- Close and reopen Neovim; verify progress and forecast history restore.
- Verify :checkhealth claude-usage and :ClaudeUsageHealth report partial/missing data honestly.
- Compare against Claude Code's actual usage display; local token sums and quota windows are different measures.

## Publish on GitHub (manual)

Repository name: `IKHINtech/claude-usage.nvim`

Description: Native Claude Code usage monitor, analytics and agent room for Neovim / LazyVim.

Suggested topics: `neovim`, `neovim-plugin`, `lazyvim`, `lua`, `claude-code`, `lualine`.

### 1. Prepare the local Git repository

Extract the GitHub-ready ZIP into a new folder (do not merge over unrelated repositories). From the extracted claude-usage.nvim source directory:

```sh
git init -b main
git status --short
git add .
python3 scripts/preflight.py
git diff --cached --stat
git diff --cached
git commit -m "Initial public release candidate"
```

The preflight examines the Git index, not untracked files. It checks expected files, allowed paths, regular file entries, size and a few high-confidence credential patterns. It does not guarantee absence of secrets; inspect the staged diff manually. Set your own Git author name and email if Git requests them; GitHub's noreply email is fine.

### 2. Create and push a repository

If using GitHub CLI (installed and authenticated on your own machine):

```sh
gh auth login
gh auth status
gh api user --jq .login
# Confirm the output is IKHINtech before proceeding.
gh repo create IKHINtech/claude-usage.nvim --public --source=. --remote=origin --push \
  --description "Native Claude Code usage monitor, analytics and agent room for Neovim / LazyVim"
```

This intentionally makes the source public. If you want a private testing period, use --private instead, and change visibility manually after the release gate. If a repository already exists, do not run create or overwrite it; inspect its history first.

Alternatively, create an empty repository at https://github.com/new. Do not initialize it with a README, license or gitignore because they are already supplied. Then run:

```sh
git remote add origin https://github.com/IKHINtech/claude-usage.nvim.git
git push -u origin main
```

Use one method only. The first push triggers the configured CI matrix. Check the Actions tab or run `gh run list --workflow ci.yml`. Resolve failures before creating the release candidate. Enable private vulnerability reporting in the repository settings if available.

### 3. Create a prerelease once the CI matrix succeeds

```sh
git tag -a v1.0.0-rc.1 -m "claude-usage.nvim v1.0.0-rc.1"
git push origin v1.0.0-rc.1
gh release create v1.0.0-rc.1 --verify-tag --prerelease \
  --title "claude-usage.nvim v1.0.0-rc.1" --notes-file RELEASE_NOTES.md
```

Install and test the candidate from the remote repository on real LazyVim. Use examples/lazyvim-github.lua, replace `branch = "main"` with `tag = "v1.0.0-rc.1"`, and preserve your custom options. Since lazy.nvim installs to a different path from the old manual ZIP, rerun :ClaudeUsageSetup for every profile and merge its new bridge command into settings.json.

### 4. Promote to stable after acceptance

Update changelog, README and release notes to reflect the actual test results. Commit and push any needed fixes, then wait for CI again. Only after completing the manual acceptance checklist:

```sh
git tag -a v1.0.0 -m "claude-usage.nvim v1.0.0"
git push origin v1.0.0
gh release create v1.0.0 --verify-tag --title "claude-usage.nvim v1.0.0" --notes-file RELEASE_NOTES.md
```

Update the installation example to pin `tag = "v1.0.0"`. Do not move an already published tag; if a release needs fixes after publication, use a new version.

## Recovery

- Missing rate percentage: run :ClaudeUsageSetup and merge the generated JSON property into Claude Code settings, preserving others. Check that the correct CLAUDE_CONFIG_DIR is active. Rate limits may not be exposed by all accounts.
- Incomplete logs: check diagnostics, then use :ClaudeUsageReindex. Raise scanner.max_line_bytes only when necessary (32 MiB maximum). Large valid transcript rows can be skipped by design.
- Room progress lock busy: subsequent scans retry. If a crash left an empty .room-progress.lock under the profile cache, close every Neovim instance using that cache before removing that empty directory. Never remove a live lock.
- Cache history is best effort. Room updates use a lock on filesystems with atomic directory creation. Forecast history remains last-writer-wins between instances. No cloud synchronization or actual authentication switching is implemented.
- No automatic cleanup of old bridge snapshots is performed. When clearing plugin data, close Neovim and Claude Code and remove only the dedicated profile cache, not the Claude config directory.

## Validation record

The build environment executed 16 standalone Lua test files via texlua, 6 Python tests, syntax validation via texluac, and ZIP integrity verification. Neovim was not installed, so the native and lazy.nvim/Lualine smoke tests were not executed locally. GitHub Actions is configured, not executed. Full LazyVim integration is a manual acceptance step.
