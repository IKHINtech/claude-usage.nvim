# Contributing

Issues and pull requests are welcome. Please keep changes native Lua, dependency-light, and compatible with Neovim 0.10 unless a new minimum is discussed. Avoid adding global keymaps or overriding LazyVim's existing UI configuration.

## Workflow

1. Fork the repository and create a branch.
2. Make a focused change and add a regression fixture for behavior changes.
3. Run `./scripts/test.sh` and complete the relevant native Neovim/LazyVim smoke test.
4. Describe the change, environment and results in your pull request. Never mark a test as passed if not executed.

Keep fixtures synthetic. Do not include real transcript files, API credentials, personal workspace paths, account settings or proprietary assets. The project intentionally does not call undocumented Claude quota endpoints.

For a bug report, include the Neovim version, OS, plugin version/commit, short reproduction and sanitized error output. For security issues, see [SECURITY.md](SECURITY.md).
