-- Documentation-only fixture. Never reads Claude transcripts, credentials, or caches.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local now=os.time({year=2026,month=12,day=16,hour=15,min=42,sec=18})
local usage=require("claude-usage.usage")
local analytics=require("claude-usage.analytics")
local progression=require("claude-usage.progression")
local file={records={}}
local models={"claude-sonnet-4-6","claude-haiku-4-5","claude-opus-4-6"}
local projects={"/workspace/demo-api","/workspace/demo-ui","/workspace/demo-tools"}
local id=0
for day=6,0,-1 do
  local n=day==0 and 186 or 44+((day*43)%115)
  for i=1,n do
    id=id+1
    local start=os.time({year=2026,month=12,day=16-day,hour=8})
    local stamp=start+(i%8)*3600+(i*37)%3600
    if day==0 then stamp=math.min(stamp,now-60) end
    local model=models[1+(i%10==0 and 2 or i%3==0 and 1 or 0)]
    local r=usage.record({timestamp=os.date("!%Y-%m-%dT%H:%M:%SZ",stamp),
      cwd=projects[1+i%3],requestId="fixture",message={id="demo-"..id,model=model,usage={
      input_tokens=800+(i*71)%1500,output_tokens=500+(i*29)%900,
      cache_creation_input_tokens=1500+(i*123)%4000,cache_read_input_tokens=6000+(i*113)%12000}}})
    usage.merge(file.records,r,"fixture")
  end
end
local a=analytics.build({fixture=file},now,{})
local state={profile="work",workspace="all",updated_at=now,totals=a.today,analytics=a,
  limits={five_hour={used_percentage=42,updated_at=now,resets_at=now+8298},
    seven_day={used_percentage=18,updated_at=now,resets_at=now+302400},
    context={used_percentage=31,updated_at=now,size=200000}},
  agents={updated_at=now,sessions={{state="working_tool",time=now-25},{state="idle",time=now-100}},
    runs={{id="demo-agent-01",name="Review",model=models[1],linked_call=true,started=now-118,last=now-9,observed_tokens=12400,tools=4,requests=6},
      {id="demo-agent-02",name="Explore",model=models[2],linked_call=true,started=now-340,last=now-170,finished=now-170,final_status="completed",reported_tokens=9800,tools=6,requests=8}}},
  monitoring={enabled=true,daily_target=4000000,daily_tokens=a.today.total,daily_percent=a.today.total/40000,
    quotas={five_hour={pct=42,samples=5,span=7200,rate_per_hour=11.0,status="after_reset",reset=now+8298},
      seven_day={pct=18,samples=12,span=86400,rate_per_hour=0.5,status="after_reset",reset=now+302400}}},
  profiles={{name="personal"},{name="work",active=true}},
  scope={label="all"}}
local days={}
for i=0,4 do days[os.date("%Y-%m-%d",now-i*86400)]=i==0 and 2 or 1 end
state.progression=progression.snapshot(days,now)
local function emit(name,rows,width)
  table.insert(rows,2,{text=("Menu [m/Enter] | i layout"):sub(1,width),group="ClaudeUsageHeading"})
  for _,r in ipairs(rows) do
    local seg=r.segments and r.segments[1]
    print(table.concat({name,r.group or "",seg and seg.start or "",seg and seg.finish or "",seg and seg.group or "",r.text},"\t"))
  end
end
local function render(name,module,width,compact,page)
  local rows=require("claude-usage."..module).render(state,{width=width,now=now,unicode=true,compact=compact,
    room={enabled=true,animate=true,theme="orbit"}},page)
  emit(name,rows,width)
end
render("float","dashboard_view",52,false)
render("sidebar","dashboard_view",36,false)
render("integrated","dashboard_view",36,true)
for _,p in ipairs({"hourly","weekly","models","projects"}) do render(p,"analytics_view",58,false,p) end
render("agents","agents_view",58,false)
render("forecast","forecast_view",58,false)
render("profiles","profiles_view",58,false)
render("room","room_view",58,false)
render("room_compact","room_view",36,true)
