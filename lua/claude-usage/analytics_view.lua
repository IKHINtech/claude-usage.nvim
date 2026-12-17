local M={}
local function num(n)
  if n>=1e9 then return ("%.2fB"):format(n/1e9) end
  if n>=1e6 then return ("%.2fM"):format(n/1e6) end
  if n>=1e3 then return ("%.1fk"):format(n/1e3) end
  return tostring(math.floor(n))
end
local function money(b)
  if not b or b.priced_requests==0 then return "--" end
  return (b.unpriced_requests>0 and "~$%.4f partial" or "~$%.4f"):format(b.cost_usd)
end
function M.render(state,opts,page)
  local out={}
  local width=math.max(1,math.floor(opts.width or 48))
  local function add(s,g)
    s=tostring(s):gsub("[^ -~]","?")
    if #s>width then s=s:sub(1,width) end
    out[#out+1]={text=s,group=g}
  end
  local function blank()add("")end
  local a=state.analytics
  add("CLAUDE ANALYTICS / "..page:upper(),"ClaudeUsageHeading")
  if state.profile then add(state.profile.." / "..(state.workspace or "all"),"ClaudeUsageMuted") end
  add("1 usage  2 hours  3 days","ClaudeUsageMuted")
  add("4 models 5 projects 6 agents","ClaudeUsageMuted")
  if not a then blank();add("Waiting for transcript scan...","ClaudeUsageMuted");return out end
  if a.day~=os.date("%Y-%m-%d",opts.now or os.time()) then
    blank();add("Previous date - press r to refresh","ClaudeUsageWarning")
  end
  if state.error then add("Scan error - see Health","ClaudeUsageCritical")
  elseif state.running then add("Refreshing...","ClaudeUsageWarning") end
  local heading=page=="hourly" and "TODAY / "..a.day or "7 LOCAL CALENDAR DAYS"
  local summary=page=="hourly" and a.today or a.week
  blank();add(heading,"ClaudeUsageHeading")
  add("Tokens: "..num(summary.total))
  add("Requests: "..summary.requests)
  add("API equivalent: "..money(summary))
  if a.pricing_enabled then
    add("Priced: "..summary.priced_requests.." / "..summary.requests,"ClaudeUsageMuted")
    if summary.unpriced_requests>0 then add("Missing rates: "..summary.unpriced_requests.." requests","ClaudeUsageWarning") end
    if summary.assumed_cache_requests>0 then add("Assumed 5m cache rate for "..summary.assumed_cache_requests,"ClaudeUsageMuted") end
  else add("Pricing disabled","ClaudeUsageMuted") end
  blank()
  if page=="hourly" or page=="weekly" then
    local list=page=="hourly" and a.hours or a.days
    local max=0
    for _,b in ipairs(list) do max=math.max(max,b.total) end
    add("TOKEN USAGE / relative to peak","ClaudeUsageHeading")
    for _,b in ipairs(list) do
      local label=page=="hourly" and b.name or b.name:sub(6)
      local value=num(b.total)
      local cells=width-#label-#value-4
      if cells>=4 then
        local filled=max>0 and math.floor(b.total/max*cells+0.5) or 0
        add(label.." ["..("="):rep(filled)..("-"):rep(cells-filled).."] "..value,
            b.total>0 and "ClaudeUsageNormal" or "ClaudeUsageMuted")
      else add(label.." "..value) end
    end
  elseif page=="models" or page=="projects" then
    local list=a[page] or {}
    add(page=="models" and "BY MODEL / tokens" or "BY PROJECT / tokens","ClaudeUsageHeading")
    if #list==0 then add("No usage in this period","ClaudeUsageMuted") end
    for i,b in ipairs(list) do
      local name=b.name:gsub("[^ -~]","?")
      if #name>width-4 and width>7 then name="..."..name:sub(-math.max(1,width-6)) end
      add(i..". "..name,"ClaudeUsageHeading")
      add("   "..num(b.total).." tokens / "..b.requests.." req")
      add("   API: "..money(b),"ClaudeUsageMuted")
    end
  end
  blank();add("Estimate only, not your bill.","ClaudeUsageMuted")
  add("r refresh | s switch | q close","ClaudeUsageMuted")
  return out
end
return M
