package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local v=require("claude-usage.dashboard_view")
local now=1797379262
local state={updated_at=now,totals={total=2480000,requests=186,input=300000,output=180000,cache_creation=1000000,cache_read=1000000},
  limits={five_hour={used_percentage=42,updated_at=now,resets_at=now+8298},
    seven_day={used_percentage=68,updated_at=now,resets_at=now+302400},
    context={used_percentage=31,updated_at=now,size=200000}}}
local function text(rows)
  local t={} for _,r in ipairs(rows) do t[#t+1]=r.text end
  return table.concat(t,"\n")
end
local rows=v.render(state,{width=40,now=now})
local s=text(rows)
assert(s:find("Session / 5h  42%%"))
assert(s:find("Resets in 02h 18m 18s"))
assert(s:find("3d 12h 00m"))
assert(s:find("2,480,000",1,true))
assert(s:find("200,000",1,true))
for _,width in ipairs({1,3,12,20,28,40,52,100}) do
  for _,row in ipairs(v.render(state,{width=width,now=now})) do
    assert(#row.text<=width,row.text)
    if row.segments then
      local seg=row.segments[1];assert(seg.start<=seg.finish and seg.finish<=#row.text)
    end
  end
end
local unicode=v.render(state,{width=32,now=now,unicode=true})
assert(text(unicode):find("━",1,true))
assert(v.metric({used_percentage=0,updated_at=now},now,900).label=="0%")
assert(v.metric({used_percentage=100,updated_at=now},now,900).group=="ClaudeUsageCritical")
assert(v.metric({used_percentage=50,updated_at=now},now,900).group=="ClaudeUsageWarning")
assert(v.metric({used_percentage=81,updated_at=now-901},now,900).label=="~81%")
assert(v.metric({used_percentage=61,updated_at=now,resets_at=now},now,900).label=="Awaiting new window")
assert(v.metric(nil,now,900).label=="Unavailable")
assert(v.metric({used_percentage=101,updated_at=now},now,900).label=="Unavailable")
assert(text(v.render({},{width=52,now=now})):find("Unavailable",1,true))
assert(not text(v.render(state,{width=52,now=now+86400})):find("2,480,000",1,true))
print("PASS dashboard render: width, ASCII/Unicode, thresholds, countdown, stale, expired, missing and day rollover")
print(s)
