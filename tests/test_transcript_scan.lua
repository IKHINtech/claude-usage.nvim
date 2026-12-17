-- Real file contents plus fake libuv traversal: append, oversized, corruption,
-- truncate/replace, and file mutation while scan coroutine is suspended.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local tmp=os.tmpname();os.remove(tmp)
assert(os.execute("mkdir -p "..string.format("%q",tmp.."/projects")))
local path=tmp.."/projects/demo.jsonl"
local stamp=1
local function write(content,mode)
  local f=assert(io.open(path,mode or "wb"));f:write(content);f:close();stamp=stamp+1
end
local now=os.time()
local function stat(p)
  if p==tmp.."/projects" then return {type="directory"} end
  local f=io.open(p,"rb");if not f then return end
  local size=f:seek("end");f:close()
  return {type="file",size=size,ino=1,dev=1,mtime={sec=now,nsec=stamp}}
end
_G.vim={uv={fs_stat=stat,fs_lstat=stat,fs_scandir=function()return {} end,
  fs_scandir_next=function(r)if not r.seen then r.seen=true;return "demo.jsonl","file" end end},
  json={decode=function(line)
    local id,out=line:match("^(%w+):(%d+)$");assert(id)
    return {timestamp=os.date("!%Y-%m-%dT%H:%M:%SZ",now),message={id=id,usage={output_tokens=tonumber(out)}}}
  end}}
local scanner=require("claude-usage.transcripts")
local s=scanner.new(tmp,{max_line_bytes=16})
local function start()return coroutine.create(function()return scanner.scan(s,{enabled=false})end)end
local function finish(co)
  local ok,r
  repeat ok,r=coroutine.resume(co);assert(ok,r) until coroutine.status(co)=="dead"
  return r
end
write("one:2\ntwo")
local r=finish(start());assert(r.analytics.today.total==2)
write(":3\ninvalid\n"..string.rep("z",70000).."\nthree:4\n","ab")
r=finish(start());assert(r.analytics.today.total==9 and r.diagnostics.invalid==1 and r.diagnostics.oversized==1)
r=finish(start());assert(r.analytics.today.total==9)
write("new:5\n")
r=finish(start());assert(r.analytics.today.total==5 and r.diagnostics.invalid==0 and r.diagnostics.oversized==0)
write(string.rep("q",70000).."\n")
local co=start();assert(coroutine.resume(co))
write("changed:7\n")
r=finish(co);assert(r.diagnostics.errors==1 and r.analytics.today.total==0)
r=finish(start());assert(r.analytics.today.total==7)
os.remove(path);os.execute("rmdir "..string.format("%q",tmp.."/projects").." "..string.format("%q",tmp))
print("PASS transcript streaming: append, malformed/oversize, replace, suspended mutation recovery")
