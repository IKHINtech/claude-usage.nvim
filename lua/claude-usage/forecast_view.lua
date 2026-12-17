local M={}
local function fmt(n)
  if n==nil then return "--" end
  local s=string.format("%.0f",n)
  return (s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
local function duration(n)
  if n<0 then return "elapsed" end
  local d=math.floor(n/86400);local h=math.floor(n%86400/3600);local m=math.floor(n%3600/60)
  return d>0 and ("%dd %02dh %02dm"):format(d,h,m) or ("%02dh %02dm"):format(h,m)
end
function M.render(state,opts)
  opts=opts or {}
  local w=math.max(1,math.floor(opts.width or 52))
  local now=opts.now or os.time()
  local out={}
  local function add(s,g)out[#out+1]={text=s:sub(1,w),group=g} end
  local function blank()add("") end
  add("CLAUDE FORECAST / OBSERVED PACE","ClaudeUsageHeading")
  if state.profile then add(state.profile.." / whole profile","ClaudeUsageMuted") end
  add("1 usage | 7 forecast | q close","ClaudeUsageMuted")
  local m=state.monitoring
  if not m then blank();add("Waiting for observations","ClaudeUsageMuted");return out end
  if not m.enabled then blank();add("Monitoring disabled","ClaudeUsageMuted");return out end
  local function section(key,label)
    local f=(m.quotas or {})[key] or {status="unavailable"}
    blank();add(label,"ClaudeUsageHeading")
    if f.pct then add(("Used: %.1f%%"):format(f.pct)) end
    if f.samples then add("Samples: "..f.samples.." / "..duration(f.span or 0),"ClaudeUsageMuted") end
    if f.rate_per_hour then add(("Pace: %.2f pp/hour"):format(f.rate_per_hour)) end
    if f.status=="before_reset" then
      add("May hit limit before reset","ClaudeUsageWarning")
      add("Projected wall: "..duration(f.eta-now),"ClaudeUsageWarning")
    elseif f.status=="after_reset" then
      add("Projected wall after reset","ClaudeUsageNormal")
      add("No guarantee of remaining capacity","ClaudeUsageMuted")
    elseif f.status=="projection_elapsed" then add("Projection elapsed; need new data","ClaudeUsageWarning")
    elseif f.status=="at_limit" then add("At reported limit","ClaudeUsageCritical")
    elseif f.status=="steady" then add("No reliable positive trend","ClaudeUsageMuted")
    elseif f.status=="insufficient" then add("Collecting more samples...","ClaudeUsageMuted")
    elseif f.status=="disabled" then add("Forecast disabled","ClaudeUsageMuted")
    else add("Unavailable / stale / expired","ClaudeUsageMuted") end
    if f.reset then add("Reset in "..duration(f.reset-now),"ClaudeUsageMuted") end
  end
  section("five_hour","SESSION / 5H")
  section("seven_day","WEEKLY / 7D")
  blank();add("DAILY TOKEN TARGET","ClaudeUsageHeading")
  if m.daily_target==0 then add("Disabled (configure target)","ClaudeUsageMuted")
  elseif m.daily_tokens==nil then add("Awaiting today's usage","ClaudeUsageMuted")
  else
    add(fmt(m.daily_tokens).." / "..fmt(m.daily_target))
    add(("%.1f%% of target"):format(m.daily_percent),m.daily_percent>=100 and "ClaudeUsageWarning" or "ClaudeUsageNormal")
    if w>=3 then
      local n=math.min(36,w-2)
      local filled=math.min(n,math.floor(m.daily_percent*n/100+0.5))
      add("["..("="):rep(filled)..("-"):rep(n-filled).."]",m.daily_percent>=100 and "ClaudeUsageWarning" or "ClaudeUsageNormal")
    end
  end
  blank();add("RECENT TOKEN SPIKE","ClaudeUsageHeading")
  if m.burn then
    add(("%.1fx earlier daily average"):format(m.burn.ratio),"ClaudeUsageWarning")
    add("Request: "..fmt(m.burn.tokens).." tokens")
    add("Baseline: "..fmt(m.burn.average).." tokens")
  else add("No recent spike detected","ClaudeUsageMuted") end
  blank();add("Trend estimate, not a quota guarantee.","ClaudeUsageMuted")
  add("r refresh | s switch | q close","ClaudeUsageMuted")
  return out
end
return M
