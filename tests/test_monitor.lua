package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local f=require("claude-usage.forecast")
local m=require("claude-usage.monitor")
local v=require("claude-usage.forecast_view")
local function copy(t)local n={} for k,val in pairs(t) do n[k]=type(val)=="table" and copy(val) or val end return n end
local o=copy(m.defaults);o.stale_after=900;o.daily_target_tokens=100000
m.validate(o)
local now=1797379262
local reset=now+3600
local function quota(p,t,r) return {five_hour={used_percentage=p,updated_at=t,resets_at=r or reset}} end
local h=f.new()
local function observe(p,t,r)
  local l=quota(p,t,r);f.observe(h,l,t,o);return f.predict(h,"five_hour",l.five_hour,t,o)
end
assert(observe(50,now).status=="insufficient")
assert(observe(50,now).status=="insufficient")
assert(#h.samples.five_hour.points==1,"repeated bridge snapshot must not count")
assert(observe(60,now+150).status=="insufficient")
local projection=observe(70,now+300)
assert(projection.status=="before_reset")
assert(math.abs(projection.rate_per_hour-240)<0.001)
assert(projection.eta==now+750)
assert(f.predict(h,"five_hour",quota(70,now+300).five_hour,now+1201,o).status=="unavailable")
assert(f.predict(h,"five_hour",quota(70,now+300).five_hour,now+800,o).status=="projection_elapsed")
assert(observe(69,now+450).status=="insufficient","a decrease invalidates trend")
assert(observe(20,now+600,reset+3600).status=="insufficient")
assert(#h.samples.five_hour.points==1)
local q=f.new()
for i=0,2 do f.observe(q,quota(20+i,now+i*150),now+i*150,o) end
assert(f.predict(q,"five_hour",quota(22,now+300).five_hour,now+300,o).status=="after_reset")
local flat=f.new()
for i=0,2 do f.observe(flat,quota(20,now+i*150),now+i*150,o) end
assert(f.predict(flat,"five_hour",quota(20,now+300).five_hour,now+300,o).status=="steady")
local st=m.new(now)
local function has(events,kind)
 for _,e in ipairs(events) do if e.kind==kind then return true end end
 return false
end
assert(#m.quotas(st,quota(55,now),now,o)==0)
assert(has(m.quotas(st,quota(81,now+150),now+150,o),"quota"))
assert(#m.quotas(st,quota(81,now+150),now+150,o)==0)
local e=m.quotas(st,quota(96,now+300),now+300,o)
assert(has(e,"quota") and has(e,"forecast"))
assert(not has(m.quotas(st,quota(97,now+450),now+450,o),"quota"))
assert(#m.quotas(st,quota(35,now+600,reset+3600),now+600,o)==0)
assert(has(m.quotas(st,quota(51,now+750,reset+3600),now+750,o),"quota"))
local day=os.date("%Y-%m-%d",now)
local function daily(total,key,t)
 return {day=day,today={total=total},latest_request={key=key,time=t,tokens=50000,prior_count=10,prior_average=1000}}
end
local function runs(status,t)
 return {runs={{id="x",started=now-10,linked_call=true,finished=t,final_status=status}}}
end
assert(#m.scan(st,daily(90000,"old",now),runs("completed",now-1),now,o)==0)
local new={runs={{id="y",started=now+1,linked_call=true,finished=now+10,final_status="completed"}}}
local events=m.scan(st,daily(110000,"new",now+10),new,now+10,o)
assert(has(events,"target") and has(events,"agents") and has(events,"burn"))
assert(#m.scan(st,daily(110000,"new",now+10),new,now+20,o)==0)
local snapshot=m.snapshot(st,quota(51,now+750,reset+3600),daily(110000,"new",now+10),now+20,o)
assert(math.abs(snapshot.daily_percent-110)<1e-8 and snapshot.burn.ratio==50)
for _,width in ipairs({1,12,22,40,52}) do
  for _,line in ipairs(v.render({monitoring=snapshot},{now=now+20,width=width})) do assert(#line.text<=width,line.text) end
end
local disabled=copy(o);disabled.notifications.enabled=false
assert(#m.quotas(m.new(now),quota(99,now),now,disabled)==0)
local initial=copy(o);initial.notifications.notify_initial=true
assert(has(m.quotas(m.new(now),quota(99,now),now,initial),"quota"))
print("PASS forecast and alerts: distinct samples, min span, resets, stale, decrease, projection elapsed, threshold dedup, daily target, spike, completion, disabled, renderer widths")
for _,line in ipairs(v.render({monitoring=snapshot},{now=now+20,width=52})) do print(line.text) end
