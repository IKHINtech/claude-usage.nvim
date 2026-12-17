package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local u=require("claude-usage.usage")
local a=require("claude-usage.analytics")
local v=require("claude-usage.analytics_view")
local now=os.time({year=2026,month=12,day=16,hour=15})
local function row(relative,h,id,model,input,out,cache,long,cwd)
  local d=os.date("*t",now)
  local t=os.time({year=d.year,month=d.month,day=d.day-relative,hour=h})
  return u.record({timestamp=os.date("!%Y-%m-%dT%H:%M:%SZ",t),cwd=cwd,
    requestId="r",message={id=id,model=model,usage={input_tokens=input,output_tokens=out,
    cache_creation_input_tokens=cache,cache_read_input_tokens=0,cache_creation={ephemeral_1h_input_tokens=long}}}})
end
local f={records={}}; local g={records={}}
local function add(r,target) u.merge(target.records,r,"fallback") end
add(row(0,9,"a","claude-sonnet-4-6",1000000,100,1000000,1000000,"/project/a"),f)
add(row(0,9,"a","claude-sonnet-4-6",1000000,200,1000000,1000000,"/project/a"),g)
add(row(6,10,"b","unknown-model",150,20,0,0,"/project/b"),f)
add(row(7,10,"c","claude-sonnet-4-6",999,0,0,0,"/project/c"),f)
add(row(0,16,"future","unknown-model",150,20,0,0,"/project/b"),f)
local data=a.build({f=f,g=g},now,{})
assert(#data.days==7 and #data.hours==24)
assert(data.today.requests==1 and data.today.total==2000200)
assert(data.latest_request.tokens==2000200 and data.latest_request.prior_count==0)
assert(data.week.requests==2 and data.week.total==2000370)
assert(data.hours[10].total==2000200 and data.days[1].total==170)
assert(data.models[1].name=="claude-sonnet-4-6" and data.projects[1].name=="/project/a")
assert(math.abs(data.week.cost_usd-9.003)<1e-8,data.week.cost_usd)
assert(data.week.unpriced_requests==1 and data.week.priced_requests==1)
local custom=a.build({f=f,g=g},now,{rates={["claude-sonnet-4-6"]={input=1,output=2,cache_5m=3,cache_1h=4,cache_read=5}}})
assert(math.abs(custom.week.cost_usd-5.0004)<1e-8)
assert(a.build({f=f,g=g},now,{enabled=false}).week.priced_requests==0)
for _,p in ipairs({"weekly","hourly","models","projects"}) do
 for _,w in ipairs({1,12,20,40,52}) do
  local rows=v.render({analytics=data},{width=w,now=now},p)
  for _,r in ipairs(rows) do assert(#r.text<=w,r.text) end
 end
end
local s={} for _,r in ipairs(v.render({analytics=data},{width=52,now=now},"weekly")) do s[#s+1]=r.text end
local text=table.concat(s,"\n")
assert(text:find("partial",1,true) and text:find("Missing rates: 1",1,true))
print("PASS analytics: seven calendar days, hours, cross-file dedup, model/project, pricing, custom rates, no future records, layouts")
print(text)

local baseline={records={}}
for i=1,6 do
  add(row(0,i,"base"..i,"claude-sonnet-4-6",100,0,0,0,"/project/a"),baseline)
end
add(row(0,10,"spike","claude-sonnet-4-6",900,0,0,0,"/project/a"),baseline)
local burn=a.build({baseline=baseline},now,{})
assert(burn.latest_request.tokens==900 and burn.latest_request.prior_count==6 and burn.latest_request.prior_average==100)
print("PASS latest request baseline excludes the latest response")
