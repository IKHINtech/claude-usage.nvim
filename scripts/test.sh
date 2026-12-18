#!/usr/bin/env sh
set -eu
cd "$(dirname "$0")/.."
python3 -m unittest discover -s tests -v
if command -v nvim >/dev/null 2>&1; then
  for test in tests/test_*.lua; do nvim --headless -u NONE -l tests/standalone.lua "$test"; done
  nvim --headless -u NONE -l tests/headless.lua
  nvim --headless -u NONE -l tests/sidebar_headless.lua
  if [ -n "${CLAUDE_USAGE_TEST_LAZY:-}" ] && [ -n "${CLAUDE_USAGE_TEST_LUALINE:-}" ]; then
    nvim --headless -u NONE -l tests/lazy_headless.lua
  else
    echo "SKIP real lazy.nvim/Lualine smoke test (set dependency paths)"
  fi
else
  if command -v lua >/dev/null 2>&1; then runner=lua
  elif command -v texlua >/dev/null 2>&1; then runner=texlua
  else echo "No Lua or Neovim runtime found" >&2; exit 1; fi
  for test in tests/test_*.lua; do "$runner" "$test"; done
  echo "SKIP actual Neovim and lazy.nvim/Lualine runtime (Neovim not installed)"
fi
