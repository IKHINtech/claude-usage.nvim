-- Explorer detection never loads or configures a third-party plugin.
local M={}
local modes={float=true,sidebar=true,integrated=true}
function M.valid_mode(mode) return modes[mode]==true end
function M.is_claude_terminal(name)
  if type(name)~="string" then return false end
  local cmd=name:match("^term://.-//%d+:(.+)$")
  if not cmd then return false end
  local executable=cmd:match("^%s*'([^']+)'") or cmd:match('^%s*"([^"]+)"') or cmd:match("^%s*(%S+)")
  return executable and executable:match("[^/\\]+$")=="claude" or false
end
function M.split_height(height,requested)
  -- Leave at least five text rows and a separator for the explorer.
  if height<12 then return nil end
  return math.min(math.max(6,requested),height-6)
end
function M.anchor()
  local api=vim.api
  local tab=api.nvim_get_current_tabpage()
  local function eligible(win)
    return type(win)=="number" and api.nvim_win_is_valid(win)
      and api.nvim_win_get_tabpage(win)==tab
      and api.nvim_win_get_config(win).relative==""
      and api.nvim_win_get_height(win)>=12
  end
  -- Snacks wraps its floating picker children in a real split root.
  -- Only the explorer source is eligible; ordinary pickers must be ignored.
  local snacks=rawget(_G,"Snacks")
  if snacks then
    local ok,win=pcall(function()
      for _,picker in ipairs(snacks.picker.get({source="explorer",tab=true})) do
        local root=picker.layout and picker.layout.root
        local pos=root and root.opts and root.opts.position
        if root and (pos=="left" or pos=="right") and eligible(root.win) then return root.win end
      end
    end)
    if ok and win then return win end
  end
  for _,win in ipairs(api.nvim_tabpage_list_wins(tab)) do
    if eligible(win) then
      local ft=vim.bo[api.nvim_win_get_buf(win)].filetype
      if ft=="neo-tree" or ft=="NvimTree" then return win end
    end
  end
end
function M.auto_mode(style) return style=="float" and "sidebar" or style end
return M
