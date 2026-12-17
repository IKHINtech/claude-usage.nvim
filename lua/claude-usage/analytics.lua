local M={}
local usage=require("claude-usage.usage")
local pricing=require("claude-usage.pricing")
local keys={"input","output","cache_creation","cache_read"}
local function bucket()
  local b=usage.zero();b.cost_usd=0;b.priced_requests=0;b.unpriced_requests=0;b.assumed_cache_requests=0
  return b
end
local function add(b,r,cost,assumed)
  for _,k in ipairs(keys) do b[k]=b[k]+(r[k] or 0);b.total=b.total+(r[k] or 0) end
  b.requests=b.requests+1
  if cost~=nil then
    b.cost_usd=b.cost_usd+cost;b.priced_requests=b.priced_requests+1
    if assumed then b.assumed_cache_requests=b.assumed_cache_requests+1 end
  else b.unpriced_requests=b.unpriced_requests+1 end
end
local function sorted(map)
  local list={}
  for name,b in pairs(map) do b.name=name;list[#list+1]=b end
  table.sort(list,function(a,b) if a.total==b.total then return a.name<b.name end return a.total>b.total end)
  return list
end
function M.build(files,now,opts,tick,filter)
  now=now or os.time();opts=opts or {}
  local a={day=os.date("%Y-%m-%d",now),days={},hours={},week=bucket(),models={},projects={}}
  local byday={}
  local localdate=os.date("*t",now)
  for i=6,0,-1 do
    -- Go via local noon and calendar arithmetic, not fixed 86400-second offsets (DST).
    local stamp=os.time({year=localdate.year,month=localdate.month,day=localdate.day-i,hour=12})
    local day=os.date("%Y-%m-%d",stamp)
    local b=bucket();b.name=day;byday[day]=b;a.days[#a.days+1]=b
  end
  a.today=byday[a.day]
  for i=0,23 do local b=bucket();b.name=string.format("%02d:00",i);a.hours[i+1]=b end
  local records=usage.collect(files,tick)
  local models,projects={},{}
  local latest
  for id,r in pairs(records) do
    local day=os.date("%Y-%m-%d",r.time)
    if r.time<=now+60 and byday[day] and (not filter or filter(r.project,r.project_inferred)) then
      local c,assumed=pricing.estimate(r,opts.rates,opts.enabled)
      add(byday[day],r,c,assumed);add(a.week,r,c,assumed)
      if day==a.day then
        add(a.hours[tonumber(os.date("%H",r.time))+1],r,c,assumed)
        if not latest or r.time>latest.time or (r.time==latest.time and id>latest.key) then
          local total=0;for _,k in ipairs(keys) do total=total+(r[k] or 0) end
          latest={key=id,time=r.time,tokens=total}
        end
      end
      local model=r.model or "(unknown model)"
      local project=r.project or "(unknown project)"
      models[model]=models[model] or bucket();projects[project]=projects[project] or bucket()
      add(models[model],r,c,assumed);add(projects[project],r,c,assumed)
    end
    if tick then tick() end
  end
  if latest then
    latest.prior_count=a.today.requests-1
    latest.prior_average=latest.prior_count>0 and (a.today.total-latest.tokens)/latest.prior_count or 0
    a.latest_request=latest
  end
  a.models=sorted(models);a.projects=sorted(projects)
  a.pricing_enabled=opts.enabled~=false
  return a
end
return M
