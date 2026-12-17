package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local p=require("claude-usage.progression")
local now=os.time({year=2026,month=12,day=16,hour=12})
local function date(offset)return os.date("%Y-%m-%d",os.time({year=2026,month=12,day=16+offset,hour=12}))end
local a={days={{name=date(-2),requests=1},{name=date(-1),requests=3},{name=date(0),requests=10000},{name=date(1),requests=5}}}
local runs={runs={{linked_call=true,final_status="completed",finished=now-1},
 {linked_call=true,final_status="completed",finished=now-5},
 {linked_call=false,final_status="completed",finished=now-86400},
 {linked_call=true,final_status="failed",finished=now-86400},
 {linked_call=true,final_status="completed",finished=now+3600}}}
local days=p.observe({},a,runs,now)
assert(days[date(0)]==2 and days[date(-1)]==1 and days[date(1)]==nil)
local s=p.snapshot(days,now)
assert(s.xp==35 and s.level==1 and s.next_xp==15 and s.streak==3 and s.longest==3)
assert(s.achievements[1].earned and s.achievements[2].earned and s.achievements[3].earned and not s.achievements[4].earned)
assert(p.signature(p.observe(days,a,runs,now))==p.signature(days),"scan replay must not increase XP")
assert(p.snapshot(days,now+86400).streak==3 and p.snapshot(days,now+2*86400).streak==0)
assert(p.snapshot({[date(-365)]=2,[date(0)]=3},now).xp==0)
assert(p.snapshot(p.merge(days,{[date(0)]=1},now),now).xp==35)
local five={}
for i=0,4 do five[date(-i)]=1 end
assert(p.snapshot(five,now).level==2 and p.snapshot(five,now).next_xp==50)
p.validate_options(p.defaults)
assert(not pcall(p.validate_options,{enabled=true,persist=true,animate=true,theme="broken"}))
local render=require("claude-usage.room_view").render
local state={profile="work",workspace="api",progression=s,agents={runs={},sessions={{state="working_tool",time=now}}}}
local function display(opts)
  local rows=render(state,opts)
  local lines={}
  for _,r in ipairs(rows) do assert(#r.text<=opts.width);lines[#lines+1]=r.text end
  return table.concat(lines,"\n")
end
local opts={width=52,now=now,room={animate=true,theme="orbit"}}
local first=display(opts)
opts.now=now+1;local second=display(opts)
assert(first~=second and first:find("Activity observed ~",1,true))
opts.room.animate=false;local static=display(opts)
opts.now=now+2;assert(display(opts)==static)
opts.now=now+601;assert(display(opts):find("Activity uncertain",1,true))
opts.width=12;display(opts)
opts.width=40;opts.room.theme="minimal";assert(display(opts):find("ORBIT",1,true))
state.error="scan failed";assert(display(opts):find("Scan failed",1,true))
opts.room.enabled=false;assert(display(opts):find("Room disabled",1,true))
print("PASS room progression: daily cap, replay, future/failed exclusion, streak, level, achievements, animation, narrow width, disabled")
