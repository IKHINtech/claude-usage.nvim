-- Optional add-on for an existing Claude Usage LazyVim spec (v1.1.0+).
-- Copy to ~/.config/nvim/lua/plugins/claude-usage-keymaps.lua.
-- Keeps the existing version pin, options and plugin loading settings.
-- Check <leader>au for conflicts first, and remove any older shortcut you no longer want.
return {
  {
    "IKHINtech/claude-usage.nvim",
    name = "claude-usage.nvim",
    optional = true,
    keys = {
      { "<leader>aut", "<cmd>ClaudeUsageToggle<cr>", desc = "Toggle" },
      { "<leader>aui", "<cmd>ClaudeUsageIntegrated<cr>", desc = "Integrated Sidebar" },
      { "<leader>aus", "<cmd>ClaudeUsageSidebar<cr>", desc = "Sidebar" },
      { "<leader>auf", "<cmd>ClaudeUsageFloat<cr>", desc = "Float" },
      { "<leader>aum", "<cmd>ClaudeUsageMenu<cr>", desc = "Menu" },
      { "<leader>aua", "<cmd>ClaudeUsageAnalytics<cr>", desc = "Analytics" },
      { "<leader>aug", "<cmd>ClaudeUsageAgents<cr>", desc = "Agents" },
      { "<leader>aue", "<cmd>ClaudeUsageForecast<cr>", desc = "Forecast" },
      { "<leader>aup", "<cmd>ClaudeUsageAccounts<cr>", desc = "Profiles" },
      { "<leader>auo", "<cmd>ClaudeUsageRoom<cr>", desc = "Orbit Room" },
      { "<leader>aur", "<cmd>ClaudeUsageRefresh<cr>", desc = "Refresh" },
      { "<leader>auh", "<cmd>ClaudeUsageHealth<cr>", desc = "Health" },
    },
  },
  {
    "folke/which-key.nvim",
    optional = true,
    opts = function(_, opts)
      opts.spec = opts.spec or {}
      -- Preserve existing Which-key groups.
      for _, entry in ipairs(opts.spec) do
        if type(entry) == "table" and entry[1] == "<leader>au" and entry.group == "Claude Usage" then
          return
        end
      end
      table.insert(opts.spec, { "<leader>au", group = "Claude Usage" })
    end,
  },
}
