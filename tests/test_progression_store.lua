package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local tmp=os.tmpname();os.remove(tmp);assert(os.execute("mkdir "..string.format("%q",tmp)))
local stored
_G.vim={
 fn={mkdir=function()return 1 end},
 json={encode=function(d)stored=d;return "encoded" end,decode=function(r)assert(r=="encoded");return stored end},
 uv={fs_mkdir=function(p)local status=os.execute("mkdir "..string.format("%q",p).." 2>/dev/null");if status==true or status==0 then return true end;return nil,"busy" end,
 fs_rmdir=function(p)return os.remove(p) end,fs_mkstemp=function()local p=tmp.."/.room-mock";return assert(io.open(p,"wb")),p end,
 fs_write=function(fd,s)assert(fd:write(s));return #s end,fs_close=function(fd)fd:close() end,
 fs_rename=os.rename,fs_unlink=os.remove}
}
local store=require("claude-usage.progression_store")
local now=os.time({year=2026,month=12,day=16,hour=12})
local profile={identity="one",cache_dir=tmp}
local today=os.date("%Y-%m-%d",now)
local prev=os.date("%Y-%m-%d",now-86400)
assert(store.save(profile,{[today]=2},now))
assert(store.load(profile,now)[today]==2)
local ok,merged=store.save(profile,{[today]=1,[prev]=1,["garbage"]=2},now)
assert(ok and merged[today]==2 and merged[prev]==1 and merged.garbage==nil)
assert(next(store.load({identity="other",cache_dir=tmp},now))==nil)
assert(not io.open(tmp.."/.room-mock","rb"))
assert(os.execute("mkdir "..string.format("%q",tmp.."/.room-progress.lock")))
assert(not store.save(profile,{[today]=1},now))
assert(os.remove(tmp.."/.room-progress.lock"))
assert(store.load(profile,now)[today]==2)
local f=assert(io.open(tmp.."/room-progress.json","wb"));f:write("corrupt");f:close()
assert(next(store.load(profile,now))==nil)
os.remove(tmp.."/room-progress.json");os.execute("rmdir "..string.format("%q",tmp))
print("PASS progress storage: merge, atomic replacement, identity, corruption")
