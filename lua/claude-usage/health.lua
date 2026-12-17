-- :checkhealth claude-usage
local M={}
function M.check()
  vim.health.start("Claude Usage")
  if vim.fn.has("nvim-0.10")~=1 then
    vim.health.error("Neovim 0.10+ required")
    return
  end
  vim.health.ok("Neovim version supported")
  local core=package.loaded["claude-usage"]
  if not core or not core.diagnostics then
    vim.health.info("Plugin not initialized; load it or run :ClaudeUsageHealth")
    return
  end
  local d=core.diagnostics()
  if not d.configured then
    vim.health.info("Plugin loaded but setup has not completed")
    return
  end
  vim.health.info("Profile: "..d.profile.." | workspace: "..d.workspace)
  if d.projects then vim.health.ok("Local projects directory found")
  else vim.health.warn("Local projects directory missing; usage unavailable",{"Run Claude Code locally and verify config_dir"}) end
  if d.python then vim.health.ok("Optional Python statusline bridge executable found")
  else vim.health.warn("Python not found; transcript monitoring still works") end
  if d.snapshots then vim.health.ok("Rate/context snapshots available")
  else vim.health.info("No rate/context snapshots; run :ClaudeUsageSetup to configure the optional bridge") end
  if d.running then vim.health.info("Transcript scan running") end
  if d.partial or d.error then vim.health.warn(("Partial or failed scan: %d I/O, %d malformed, %d oversized rows"):format(d.errors,d.invalid,d.oversized))
  elseif d.updated_at then vim.health.ok("Last scan completed") end
  if d.progress_error then vim.health.warn("Room progress not saved; verify cache permissions and lock") end
  if d.history_error then vim.health.warn("Forecast history not saved; verify cache permissions") end
end
return M
