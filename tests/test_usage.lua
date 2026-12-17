package.path = "./lua/?.lua;./lua/?/init.lua;" .. package.path
local u=require("claude-usage.usage")
local function row(ts,id,out,input,cache)
  return {timestamp=ts,requestId="request",message={id=id,usage={input_tokens=input,
    output_tokens=out,cache_read_input_tokens=cache,cache_creation_input_tokens=7}}}
end
local r=u.record(row("2026-12-16T00:01:02.123Z","m1",2,10,30))
assert(r.time==1797379262, tostring(r.time))
local equivalent=u.record(row("2026-12-16T07:01:02+07:00","m1",4,10,30))
assert(r.time==equivalent.time)
local f1={records={}}
u.merge(f1.records,r,"a")
u.merge(f1.records,equivalent,"b")
assert(f1.records["m1:request"].output==4)
local f2={records={}}
u.merge(f2.records,u.record(row("2026-12-16T00:01:02Z","m1",6,10,30)),"c")
u.merge(f2.records,u.record(row("2026-12-16T00:01:02Z","m2",1,5,0)),"d")
local sum=u.summarize({one=f1,two=f2},os.date("%Y-%m-%d",r.time))
assert(sum.requests==2)
assert(sum.input==15 and sum.output==7 and sum.cache_read==30 and sum.cache_creation==14 and sum.total==66)
assert(u.record({timestamp="invalid",usage={}})==nil)
assert(u.summarize({one=f1},"2000-01-01").total==0)
assert(u.timestamp("2026-02-30T00:00:00Z")==nil)
assert(u.timestamp("2026-12-16T00:00:00+99:00")==nil)
assert(u.timestamp("2026-12-16T00:00:00junk")==nil)
assert(u.timestamp("2024-02-29T00:00:00Z")~=nil)
assert(u.record(row("2026-12-16T00:01:02Z","x",1e308,10,0)).output==0)
print("PASS usage aggregation, timezone conversion, cross-file de-duplication and date filtering")
