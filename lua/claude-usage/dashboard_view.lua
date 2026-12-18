-- Pure dashboard renderer, independent of Neovim APIs.
local M={}
local function sane(n) return type(n)=="number" and n>=0 and n<math.huge end
local function fmt(n)
  if not sane(n) then return "--" end
  local s=tostring(math.floor(n))
  return (s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
local function duration(n)
  n=math.max(0,math.floor(n))
  local d=math.floor(n/86400)
  local h=math.floor(n%86400/3600)
  local m=math.floor(n%3600/60)
  if d>0 then return ("%dd %02dh %02dm"):format(d,h,m) end
  return ("%02dh %02dm %02ds"):format(h,m,n%60)
end
function M.metric(m,now,stale_after)
  if type(m)~="table" or not sane(m.used_percentage) or m.used_percentage>100 or not sane(m.updated_at) then
    return {label="Unavailable", group="ClaudeUsageMuted"}
  end
  if sane(m.resets_at) and m.resets_at<=now then
    return {label="Awaiting new window",group="ClaudeUsageMuted"}
  end
  local pct=m.used_percentage
  local stale=now-m.updated_at>stale_after
  return {pct=pct, label=(stale and "~" or "")..math.floor(pct+0.5).."%",
    group=stale and "ClaudeUsageMuted" or pct>=80 and "ClaudeUsageCritical"
      or pct>=50 and "ClaudeUsageWarning" or "ClaudeUsageNormal",
    remaining=sane(m.resets_at) and m.resets_at-now or nil,
    size=sane(m.size) and m.size or nil,
    stale=stale, age=math.max(0,now-m.updated_at)}
end
-- All output is ASCII except optional one-cell progress glyphs verified by the caller.
function M.render(state,opts)
  opts=opts or {}
  local width=math.max(1,math.floor(opts.width or 48))
  local now=opts.now or os.time()
  local stale_after=opts.stale_after or 900
  local filled,empty=opts.unicode and "━" or "=",opts.unicode and "─" or "-"
  local out={}
  local function add(text,group)
    -- Labels are ASCII; Unicode appears only in progress lines constructed below.
    text=text:gsub("[^ -~]","?")
    if #text>width then text=text:sub(1,width) end
    out[#out+1]={text=text,group=group}
  end
  local function blank() add("") end
  local function section(label,raw)
    local m=M.metric(raw,now,stale_after)
    local info=label.."  "..m.label
    if #info<=width then add(info,m.group)
    else add(label,"ClaudeUsageHeading");add(m.label,m.group) end
    local cells=math.max(1, math.min(width-2,36))
    if width>=3 then
      local count=m.pct and math.floor(m.pct*cells/100+0.5) or 0
      local bar="["..filled:rep(count)..empty:rep(cells-count).."]"
      out[#out+1]={text=bar,group=m.pct and m.group or "ClaudeUsageMuted",
        segments={{start=1+count*#filled,finish=#bar-1,group="ClaudeUsageMuted"}}}
    end
    if m.remaining then add("Resets in "..duration(m.remaining),"ClaudeUsageMuted")
    elseif m.size then add("Window: "..fmt(m.size).." tokens","ClaudeUsageMuted")
    elseif m.pct and label~="Context window" then add("Reset time unavailable","ClaudeUsageMuted") end
    blank()
  end
  local l=state.limits or {}
  add("CLAUDE USAGE","ClaudeUsageHeading")
  if state.profile then add("Profile: "..state.profile.." | "..(state.workspace or "all"),"ClaudeUsageMuted") end
  if state.error then add("Scan error - see Health","ClaudeUsageCritical")
  elseif state.partial then add("Partial/unavailable logs - see Health","ClaudeUsageWarning")
  elseif state.running then add("Scanning local transcripts...","ClaudeUsageWarning")
  elseif state.updated_at then add("Local scan: "..os.date("%H:%M:%S",state.updated_at),"ClaudeUsageMuted")
  else add("Waiting for local scan","ClaudeUsageMuted") end
  if opts.compact then
    for _,item in ipairs({{"5h",l.five_hour},{"7d",l.seven_day},{"CTX",l.context}}) do
      local m=M.metric(item[2],now,stale_after)
      local label=item[1].." "..m.label
      if m.remaining then
        local d=math.floor(m.remaining/86400)
        local h=math.floor(m.remaining%86400/3600)
        local min=math.floor(m.remaining%3600/60)
        label=label.."  "..(d>0 and ("%dd %dh"):format(d,h) or ("%dh %02dm"):format(h,min))
      elseif m.size then label=label.." / "..fmt(m.size) end
      add(label,m.group)
      if width>=6 then
        local cells=math.min(width-2,28)
        local count=m.pct and math.floor(m.pct*cells/100+0.5) or 0
        local bar="["..filled:rep(count)..empty:rep(cells-count).."]"
        out[#out+1]={text=bar,group=m.group,segments={{start=1+count*#filled,finish=#bar-1,group="ClaudeUsageMuted"}}}
      end
    end
  else
  blank()
  section("Session / 5h",l.five_hour)
  section("Weekly / 7d",l.seven_day)
  section("Context window",l.context)
  end
  add("TODAY / LOCAL TOKENS","ClaudeUsageHeading")
  local t=state.totals or {}
  local current=state.updated_at and (not state.diagnostics or state.diagnostics.root_available) and (state.analytics and state.analytics.day or os.date("%Y-%m-%d",state.updated_at))==os.date("%Y-%m-%d",now)
  local function stat(label,k)
    local v=current and ((state.partial and "~" or "")..fmt(t[k])) or "--"
    if #label+#v+2<=width then
      add(label..string.rep(" ",width-#label-#v)..v,k=="total" and "ClaudeUsageHeading" or nil)
    else add(label);add(v) end
  end
  stat("Total","total");stat("Requests","requests")
  if opts.compact then
    add("~ stale/estimate | -- unknown","ClaudeUsageMuted")
    add("r refresh | c expand | q close","ClaudeUsageMuted")
    return out
  end
  stat("Input","input");stat("Output","output")
  stat("Cache creation","cache_creation");stat("Cache read","cache_read")
  blank()
  add("~ stale | -- unavailable","ClaudeUsageMuted")
  add("r refresh | s switch | q close","ClaudeUsageMuted")
  add("a analytics | 6 agents | 7 forecast","ClaudeUsageMuted")
  add("8 profiles | 9 room | p/w scope","ClaudeUsageMuted")
  return out
end
return M
