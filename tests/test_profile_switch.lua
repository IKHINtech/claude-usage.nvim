-- Mock Neovim orchestration; explicit generation cancellation and per-profile state.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local function clone(v)
  if type(v)~="table" then return v end
  local t={} for k,x in pairs(v) do t[k]=clone(x) end return t
end
local function merge(a,b)
  for k,v in pairs(b or {}) do
    if type(v)=="table" and type(a[k])=="table" then merge(a[k],v) else a[k]=clone(v) end
  end
  return a
end
local queue={}
local now=os.time()
local scanned={}
local timers={}
local cwd="/workspace/api"
_G.vim={
  uv={fs_realpath=function(p)return p end,hrtime=function()return 0 end,new_timer=function()
    local t={start=function(self,_,_,cb)self.cb=cb end,stop=function(self)self.stopped=true end,close=function(self)self.closed=true end}
    timers[#timers+1]=t;return t
  end},
  fn={expand=function(p)return p end,fnamemodify=function(p)return p end,sha256=function(p)
      local n=0;for i=1,#p do n=(n*31+p:byte(i))%2147483647 end;return string.format("%016x",n)..string.rep("0",48) end,
    stdpath=function()return "/cache" end,has=function()return 0 end,getcwd=function()return cwd end},
  env={},tbl_deep_extend=function(_,a,b)return merge(a,b) end,deepcopy=clone,
  schedule=function(cb)queue[#queue+1]=cb end,defer_fn=function(cb)queue[#queue+1]=cb end,schedule_wrap=function(cb)return cb end,
  cmd=function()end,api={nvim_exec_autocmds=function()end},notify=function()end,log={levels={INFO=1,WARN=2,ERROR=3}},
}
local function drain()
  while #queue>0 do local f=table.remove(queue,1);f() end
end
local function dataset(n)
  return {day=os.date("%Y-%m-%d",now),today={total=n},days={{name=os.date("%Y-%m-%d",now),requests=n>100 and 1 or 0}},projects={{name="/workspace/api"}}}
end
package.loaded["claude-usage.transcripts"]={
  new=function(dir)return {dir=dir} end,
  scan=function(scanner,_,__,filter)
    scanned[#scanned+1]=scanner.dir
    local n=scanner.dir=="/personal" and 100 or 200
    return {analytics=dataset(filter and (filter("/workspace/api") and n/2 or 0) or n),
      agents={runs={},sessions={}},account_analytics=dataset(n),account_agents={runs={},sessions={}}}
  end
}
package.loaded["claude-usage.rate_limits"]={
  read=function(dir,_,__,id,strict)
    assert(strict and id)
    return {five_hour={used_percentage=dir=="/cache-personal" and 20 or 80,updated_at=now,resets_at=now+3600}}
  end,
  format=function(m)return m and tostring(m.used_percentage).."%" or "--" end
}
local core=require("claude-usage")
core.setup({persist_forecast=false,room={persist=false},profiles={personal={config_dir="/personal",cache_dir="/cache-personal"},
  work={config_dir="/work",cache_dir="/cache-work",workspaces={api="/workspace/api"}}},active_profile="personal"})
assert(core.get().profile=="personal" and core.get().running)
-- Old scan is queued. Switch before the previous continuation runs.
assert(core.switch_profile("work"))
drain()
assert(#scanned==1 and scanned[1]=="/work")
assert(core.get().totals.total==200 and core.get().limits.five_hour.used_percentage==80)
assert(core.get().progression.xp==10)
assert(core.set_workspace("api"))
drain()
assert(core.get().totals.total==100 and core.get().account_analytics.today.total==200)
assert(core.get().progression.xp==10,"workspace does not change account progress")
assert(core.get().monitoring.daily_tokens==200,"target remains account-wide")
-- A timer callback queued for an old generation cannot refresh new profile.
timers[1].cb();assert(#queue==0)
assert(core.switch_profile("personal"));drain()
assert(core.get().totals.total==100 and core.get().limits.five_hour.used_percentage==20)
assert(core.get().progression.xp==0,"profile isolation")
assert(core.switch_profile("work"));drain()
assert(core.get().scope.label=="api" and core.get().totals.total==100)
assert(core.get().progression.xp==10)
assert(core.set_workspace("cwd"));drain()
cwd="/workspace/elsewhere";core.refresh();drain()
assert(core.get().scope.root==cwd and core.get().totals.total==0)
assert(core.statusline():find("Claude[work]",1,true))
assert(not pcall(core.setup,{scanner={max_line_bytes=1}}))
assert(core.get().profile=="work","invalid reconfiguration must preserve working profile")
assert(not pcall(core.setup,{refresh_interval=math.huge}))
core.stop()
print("PASS profile switch orchestration: stale scan/timer canceled, account isolation, scoped analytics, account-wide monitoring, remembered workspace, cwd follow")
