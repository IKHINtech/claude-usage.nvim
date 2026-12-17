package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local function expand(p)return (p:gsub("^~","/home/me")) end
_G.vim={env={},fn={
  expand=expand,fnamemodify=function(p) return p end,
  has=function()return 0 end,stdpath=function()return "/cache" end,
  sha256=function(p)local n=0;for i=1,#p do n=(n*31+p:byte(i))%2147483647 end;return string.format("%016x",n)..string.rep("0",48) end,
},uv={fs_realpath=function(p)if p=="/alias" then return "/home/me/.claude" end;return p end}}
local p=require("claude-usage.profiles")
local h=require("claude-usage.history_store")
local a=require("claude-usage.analytics")
local u=require("claude-usage.usage")
local av=require("claude-usage.profiles_view")
local profiles,names,selected=p.build({profiles={personal={config_dir="~/.claude"},work={config_dir="~/.claude-work",workspaces={api="/project/api"}}},active_profile="work"})
assert(selected=="work" and #names==2 and profiles.personal.cache_dir~=profiles.work.cache_dir)
assert(profiles.personal.identity~=profiles.work.identity and profiles.work.strict)
assert(not pcall(p.build,{profiles={one={config_dir="~/.claude"},two={config_dir="/alias"}}}))
assert(not pcall(p.build,{profiles={one={config_dir="/a",cache_dir="/same"},two={config_dir="/b",cache_dir="/same"}}}))
assert(not pcall(p.build,{profiles={one={config_dir="/a"},two={config_dir="/a/sub"}}}))
assert(not pcall(p.build,{profiles={one={config_dir="/a"}},active_profile="missing"}))
local legacy=p.build({profiles={},config_dir="~/.claude",cache_dir="/custom"})
assert(not legacy.default.strict and legacy.default.cache_dir=="/custom")
local scope=p.resolve_workspace(profiles.work,"api","/other")
local filter=p.filter(scope)
assert(filter("/project/api") and filter("/project/api/child"))
assert(not filter("/project/api-other") and not filter("/project/api",true))
assert(not filter("encoded-project") and not filter(nil))
assert(p.filter(p.resolve_workspace(profiles.work,"all","/other"))==nil)
assert(p.resolve_workspace(profiles.work,"cwd","/other").root=="/other")
local now=1797379262
local t=os.date("!%Y-%m-%dT%H:%M:%SZ",now)
local function rec(id,cwd,input)
 return u.record({timestamp=t,cwd=cwd,message={id=id,usage={input_tokens=input}}})
end
local files={first={records={a=rec("a","/project/api/a",100),b=rec("b","/project/api-other",200),c=rec("c",nil,300)}}}
assert(a.build(files,now,{}).today.total==600)
assert(a.build(files,now,{},nil,filter).today.total==100)
local opts={lookback_seconds=3600,stale_after=900,max_gap_seconds=900}
local data={schema=1,profile=profiles.work.identity,samples={five_hour={reset=now+3600,points={{t=now-600,pct=20},{t=now-300,pct=30},{t=now,pct=40}}}}}
assert(#h.validate(data,profiles.work.identity,now,opts).samples.five_hour.points==3)
assert(next(h.validate(data,profiles.personal.identity,now,opts).samples)==nil)
assert(next(h.validate(data,profiles.work.identity,now+901,opts).samples)==nil)
data.samples.five_hour.points[3].pct=10
assert(next(h.validate(data,profiles.work.identity,now,opts).samples)==nil)
for _,w in ipairs({1,12,24,52}) do
 for _,row in ipairs(av.render({profiles={{name="personal",active=true},{name="work"}},scope=scope},{width=w})) do assert(#row.text<=w) end
end
print("PASS profiles, duplicate and overlap checks, workspace containment, filtered totals, history identity/stale validation, profiles renderer")
