package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local a=require("claude-usage.agents")
local u=require("claude-usage.usage")
local v=require("claude-usage.agents_view")
local now=1797379262
local parent={agent_data=a.new_file(),records={}}
local child={agent_data=a.new_file(),records={}}
local orphan={agent_data=a.new_file(),records={}}
local function observe(file,row,t) a.observe(file.agent_data,row,t) end
local function call(id,name,bg,t)
  observe(parent,{type="assistant",cwd="/project",message={stop_reason="tool_use",content={
    {type="tool_use",id=id,name="Agent",input={subagent_type=name,run_in_background=bg,model="sonnet",prompt="private prompt",description="private desc"}}
  }}},t)
end
local function result(id,text,t,extra,is_error)
  observe(parent,{type="user",toolUseResult=extra,message={content={{type="tool_result",tool_use_id=id,content=text,is_error=is_error}}}},t)
end
call("sync","reviewer",false,now-500)
call("sync","reviewer",false,now-499)
result("sync","result <usage>subagent_tokens: 1500\ntool_uses: 3\nduration_ms: 2000</usage>",now-498)
call("background","backend",true,now-300)
result("background","Async agent launched",now-299,{agentId="abc"})
observe(child,{type="assistant",agentId="abc",cwd="/project",message={model="claude-sonnet-4-6"}},now-30)
local t=os.date("!%Y-%m-%dT%H:%M:%SZ",now-30)
local r=u.record({timestamp=t,message={model="claude-sonnet-4-6",id="m",usage={input_tokens=10,output_tokens=20}}})
u.merge(child.records,r,"one");u.merge(child.records,r,"two")
observe(orphan,{type="assistant",agentId="xyz",message={model="claude-opus-4-6"}},now-10)
call("old","stale-worker",false,now-1000)
call("err","failed-worker",true,now-250)
result("err","error",now-249,nil,true)
call("stop","other",true,now-150)
observe(parent,{type="queue-operation",content="<task-notification><tool-use-id>stop</tool-use-id><status>stopped</status></task-notification>"},now-149)
local files={["/p/s.jsonl"]=parent,["/p/s/subagents/agent-abc.jsonl"]=child,["/p/s/subagents/agent-xyz.jsonl"]=orphan}
local function build()return a.build(files,now,{history_hours=24})end
local function byid(stats,id)
 for _,run in ipairs(stats.runs) do if run.id==id then return run end end
 error("missing "..id)
end
local stats=build()
assert(#stats.runs==6,#stats.runs)
assert(byid(stats,"sync").reported_tokens==1500)
assert(byid(stats,"sync").duration_ms==2000)
assert(a.status(byid(stats,"sync"),now,600)=="completed")
assert(a.status(byid(stats,"background"),now,600)=="active")
assert(byid(stats,"background").observed_tokens==30)
assert(byid(stats,"background").model=="claude-sonnet-4-6")
assert(a.status(byid(stats,"old"),now,600)=="unknown")
assert(a.status(byid(stats,"err"),now,600)=="failed")
assert(a.status(byid(stats,"stop"),now,600)=="stopped")
assert(a.status(byid(stats,"xyz"),now,600)=="recent")
observe(parent,{type="attachment",attachment={prompt="<task-notification><tool-use-id>background</tool-use-id><status>completed</status><usage><subagent_tokens>42</subagent_tokens><tool_uses>2</tool_uses></usage></task-notification>"}},now-5)
observe(parent,{type="user",message={content="<task-notification><tool-use-id>background</tool-use-id><status>completed</status></task-notification>"}},now-4)
observe(parent,{type="assistant",message={stop_reason="end_turn",content={}}},now-3)
stats=build()
local b=byid(stats,"background")
assert(a.status(b,now,600)=="completed")
assert(b.reported_tokens==42 and b.observed_tokens==30)
assert(a.session_status(stats.sessions[1],now,150,600)=="idle")
assert(a.session_status({state="working_tool",time=now-599},now,150,600)=="working")
assert(a.session_status({state="working_tool",time=now-601},now,150,600)=="unknown")
assert(a.build(files,now,{enabled=false}).disabled)
for _,width in ipairs({1,12,30,52,80}) do
  local lines=v.render({agents=stats},{width=width,now=now})
  for _,line in ipairs(lines) do
    assert(#line.text<=width,line.text)
    assert(not line.text:find("private",1,true))
  end
end
local lines=v.render({agents=stats},{width=52,now=now})
for _,line in ipairs(lines) do print(line.text) end
print("PASS agents: sync, background ack/notification, merge, explicit link, logged tokens, stale, failure, stop, activity, privacy and widths")
