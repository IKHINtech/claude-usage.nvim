-- Local, transcript-only observations. No prompt text or tool arguments retained.
local M={}
local usage=require("claude-usage.usage")
local function tbl(v)return type(v)=="table" and v or {} end
local function str(v)return type(v)=="string" and v~="" and v or nil end
local function nat(v)
  return type(v)=="number" and v>=0 and v<math.huge and v or nil
end
local function tag(text,name)
  local literal=name:gsub("([^%w])","%%%1")
  return type(text)=="string" and text:match("<"..literal..">%s*([^<]-)%s*</"..literal..">") or nil
end
local function result_text(block)
  if type(block.content)=="string" then return block.content end
  local parts={}
  for _,b in ipairs(tbl(block.content)) do
    if type(b)=="table" and b.type=="text" and type(b.text)=="string" then parts[#parts+1]=b.text end
  end
  return table.concat(parts,"\n")
end
local function result_metrics(text)
  local segment=type(text)=="string" and text:match("<usage>(.-)</usage>")
  if not segment then return {} end
  local function get(k)
    return nat(tonumber(tag(segment,k) or segment:match(k.."%s*:%s*(%d+)")))
  end
  return {tokens=get("subagent_tokens") or get("total_tokens"),tools=get("tool_uses"),duration_ms=get("duration_ms")}
end
local terminal={completed="completed",success="completed",failed="failed",error="failed",
  stopped="stopped",cancelled="stopped",canceled="stopped",killed="stopped",aborted="stopped"}
local final_reason={end_turn=true,stop_sequence=true,max_tokens=true,refusal=true}
function M.new_file()
  return {calls={},results={},acks={},activity=nil}
end
local function put_result(data,id,t,status,metrics,agent_id)
  if not id or not status then return end
  local prev=data.results[id]
  if not prev then prev={time=t,status=status};data.results[id]=prev end
  if t>=prev.time then prev.status=status;prev.time=t end
  for _,k in ipairs({"tokens","tools","duration_ms"}) do
    if metrics[k]~=nil then prev[k]=math.max(prev[k] or 0,metrics[k]) end
  end
  prev.agent_id=agent_id or prev.agent_id
end
local function note_activity(data,row,t,msg)
  if row.isSidechain or type(row.agentId)=="string" then return end
  local state
  if row.type=="assistant" then
    if final_reason[msg.stop_reason] then state="idle"
    elseif msg.stop_reason=="tool_use" then state="working_tool"
    elseif msg.stop_reason==nil or msg.stop_reason=="stop_sequence" then state="working" end
  elseif row.type=="user" then
    -- Task notifications and synthetic records do not prove a new user turn.
    if row.isMeta or row.isVisibleInTranscriptOnly or (type(msg.content)=="string" and msg.content:find("^<task%-notification>")) then return end
    if type(msg.content)=="string" and msg.content:find("^%[Request interrupted by user") then state="idle"
    else state="working" end
  elseif row.type=="system" and row.subtype=="interrupted" then state="idle" end
  if state and (not data.activity or t>=data.activity.time) then data.activity={time=t,state=state} end
end
function M.observe(data,row,t)
  if type(row)~="table" or not t then return end
  local msg=tbl(row.message)
  if str(row.cwd) then data.project=row.cwd end
  if str(row.agentId) then data.agent_id=row.agentId end
  if str(msg.model) then data.model=msg.model end
  data.first=math.min(data.first or t,t);data.last=math.max(data.last or t,t)
  note_activity(data,row,t,msg)
  if type(msg.content)=="table" then
    local result_count=0
    for _,b in ipairs(msg.content) do if type(b)=="table" and b.type=="tool_result" then result_count=result_count+1 end end
    for _,b in ipairs(msg.content) do
      if type(b)=="table" then
        if b.type=="tool_use" and (b.name=="Agent" or b.name=="Task") and str(b.id) then
          local input=tbl(b.input)
          local call=data.calls[b.id]
          if not call then call={time=t};data.calls[b.id]=call end
          call.time=math.min(call.time,t)
          call.name=str(input.subagent_type) or call.name or "general-purpose"
          call.requested_model=str(input.model) or call.requested_model
          call.background=call.background or input.run_in_background==true
        elseif b.type=="tool_result" and str(b.tool_use_id) then
          local id=b.tool_use_id
          local call=data.calls[id]
          -- Tool results may precede the invocation in an incomplete transcript.
          -- Only known Agent/Task calls are retained to avoid collecting unrelated IDs.
          if call then
            local text=result_text(b)
            local result=result_count==1 and tbl(row.toolUseResult) or {}
            local agent_id=str(result.agentId) or str(result.agent_id) or tag(text,"agent-id")
            local metrics=result_metrics(text)
            metrics.tokens=metrics.tokens or nat(result.totalTokens)
            metrics.tools=metrics.tools or nat(result.totalToolUseCount)
            metrics.duration_ms=metrics.duration_ms or nat(result.totalDurationMs)
            local st=terminal[result.status]
            if b.is_error then st="failed" end
            local ack=text:match("^%s*Async agent launched") or result.isAsync==true or result.status=="async_launched"
            if not agent_id and (ack or metrics.tokens~=nil) then
              agent_id=text:match("^agentId:%s*([%w_-]+)") or text:match("\nagentId:%s*([%w_-]+)")
            end
            if not st and (ack or (call.background and metrics.tokens==nil and metrics.duration_ms==nil)) then
              data.acks[id]={time=t,agent_id=agent_id}
            else
              put_result(data,id,t,st or "completed",metrics,agent_id)
            end
          end
        end
      end
    end
  end
  local notif=type(msg.content)=="string" and msg.content
    or row.type=="queue-operation" and row.content
    or row.type=="attachment" and tbl(row.attachment).prompt
  if type(notif)=="string" and notif:find("^%s*<task%-notification>") then
    local id=tag(notif,"tool-use-id")
    local st=terminal[tag(notif,"status")]
    if id and st then put_result(data,id,t,st,result_metrics(notif),tag(notif,"agent-id")) end
  end
end
function M.prune(data,cutoff)
  for id,call in pairs(data.calls) do
    local a,r=data.acks[id],data.results[id]
    if math.max(call.time,a and a.time or 0,r and r.time or 0)<cutoff then
      data.calls[id]=nil;data.acks[id]=nil;data.results[id]=nil
    end
  end
  for id,r in pairs(data.results) do if not data.calls[id] and r.time<cutoff then data.results[id]=nil end end
end
function M.file_identity(path)
  local normalized=path:gsub("\\","/")
  local parent,id=normalized:match("^(.-)/subagents/agent%-([^/]+)%.jsonl$")
  if parent and id then return parent..".jsonl",id end
  return normalized,nil
end
local function totals(file,now,tick)
  local sum,count,model=0,0,nil
  local most_recent=0
  for _,r in pairs(file.records or {}) do
    if r.time<=now+60 then
      sum=sum+(r.input or 0)+(r.output or 0)+(r.cache_creation or 0)+(r.cache_read or 0)
      count=count+1
      if r.model and r.time>=most_recent then model=r.model;most_recent=r.time end
    end
    if tick then tick() end
  end
  return count>0 and sum or nil,count,model
end
local function classify(a,now,stale)
  if a.finished then return a.final_status end
  if now-(a.last or a.started)>stale then return "unknown" end
  return a.linked_call and "active" or "recent"
end
function M.status(run,now,stale)
  return classify(run,now,stale)
end
function M.session_status(s,now,stale,tool_stale)
  if s.state=="idle" then return "idle" end
  if now-s.time>(s.state=="working_tool" and tool_stale or stale) then return "unknown" end
  return "working"
end
function M.build(files,now,opts,tick,filter)
  opts=opts or {};now=now or os.time()
  if opts.enabled==false then return {runs={},sessions={},updated_at=now,disabled=true} end
  local cutoff=now-(opts.history_hours or 24)*3600
  local out={runs={},sessions={},updated_at=now}
  local side,consumed={},{}
  for path,file in pairs(files) do
    local parent,id=M.file_identity(path)
    local d=file.agent_data or {}
    if id then
      side[parent]=side[parent] or {}
      side[parent][id]=file
      if d.agent_id then side[parent][d.agent_id]=file end
    end
    if tick then tick() end
  end
  for path,file in pairs(files) do
    local parent,id=M.file_identity(path)
    local d=file.agent_data or {}
    if not id then
      if d.activity and d.activity.time>=cutoff and d.activity.time<=now+60 and (not filter or filter(d.project)) then
        out.sessions[#out.sessions+1]={project=d.project,state=d.activity.state,time=d.activity.time}
      end
      for call_id,call in pairs(d.calls or {}) do
        local result=tbl(d.results)[call_id]
        local ack=tbl(d.acks)[call_id]
        local agent_id=(result and result.agent_id) or (ack and ack.agent_id)
        local child=agent_id and side[parent] and side[parent][agent_id]
        local child_data=child and child.agent_data or {}
        local last=math.max(call.time,ack and ack.time or 0,result and result.time or 0,child_data.last or 0)
        if call.time<=now+60 and last>=cutoff then
          local a={id=call_id,name=call.name,requested_model=call.requested_model,project=d.project,
            started=call.time,last=last,linked_call=true,background=call.background or ack~=nil}
          if result then
            a.finished=math.max(call.time,result.time);a.final_status=result.status
            a.reported_tokens=result.tokens;a.tools=result.tools;a.duration_ms=result.duration_ms
          end
          if child then
            consumed[child]=true
            a.observed_tokens,a.requests,a.model=totals(child,now,tick)
            a.model=a.model or child_data.model
          end
          if not filter or filter(a.project or child_data.project) then out.runs[#out.runs+1]=a end
        end
        if tick then tick() end
      end
    end
  end
  -- Unlinked agent logs are shown separately; never guess identity from timestamps or names.
  for path,file in pairs(files) do
    local _,id=M.file_identity(path)
    local d=file.agent_data or {}
    if id and not consumed[file] and d.last and d.last>=cutoff and d.last<=now+60 and (not filter or filter(d.project)) then
      local tokens,requests,model=totals(file,now,tick)
      out.runs[#out.runs+1]={id=id,name="Unlinked agent",project=d.project,started=d.first or d.last,
        last=d.last,observed_tokens=tokens,requests=requests,model=model or d.model,linked_call=false}
    end
    if tick then tick() end
  end
  table.sort(out.runs,function(a,b)
    if a.last==b.last then return a.id<b.id end
    return a.last>b.last
  end)
  return out
end
return M
