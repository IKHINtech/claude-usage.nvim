local M={}
local agents=require("claude-usage.agents")
local function duration(n)
  n=math.max(0,math.floor(n))
  return n>=3600 and ("%dh %02dm"):format(math.floor(n/3600),math.floor(n%3600/60))
    or ("%dm %02ds"):format(math.floor(n/60),n%60)
end
local function count(n)
  if n==nil then return "--" end
  if n>=1e6 then return ("%.2fM"):format(n/1e6) end
  if n>=1e3 then return ("%.1fk"):format(n/1e3) end
  return tostring(n)
end
function M.render(state,opts)
  opts=opts or {}
  local acfg=opts.agents or {}
  local now=opts.now or os.time()
  local width=math.max(1,opts.width or 48)
  local out={}
  local function add(text,group)
    text=tostring(text):gsub("[^ -~]","?")
    if #text>width then text=text:sub(1,width) end
    out[#out+1]={text=text,group=group}
  end
  local function blank()add("")end
  add("CLAUDE CREW / LOCAL","ClaudeUsageHeading")
  if state.profile then add(state.profile.." / "..(state.workspace or "all"),"ClaudeUsageMuted") end
  add("1 usage | 6 agents | q close","ClaudeUsageMuted")
  local a=state.agents
  if not a then blank();add("Waiting for transcript scan","ClaudeUsageMuted");return out end
  if a.disabled then blank();add("Agent monitoring disabled","ClaudeUsageMuted");return out end
  if state.running then add("Scanning...","ClaudeUsageMuted") end
  if state.error then add("Scan error - see Health","ClaudeUsageCritical") end
  local active,recent,unknown,done,unfinished=0,0,0,0,0
  local statuses={}
  for _,r in ipairs(a.runs) do
    local s=agents.status(r,now,acfg.stale_after or 600)
    statuses[r]=s
    if s=="active" then active=active+1
    elseif s=="recent" then recent=recent+1
    elseif s=="unknown" then unknown=unknown+1
    elseif s=="completed" then done=done+1
    else unfinished=unfinished+1 end
  end
  local working,idle,uncertain=0,0,0
  for _,s in ipairs(a.sessions) do
    local st=agents.session_status(s,now,acfg.session_stale_after or 150,acfg.session_tool_stale_after or 600)
    if st=="working" then working=working+1 elseif st=="idle" then idle=idle+1 else uncertain=uncertain+1 end
  end
  blank();add("SESSION ACTIVITY (inferred)","ClaudeUsageHeading")
  add(("Working? %d | Idle %d | ? %d"):format(working,idle,uncertain))
  blank();add("AGENTS / "..(acfg.history_hours or 24).."h history","ClaudeUsageHeading")
  add(("Active? %d | Completed %d"):format(active,done))
  add(("Recent log %d | Unknown %d"):format(recent,unknown))
  add(("Failed/stopped %d"):format(unfinished))
  add("Scan: "..os.date("%H:%M:%S",a.updated_at),"ClaudeUsageMuted")
  blank()
  local rank={active=1,recent=2,unknown=3,failed=4,stopped=5,completed=6}
  local runs={}
  for _,r in ipairs(a.runs) do runs[#runs+1]=r end
  table.sort(runs,function(x,y)
    local xr,yr=rank[statuses[x]] or 9,rank[statuses[y]] or 9
    if xr~=yr then return xr<yr end
    if x.last~=y.last then return x.last>y.last end
    return x.id<y.id
  end)
  if #runs==0 then add("No agent activity found","ClaudeUsageMuted") end
  local labels={active="ACTIVE?",recent="RECENT LOG",unknown="UNKNOWN",
    completed="COMPLETED",failed="FAILED",stopped="STOPPED"}
  for _,r in ipairs(runs) do
    local s=statuses[r]
    local group=s=="active" and "ClaudeUsageNormal" or s=="failed" and "ClaudeUsageCritical"
      or (s=="unknown" or s=="recent") and "ClaudeUsageWarning" or "ClaudeUsageMuted"
    add("["..(labels[s] or "?").."] "..(r.name or "Agent"),group)
    add("ID: "..r.id,"ClaudeUsageMuted")
    if r.model then add("Model: "..r.model)
    elseif r.requested_model then add("Requested: "..r.requested_model,"ClaudeUsageMuted")
    else add("Model: --","ClaudeUsageMuted") end
    local elapsed=r.duration_ms and r.duration_ms/1000 or (r.finished or (s=="active" and now or r.last))-r.started
    add((r.finished and "Duration: " or s=="active" and "Elapsed: " or "Observed span: ")..duration(elapsed))
    if r.reported_tokens~=nil then add("Reported tokens: "..count(r.reported_tokens))
    elseif r.observed_tokens~=nil then add("Logged tokens: "..count(r.observed_tokens))
    else add("Tokens: --","ClaudeUsageMuted") end
    if r.tools~=nil then add("Tools: "..count(r.tools)) end
    if r.requests~=nil then add("Logged requests: "..count(r.requests)) end
    blank()
  end
  add("Active? is inferred, not a heartbeat.","ClaudeUsageMuted")
  add("Unlinked logs are not extra known calls.","ClaudeUsageMuted")
  add("r refresh | s switch | q close","ClaudeUsageMuted")
  return out
end
return M
