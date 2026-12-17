local M={}
function M.compact_text()
  local text=require("claude-usage").statusline()
  local short=text:match("^(Claude.- 5h .- | 7d .-) | CTX") or text
  local core=require("claude-usage")
  local agent=core.agent_statusline and core.agent_statusline() or ""
  return ((short..agent):gsub("%%","%%%%"))
end
function M.component()
  return {function() return require("claude-usage").native_statusline() end,
    color=function() return require("claude-usage").color() end}
end
function M.compact_component()
  return {M.compact_text,color=function() return require("claude-usage").color() end,
    cond=function() return vim.o.columns>=100 and vim.bo.filetype~="claude-usage" end,
    on_click=function() vim.schedule(function() require("claude-usage").toggle() end) end}
end
return M
