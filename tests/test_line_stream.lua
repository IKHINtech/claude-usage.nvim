package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local stream=require("claude-usage.line_stream")
local s=stream.new(8)
local seen={}
local function cb(v)seen[#seen+1]=v or false end
assert(stream.feed(s,"abc",cb)==0 and #seen==0)
assert(stream.feed(s,"def\n12345678\n",cb)==0)
assert(seen[1]=="abcdef" and seen[2]=="12345678")
assert(stream.feed(s,"123456789",cb)==1 and s.size==0 and #s.parts==0)
assert(stream.feed(s,string.rep("x",200000),cb)==0 and s.size==0)
assert(stream.feed(s,"\nok\n\n",cb)==0)
assert(seen[3]==false and seen[4]=="ok" and seen[5]=="")
assert(stream.feed(s,"12345678",cb)==0 and stream.feed(s,"\n",cb)==0 and seen[6]=="12345678")
print("PASS bounded line stream: chunk boundaries, exact cap, oversized recovery, partial lines")
