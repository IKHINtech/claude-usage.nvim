-- Contract test for atomic history I/O, using real temp files and mocked libuv/JSON.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local tmp=os.tmpname();os.remove(tmp)
assert(os.execute("mkdir "..string.format("%q",tmp)))
local stored
_G.vim={
 fn={mkdir=function()return 1 end},
 json={encode=function(data)stored=data;return "encoded" end,decode=function(raw)assert(raw=="encoded");return stored end},
 uv={fs_mkstemp=function()local path=tmp.."/.forecast-mock";return assert(io.open(path,"wb")),path end,
   fs_write=function(fd,s)assert(fd:write(s));return #s end,fs_close=function(fd)fd:close();return true end,
   fs_rename=function(a,b)return os.rename(a,b) end,fs_unlink=os.remove}
}
local h=require("claude-usage.history_store")
local now=1797379262
local profile={identity="one",cache_dir=tmp}
local opts={lookback_seconds=3600,stale_after=900,max_gap_seconds=900}
local data={samples={five_hour={reset=now+3600,points={{t=now-150,pct=30},{t=now,pct=40}}}}}
assert(h.save(profile,data,now,opts))
assert(stored.profile=="one" and stored.schema==1)
assert(#h.load(profile,now,opts).samples.five_hour.points==2)
assert(next(h.load({identity="two",cache_dir=tmp},now,opts).samples)==nil)
local f=assert(io.open(tmp.."/forecast-history.json","rb"));assert(f:read("*a")=="encoded");f:close()
assert(not io.open(tmp.."/.forecast-mock","rb"))
os.remove(tmp.."/forecast-history.json")
os.execute("rmdir "..string.format("%q",tmp))
print("PASS history storage contract: atomic replacement, identity binding and restoration")
