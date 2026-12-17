-- Pure notification reducer. The caller decides how to display events.
local M={}
local forecast=require("claude-usage.forecast")
M.defaults={
  enabled=true,lookback_seconds=3600,min_samples=3,min_span_seconds=300,
  min_delta_pp=1,max_gap_seconds=900,
  notifications={enabled=true,thresholds={50,80,95},notify_initial=false,forecast=true,agents=true,burn=true,target=true},
  daily_target_tokens=0,burn_multiplier=3,burn_min_requests=5,burn_min_tokens=10000,
  burn_max_age_seconds=600,agent_max_age_seconds=600,
}
local function valid(n,min,max)
  return type(n)=="number" and n>=min and n<=max and n<math.huge
end
function M.validate(o)
  assert(type(o)=="table" and type(o.enabled)=="boolean","invalid monitoring.enabled")
  local ranges={lookback_seconds={300,86400},min_samples={2,512},min_span_seconds={1,86400},
    min_delta_pp={0.01,100},max_gap_seconds={30,86400},daily_target_tokens={0,1e15},
    burn_multiplier={1.01,100},burn_min_requests={1,10000},burn_min_tokens={0,1e15},
    burn_max_age_seconds={1,86400},agent_max_age_seconds={1,86400}}
  for k,r in pairs(ranges) do assert(valid(o[k],r[1],r[2]),"invalid monitoring."..k) end
  for _,k in ipairs({"min_samples","daily_target_tokens","burn_min_requests","burn_min_tokens"}) do assert(o[k]%1==0,"monitoring."..k.." must be an integer") end
  assert(o.min_span_seconds<=o.lookback_seconds,"monitoring min span exceeds lookback")
  local n=o.notifications
  assert(type(n)=="table" and type(n.thresholds)=="table","invalid monitoring.notifications")
  for _,k in ipairs({"enabled","notify_initial","forecast","agents","burn","target"}) do
    assert(type(n[k])=="boolean","invalid monitoring.notifications."..k)
  end
  local seen={}
  for _,t in ipairs(n.thresholds) do
    assert(valid(t,1,100) and t%1==0 and not seen[t],"invalid or duplicate notification threshold")
    seen[t]=true
  end
  return o
end
function M.new(now)
  return {history=forecast.new(),windows={},agents_seen={},burn_seen={},started=now,
    initial_scan=false,day=nil,target_sent=false,last_burn=nil}
end
local function event(events,kind,level,message)
  events[#events+1]={kind=kind,level=level,message=message}
end
local keys={{"five_hour","5h"},{"seven_day","7d"}}
function M.quotas(st,limits,now,opts)
  local events={}
  forecast.observe(st.history,limits,now,opts)
  if not opts.enabled then return events end
  for _,pair in ipairs(keys) do
    local key,label=pair[1],pair[2]
    local m=limits[key]
    if type(m)=="table" and valid(m.used_percentage,0,100)
       and valid(m.updated_at,0,now+60) and now-m.updated_at<=opts.stale_after
       and valid(m.resets_at,now+0.001,math.huge) then
      local w=st.windows[key]
      local new=not w or w.reset~=m.resets_at
      if new and (not w or m.updated_at>w.last_t) then w={reset=m.resets_at,seen={},last_t=-1};st.windows[key]=w end
      if w.reset==m.resets_at and m.updated_at>w.last_t then
        local highest
        for _,t in ipairs(opts.notifications.thresholds) do
          if m.used_percentage>=t and not w.seen[t] then
            w.seen[t]=true
            if (not new or opts.notifications.notify_initial) and (not highest or t>highest) then highest=t end
          end
        end
        w.last_t=m.updated_at
        if highest then
          event(events,"quota",highest>=95 and "error" or "warn",
            ("%s quota %d%% (crossed %d%%)"):format(label,math.floor(m.used_percentage+0.5),highest))
        end
      end
      local f=forecast.predict(st.history,key,m,now,opts)
      if w.reset==m.resets_at and f.status=="before_reset" and not w.forecast_sent then
        w.forecast_sent=true
        if opts.notifications.forecast and (not new or opts.notifications.notify_initial) then event(events,"forecast","warn",label.." may reach its limit before reset at the observed pace.") end
      end
    end
  end
  if not opts.notifications.enabled then return {} end
  return events
end
function M.scan(st,analytics,agents,now,opts)
  local events={}
  if not opts.enabled then return events end
  local today=os.date("%Y-%m-%d",now)
  if st.day~=today then st.day=today;st.target_sent=false;st.burn_seen={};st.last_burn=nil end
  if analytics and analytics.day==today then
    local total=analytics.today.total
    local target=opts.daily_target_tokens
    if target>0 and total>=target and not st.target_sent then
      st.target_sent=true
      if (st.initial_scan or opts.notifications.notify_initial) and opts.notifications.target then
        event(events,"target","info",("Daily token target reached: %.0f / %.0f"):format(total,target))
      end
    end
    local r=analytics.latest_request
    if r and r.prior_count>=opts.burn_min_requests and r.prior_average>0
       and r.tokens>=opts.burn_min_tokens and r.tokens>=r.prior_average*opts.burn_multiplier
       and r.time<=now+60 and now-r.time<=opts.burn_max_age_seconds then
      st.last_burn={ratio=r.tokens/r.prior_average,tokens=r.tokens,average=r.prior_average,time=r.time}
      if not st.burn_seen[r.key] then
        st.burn_seen[r.key]=true
        if st.initial_scan and opts.notifications.burn then
          event(events,"burn","warn",("Token spike: %.1fx earlier daily average (%.0f tokens)."):format(st.last_burn.ratio,r.tokens))
        end
      end
    end
  end
  local completed,failed=0,0
  for _,run in ipairs(agents and agents.runs or {}) do
    if run.linked_call and run.finished and (run.final_status=="completed" or run.final_status=="failed" or run.final_status=="stopped") then
      local key=run.id..":"..tostring(run.started)
      if not st.agents_seen[key] then
        st.agents_seen[key]=run.finished
        if st.initial_scan and run.finished>=st.started and run.finished<=now+60 and now-run.finished<=opts.agent_max_age_seconds then
          if run.final_status=="completed" then completed=completed+1 else failed=failed+1 end
        end
      end
    end
  end
  for k,t in pairs(st.agents_seen) do if t<now-8*86400 then st.agents_seen[k]=nil end end
  if opts.notifications.agents then
    if completed>0 then event(events,"agents","info",("%d subagent(s) confirmed completed."):format(completed)) end
    if failed>0 then event(events,"agents","warn",("%d subagent(s) failed or stopped."):format(failed)) end
  end
  st.initial_scan=true
  if not opts.notifications.enabled then return {} end
  return events
end
function M.snapshot(st,limits,analytics,now,opts)
  local o={enabled=opts.enabled,quotas=forecast.snapshot(st.history,limits,now,opts),daily_target=opts.daily_target_tokens}
  if analytics and analytics.day==os.date("%Y-%m-%d",now) then
    o.daily_tokens=analytics.today.total
    if o.daily_target>0 then o.daily_percent=o.daily_tokens/o.daily_target*100 end
  end
  if st.last_burn and now-st.last_burn.time<=opts.burn_max_age_seconds then o.burn=st.last_burn end
  return o
end
return M
