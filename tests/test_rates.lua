package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local tmp=os.tmpname();os.remove(tmp)
-- URI-free temporary directory path used only in this unit test.
assert(os.execute("mkdir "..string.format("%q",tmp)))
local rows={
  ["aaa.json"]={schema=1,updated_at=900,workspace="/work/a",
    five_hour={used_percentage=12,resets_at=1500},
    seven_day={used_percentage=63,resets_at=3000},context={used_percentage=20}},
  ["bbb.json"]={schema=1,updated_at=950,workspace="/work/b",
    five_hour={used_percentage=42,resets_at=1500},context={used_percentage=90}},
  ["ccc.json"]={schema=1,updated_at=980,workspace="/work/a",
    five_hour={used_percentage=88,resets_at=990},context={used_percentage=31}},
}
local names={"aaa.json","bbb.json","ccc.json"}
for _,name in ipairs(names) do
  local f=assert(io.open(tmp.."/"..name,"w")); f:write(name);f:close()
end
_G.vim={uv={
  fs_scandir=function() return {i=0} end,
  fs_scandir_next=function(req) req.i=req.i+1;if names[req.i] then return names[req.i],"file" end end,
  fs_realpath=function(path)return path end,
},fn={has=function() return 0 end},json={decode=function(s)return assert(rows[s]) end}}
local rate=require("claude-usage.rate_limits")
local got=rate.read(tmp,"/work/a/sub",1000)
assert(got.five_hour==nil,"expired newest window must not fall back")
assert(got.seven_day.used_percentage==63)
assert(got.context.used_percentage==31)
assert(rate.format(got.context,1000,10)=="~31%")
assert(rate.format(nil,1000,10)=="--")
assert(rate.read(tmp,"/work/b",1000).context.used_percentage==90)
rows["aaa.json"].profile_id="personal"
rows["bbb.json"].profile_id="work"
assert(rate.read(tmp,"/work/b",1000,"work",true).five_hour.used_percentage==42)
assert(rate.read(tmp,"/work/a/sub",1000,"personal",true).five_hour.used_percentage==12)
assert(next(rate.read(tmp,"/work/a",1000,"unknown",true))==nil)
assert(rate.read(tmp,"/work/a",1000,"unknown",false).context.used_percentage==31)
for _,name in ipairs(names) do os.remove(tmp.."/"..name) end
os.execute("rmdir "..string.format("%q",tmp))
print("PASS rate reader: expiration, missing, staleness, workspace selection")
