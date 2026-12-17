-- Date-based, bounded progression. No raw transcript content or identifiers.
local M={defaults={enabled=true,persist=true,animate=true,theme="orbit"}}
function M.validate_options(opts)
  for _,k in ipairs({"enabled","persist","animate"}) do
    assert(type(opts[k])=="boolean","invalid room."..k)
  end
  assert(opts.theme=="orbit" or opts.theme=="minimal","invalid room.theme")
end
local function day(now,offset)
  local d=os.date("*t",now)
  return os.date("%Y-%m-%d",os.time({year=d.year,month=d.month,day=d.day-offset,hour=12}))
end
local function allowed(now)
  local out={}
  for i=0,364 do out[day(now,i)]=true end
  return out
end
function M.clean(days,now)
  local out={}
  if type(days)~="table" then return out end
  for date in pairs(allowed(now)) do
    -- 1 = observed request; 2 = observed confirmed completion (also activity).
    if days[date]==1 or days[date]==2 then out[date]=days[date] end
  end
  return out
end
function M.merge(a,b,now)
  local out=M.clean(a,now)
  for d,v in pairs(M.clean(b,now)) do out[d]=math.max(out[d] or 0,v) end
  return out
end
function M.observe(days,analytics,agents,now)
  local observations={}
  for _,d in ipairs(analytics and analytics.days or {}) do
    if type(d.name)=="string" and type(d.requests)=="number" and d.requests>0 then observations[d.name]=1 end
  end
  for _,r in ipairs(agents and agents.runs or {}) do
    if r.linked_call and r.final_status=="completed" and type(r.finished)=="number"
      and r.finished>0 and r.finished<=now then
      observations[os.date("%Y-%m-%d",r.finished)]=2
    end
  end
  return M.merge(days,observations,now)
end
function M.signature(days)
  local keys={}
  for d,v in pairs(days) do keys[#keys+1]=d..":"..v end
  table.sort(keys)
  return table.concat(keys,"|")
end
function M.snapshot(days,now)
  days=M.clean(days,now)
  local count,crew,streak,longest,run=0,0,0,0,0
  for i=364,0,-1 do
    local v=days[day(now,i)]
    if v then
      count=count+1;run=run+1;longest=math.max(longest,run)
      if v==2 then crew=crew+1 end
    else run=0 end
  end
  for i=days[day(now,0)] and 0 or 1,364 do
    if not days[day(now,i)] then break end
    streak=streak+1
  end
  local xp=count*10+crew*5
  return {xp=xp,level=math.floor(xp/50)+1,next_xp=50-xp%50,progress=xp%50,
    days=count,crew_days=crew,streak=streak,longest=longest,today=days[day(now,0)]~=nil,
    achievements={{name="First Signal",earned=count>=1},{name="Crew Link",earned=crew>=1},
      {name="Steady Orbit",earned=longest>=3},{name="Full Week",earned=longest>=7},
      {name="Thirty Days",earned=count>=30}}}
end
return M
