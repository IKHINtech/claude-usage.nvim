local M={}
function M.render(state,opts)
  local w=math.max(1,math.floor(opts.width or 52))
  local out={}
  local function add(s,g)s=tostring(s):gsub("[^ -~]","?");out[#out+1]={text=s:sub(1,w),group=g} end
  local function blank()add("")end
  add("CLAUDE PROFILES / WORKSPACES","ClaudeUsageHeading")
  add("p profile | w workspace | q close","ClaudeUsageMuted")
  blank()
  add("MONITORING PROFILE","ClaudeUsageHeading")
  for _,profile in ipairs(state.profiles or {}) do
    add((profile.active and "> " or "  ")..profile.name..(profile.active and " (selected)" or ""),
      profile.active and "ClaudeUsageNormal" or "ClaudeUsageMuted")
  end
  blank();add("WORKSPACE FILTER","ClaudeUsageHeading")
  add(state.scope and state.scope.label or "all")
  if state.scope and state.scope.root then
    local root=state.scope.root
    if #root>w and w>6 then root="..."..root:sub(-(w-3)) end
    add(root,"ClaudeUsageMuted")
  end
  blank();add("USAGE SCOPE","ClaudeUsageHeading")
  add("5h / 7d: whole selected profile")
  add("Daily tokens / analytics: selected workspace")
  add("Forecast / alerts: whole selected profile")
  if state.running then add("Scanning selected profile...","ClaudeUsageMuted") end
  if state.error then add("Scan error - see Health","ClaudeUsageCritical") end
  blank();add("Profile selection does not log in","ClaudeUsageMuted")
  add("or change Claude credentials.","ClaudeUsageMuted")
  add("1 usage | 8 profiles | r refresh","ClaudeUsageMuted")
  return out
end
return M
