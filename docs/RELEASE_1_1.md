# v1.1.0 acceptance

Before creating a release tag:

- Apply the source patch on a clean branch and run `./scripts/test.sh`.
- Verify all four GitHub Actions jobs (Ubuntu/macOS and Neovim 0.10.4/stable).
- On LazyVim with Snacks Explorer open, run `:ClaudeUsageIntegrated` and confirm the panel occupies the bottom of the Explorer column, not the editor column.
- Resize the Explorer and dashboard; close the Explorer; reopen, switch float/sidebar/integrated, use the keyboard menu and (if enabled) mouse menu.
- Repeat without Explorer and with a short/floating Explorer to confirm native sidebar fallback.
- With auto_open enabled, start a direct Claude terminal; confirm focus remains in the terminal, close dashboard, re-enter terminal and ensure dashboard stays closed.
- With remember_layout enabled, resize the panel, close and restart Neovim; verify mode and sizes restore, configuration still determines standalone side.
- Confirm existing bridge reports quota/context, Lualine, local tokens, profiles, and Orbit Room. No bridge change required if installed path is unchanged.

If all pass, merge the branch into main, pull main, then:

```sh
git tag -a v1.1.0 -m "claude-usage.nvim v1.1.0"
git push origin v1.1.0
gh release create v1.1.0 --verify-tag --title "v1.1.0 — Integrated Sidebar & UX Improvements" --notes-file RELEASE_NOTES.md
```

Never move a previously published tag.
