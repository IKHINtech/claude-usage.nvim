-- GitHub installation. Copy this file to ~/.config/nvim/lua/plugins/claude-usage.lua.
-- Requires the repository to have been published. Merge any existing custom opts.
local repository="IKHINtech/claude-usage.nvim"
return {
  {
    repository,
    branch = "main",
    -- After a release exists, replace branch with tag = "v1.0.0-rc.1" or "v1.1.0" when published.
    name = "claude-usage.nvim",
    main = "claude-usage",
    event = "VeryLazy",
    cmd = {
      "ClaudeUsage","ClaudeUsageAnalytics","ClaudeUsageAgents","ClaudeUsageForecast","ClaudeUsageAccounts","ClaudeUsageRoom","ClaudeUsageAccount","ClaudeUsageWorkspace","ClaudeUsageFloat","ClaudeUsageSidebar",
      "ClaudeUsageToggle","ClaudeUsageClose","ClaudeUsageSummary","ClaudeUsageRefresh","ClaudeUsageReindex",
      "ClaudeUsageSetup","ClaudeUsageHealth","ClaudeUsageIntegrated","ClaudeUsageMenu",
    },
    -- No default global shortcuts: previous <leader>cs is used by LazyVim.
    -- Uncomment/add your own after checking :map.
    -- keys = { { "<leader>uC", "<cmd>ClaudeUsageToggle<cr>", desc = "Claude Usage" } },
    opts = {
      refresh_interval = 30,
      scanner = { max_line_bytes = 8 * 1024 * 1024 },
      persist_forecast = true,
      room = { enabled = true, persist = true, animate = true, theme = "orbit" },
      -- Optional multiple isolated Claude Code directories:
      -- profiles = {
      --   personal = { config_dir = "~/.claude" },
      --   work = { config_dir = "~/.claude-work", workspaces = { api = "~/Projects/api" } },
      -- },
      -- active_profile = "personal",
      workspace = "all",
      dashboard = { style = "float", width = 52, height = 29, sidebar_width = 40,
        integrated_height = 16, compact = "auto", auto_open = false, remember_layout = false },
      pricing = { enabled = true, rates = {} },
      monitoring = { enabled = true, daily_target_tokens = 0, notifications = { enabled = true, thresholds = {50,80,95} } },
      agents = { enabled = true, history_hours = 24, stale_after = 600, show_statusline = true },
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    optional = true,
    dependencies = { {repository,name="claude-usage.nvim"} },
    opts = function(_, opts)
      opts.sections = opts.sections or {}
      opts.sections.lualine_x = opts.sections.lualine_x or {}
      -- Preserve every existing section/component. Avoid insertion twice on reload.
      for _, item in ipairs(opts.sections.lualine_x) do
        if type(item)=="table" and item[1]==require("claude-usage.statusline").compact_text then return end
      end
      table.insert(opts.sections.lualine_x,1,require("claude-usage.statusline").compact_component())
    end,
  },
}
