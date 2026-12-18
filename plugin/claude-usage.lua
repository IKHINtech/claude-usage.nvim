if vim.g.loaded_claude_usage then return end
vim.g.loaded_claude_usage = true
if vim.fn.has("nvim-0.10") ~= 1 then
  vim.notify("claude-usage.nvim requires Neovim 0.10+",vim.log.levels.WARN)
  return
end
local function command(name,method)
  vim.api.nvim_create_user_command(name,function() require("claude-usage")[method]() end,{})
end
command("ClaudeUsage","show")
command("ClaudeUsageFloat","float")
command("ClaudeUsageAnalytics","analytics")
command("ClaudeUsageAgents","agents")
command("ClaudeUsageForecast","forecast")
command("ClaudeUsageAccounts","accounts")
command("ClaudeUsageRoom","room")
vim.api.nvim_create_user_command("ClaudeUsageAccount",function(args)
  require("claude-usage").account(args.args)
end,{nargs="?"})
vim.api.nvim_create_user_command("ClaudeUsageWorkspace",function(args)
  require("claude-usage").workspace(args.args)
end,{nargs="?"})
command("ClaudeUsageSidebar","sidebar")
command("ClaudeUsageIntegrated","integrated")
command("ClaudeUsageMenu","menu")
command("ClaudeUsageToggle","toggle")
command("ClaudeUsageClose","close")
command("ClaudeUsageSummary","summary")
command("ClaudeUsageRefresh","refresh")
command("ClaudeUsageReindex","reindex")
command("ClaudeUsageSetup","setup_info")
command("ClaudeUsageHealth","health")
local group=vim.api.nvim_create_augroup("ClaudeUsageLifecycle",{clear=true})
vim.api.nvim_create_autocmd("VimLeavePre",{group=group,callback=function()
  local mod=package.loaded["claude-usage"]; if mod then mod.stop() end
end})
vim.api.nvim_create_autocmd({"DirChanged","TabEnter"},{group=group,callback=function()
  local mod=package.loaded["claude-usage"]; if mod then mod.refresh() end
end})
