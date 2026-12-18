local M = { version = "1.1.0" }
local usage = require("claude-usage.usage")
local transcripts = require("claude-usage.transcripts")
local rates = require("claude-usage.rate_limits")
local monitor = require("claude-usage.monitor")
local profiles_api=require("claude-usage.profiles")
local history_store=require("claude-usage.history_store")
local progression=require("claude-usage.progression")
local progress_store=require("claude-usage.progression_store")
local progress_by_profile,progress_days,progress_signature,progress_error
local uv = vim.uv
local defaults = { refresh_interval = 30, stale_after = 900, python = "python3",
  config_dir = nil, cache_dir = nil, scanner={max_line_bytes=8*1024*1024}, profiles={}, active_profile=nil, workspace="all", persist_forecast=true, room=progression.defaults, monitoring = monitor.defaults, agents = { enabled=true, history_hours=24, stale_after=600, session_stale_after=150, session_tool_stale_after=600, show_statusline=true }, pricing = { enabled = true, rates = {} }, dashboard = { style = "float", width = 52, height = 29, sidebar_width = 40, integrated_height = 16, compact = "auto", auto_open = false, remember_layout = false, side = "right", border = "rounded", unicode = true } }
local state = { totals = usage.zero(), limits = {}, running = false }
local cfg, scanner, timer, generation, monitoring
local profiles,names,active,scope,workspace_value,history_signature,history_error,workspace_selections
local start_scan,activate
local root = debug.getinfo(1,"S").source:sub(2):match("^(.*)[/\\]lua[/\\]claude%-usage[/\\]init%.lua$")
local function emit()
  vim.cmd("redrawstatus")
  vim.api.nvim_exec_autocmds("User", {pattern="ClaudeUsageUpdated", modeline=false})
end
local function notify_events(events)
  for _,ev in ipairs(events) do
    local level=ev.level=="error" and vim.log.levels.ERROR or ev.level=="warn" and vim.log.levels.WARN or vim.log.levels.INFO
    pcall(vim.notify,ev.message,level,{title="Claude Usage ["..(active and active.name or "default").."]"})
  end
end
function M.refresh()
  if not cfg then M.setup(); return end
  if workspace_value=="cwd" then
    local next_scope=profiles_api.resolve_workspace(active,"cwd",vim.fn.getcwd())
    if next_scope.root~=scope.root then
      M.stop()
      scope=next_scope
      start_scan()
      return
    end
  end
  state.limits = rates.read(active.cache_dir,scope.root or vim.fn.getcwd(),nil,active.identity,active.strict)
  notify_events(monitor.quotas(monitoring,state.limits,os.time(),cfg.monitoring))
  if cfg.persist_forecast and cfg.monitoring.enabled then
    local signature=history_store.signature(monitoring.history)
    if signature~=history_signature then
      local called,ok,err=pcall(history_store.save,active,monitoring.history,os.time(),cfg.monitoring)
      if called and ok then history_signature=signature;history_error=nil else history_error=tostring((not called and ok) or err or "write failed") end
    end
  end
  if state.running then emit(); return end
  state.running=true
  local this_generation=generation
  local this_scanner,filter=scanner,profiles_api.filter(scope)
  local co=coroutine.create(function() return transcripts.scan(this_scanner,cfg.pricing,cfg.agents,filter) end)
  local function step()
    if generation~=this_generation then return end
    local deadline=uv.hrtime()+8e6
    repeat
      local ok,result=coroutine.resume(co)
      if not ok then
        state.running=false;state.error="Transcript scan failed";state.partial=true;emit();return
      end
      if coroutine.status(co)=="dead" then
        state.agents=result.agents;state.analytics=result.analytics
        state.account_analytics=result.account_analytics;state.account_agents=result.account_agents
        state.totals=result.analytics.today;state.running=false;state.updated_at=os.time()
        state.error=nil;state.diagnostics=result.diagnostics
        local d=result.diagnostics
        state.partial=d and (not d.root_available or d.errors>0 or d.invalid>0 or d.oversized>0) or false
        if not state.partial then
          notify_events(monitor.scan(monitoring,state.account_analytics,state.account_agents,os.time(),cfg.monitoring))
        end
        if cfg.room.enabled then
          local now=os.time()
          progress_days=progression.observe(progress_days,state.account_analytics,state.account_agents,now)
          if cfg.room.persist and progression.signature(progress_days)~=progress_signature then
            local called,saved,merged=pcall(progress_store.save,active,progress_days,now)
            if called and saved then
              progress_days=merged;progress_signature=progression.signature(merged);progress_error=nil
            else progress_error=true end
          end
          progress_by_profile[active.name]=progress_days
        end
        emit();return
      end
    until uv.hrtime()>=deadline
    vim.defer_fn(step,10)
  end
  vim.schedule(step)
  emit()
end
function M.stop()
  generation=(generation or 0)+1
  if timer then timer:stop(); timer:close();timer=nil end
  state.running=false
end
start_scan=function()
  scanner=transcripts.new(active.config_dir,cfg.scanner)
  state={totals=usage.zero(),limits={},running=false,profile=active.name,workspace=scope.label}
  local g=generation
  timer=uv.new_timer()
  timer:start(cfg.refresh_interval*1000,cfg.refresh_interval*1000,vim.schedule_wrap(function()
    if generation==g then M.refresh() end
  end))
  M.refresh()
end
activate=function(name,value)
  local p=profiles[name]
  assert(p,"unknown profile: "..tostring(name))
  local next_scope=profiles_api.resolve_workspace(p,value,vim.fn.getcwd())
  M.stop()
  active=p;scope=next_scope;workspace_value=value or "all"
  workspace_selections[name]=workspace_value
  monitoring=monitor.new(os.time())
  if cfg.persist_forecast and cfg.monitoring.enabled then
    local ok,data=pcall(history_store.load,active,os.time(),cfg.monitoring)
    if ok then monitoring.history=data end
  end
  history_signature=history_store.signature(monitoring.history)
  history_error=nil
  progress_days=progress_by_profile[name] or {}
  progress_error=nil
  progress_signature=progression.signature(progress_days)
  if cfg.room.enabled and cfg.room.persist then
    local ok,data=pcall(progress_store.load,active,os.time())
    if ok then
      progress_signature=progression.signature(data)
      progress_days=progression.merge(progress_days,data,os.time())
    else progress_error=true end
  end
  start_scan()
end
function M.setup(opts)
  local candidate=vim.tbl_deep_extend("force",vim.deepcopy(defaults),opts or {})
  -- Replace list rather than merge indexed thresholds inherited from defaults.
  if opts and type(opts.monitoring)=="table" and type(opts.monitoring.notifications)=="table"
     and opts.monitoring.notifications.thresholds~=nil then
    candidate.monitoring.notifications.thresholds=vim.deepcopy(opts.monitoring.notifications.thresholds)
  end
  monitor.validate(candidate.monitoring)
  progression.validate_options(candidate.room)
  candidate.monitoring.stale_after=candidate.stale_after
  assert(type(candidate.persist_forecast)=="boolean","invalid persist_forecast")
  assert(type(candidate.pricing)=="table" and type(candidate.pricing.enabled)=="boolean" and type(candidate.pricing.rates)=="table","invalid pricing configuration")
  assert(type(candidate.agents)=="table" and type(candidate.agents.enabled)=="boolean" and type(candidate.agents.show_statusline)=="boolean","invalid agents configuration")
  for _,k in ipairs({"history_hours","stale_after","session_stale_after","session_tool_stale_after"}) do
    assert(type(candidate.agents[k])=="number" and candidate.agents[k]>0 and candidate.agents[k]<math.huge,"invalid agents."..k)
  end
  assert(candidate.agents.history_hours<=168,"agents.history_hours must be <=168")
  local d=candidate.dashboard
  assert(type(d)=="table","dashboard must be a table")
  assert(require("claude-usage.layout").valid_mode(d.style),"dashboard.style must be float, sidebar or integrated")
  assert(d.compact=="auto" or type(d.compact)=="boolean","dashboard.compact must be auto or boolean")
  for _,k in ipairs({"auto_open","remember_layout"}) do assert(type(d[k])=="boolean","invalid dashboard."..k) end
  assert(d.side=="left" or d.side=="right","dashboard.side must be left or right")
  for _,k in ipairs({"width","height","sidebar_width","integrated_height"}) do
    assert(type(d[k])=="number" and d[k]>=1 and d[k]<math.huge,"invalid dashboard."..k)
    d[k]=math.floor(d[k])
  end
  assert(type(d.border)=="string","dashboard.border must be a string")
  assert(type(d.unicode)=="boolean","dashboard.unicode must be a boolean")
  assert(type(candidate.refresh_interval)=="number" and candidate.refresh_interval>=5 and candidate.refresh_interval<=86400 and candidate.refresh_interval%1==0,"refresh_interval must be between 5 and 86400")
  assert(type(candidate.stale_after)=="number" and candidate.stale_after>=0 and candidate.stale_after<=604800,"stale_after must be between 0 and 604800")
  assert(type(candidate.python)=="string" and candidate.python~="","invalid python executable")
  assert(type(candidate.scanner)=="table","invalid scanner configuration")
  local cap=candidate.scanner.max_line_bytes
  assert(type(cap)=="number" and cap%1==0 and cap>=1024 and cap<=32*1024*1024,"scanner.max_line_bytes must be 1 KiB to 32 MiB")
  local next_profiles,next_names,selected=profiles_api.build(candidate)
  profiles_api.resolve_workspace(next_profiles[selected],candidate.workspace,vim.fn.getcwd())
  -- Do not tear down a working setup until every option validates.
  local old_dashboard=package.loaded["claude-usage.dashboard"]
  if old_dashboard then old_dashboard.close() end
  M.stop()
  cfg=candidate;profiles=next_profiles;names=next_names
  workspace_selections={}
  progress_by_profile={}
  activate(selected,candidate.workspace)
  if d.auto_open or old_dashboard then require("claude-usage.dashboard").configure_auto(d.auto_open) end

end
local function view_data(page)
  if not cfg then M.setup() end
  local copy={}
  for k,v in pairs(state) do copy[k]=v end
  if not page or page=="forecast" then
    copy.monitoring=monitor.snapshot(monitoring,state.limits,state.account_analytics,os.time(),cfg.monitoring)
  end
  if not page or page=="profiles" then
    copy.profiles={}
    for _,name in ipairs(names) do copy.profiles[#copy.profiles+1]={name=name,active=name==active.name} end
    copy.scope={label=scope.label,root=scope.root}
  end
  if cfg.room.enabled and (not page or page=="room") then
    copy.progression=progression.snapshot(progress_days,os.time());copy.progress_error=progress_error
  end
  return copy
end
function M.get() return vim.deepcopy(view_data()) end
-- Internal renderer contract: views are pure, never mutate engine snapshots.
function M._view(page) return view_data(page) end
function M.switch_profile(name)
  if not cfg then M.setup() end
  if not profiles[name] then vim.notify("Unknown Claude profile: "..tostring(name),vim.log.levels.WARN);return false end
  if active.name==name then return true end
  activate(name,workspace_selections[name] or "all")
  vim.notify("Monitoring profile: "..name,vim.log.levels.INFO,{title="Claude Usage"})
  return true
end
function M.account(name)
  if not cfg then M.setup() end
  if name and name~="" then return M.switch_profile(name) end
  vim.ui.select(names,{prompt="Claude monitoring profile"},function(choice)
    if choice then M.switch_profile(choice) end
  end)
end
function M.set_workspace(value)
  if not cfg then M.setup() end
  local next_scope=profiles_api.resolve_workspace(active,value,vim.fn.getcwd())
  if scope.root==next_scope.root and workspace_value==value then return true end
  M.stop()
  scope=next_scope;workspace_value=value
  workspace_selections[active.name]=value
  start_scan()
  return true
end
function M.workspace(value)
  if not cfg then M.setup() end
  if value and value~="" then return M.set_workspace(value) end
  local options={"all","cwd"}
  local named={}
  for name in pairs(active.workspaces) do named[#named+1]=name end
  table.sort(named);for _,name in ipairs(named) do options[#options+1]=name end
  local seen={}
  for _,project in ipairs(state.account_analytics and state.account_analytics.projects or {}) do
    local path=project.name
    if type(path)=="string" and (path:match("^/") or path:match("^%a:[/\\]")) and not seen[path] then
      seen[path]=true;options[#options+1]=path
    end
  end
  local this_profile=active.name
  vim.ui.select(options,{prompt="Claude workspace (quota remains account-wide)"},function(choice)
    if choice and active.name==this_profile then M.set_workspace(choice) end
  end)
end
function M.accounts() return require("claude-usage.dashboard").open(nil,M.dashboard_options(),"profiles") end
local function short(n)
  if n>=1e9 then return string.format("%.2fB",n/1e9) end
  if n>=1e6 then return string.format("%.2fM",n/1e6) end
  if n>=1e3 then return string.format("%.1fk",n/1e3) end
  return tostring(n)
end
function M.statusline()
  if not cfg then return "Claude --" end
  local l=state.limits
  local stale=cfg.stale_after
  return (active.strict and "Claude["..active.name.."]" or "Claude")..(" 5h %s | 7d %s | CTX %s | Today %s"):format(
    rates.format(l.five_hour,nil,stale),rates.format(l.seven_day,nil,stale),
    rates.format(l.context,nil,stale),state.updated_at and state.analytics and state.analytics.day==os.date("%Y-%m-%d") and (not state.diagnostics or state.diagnostics.root_available) and ((state.partial and "~" or "")..short(state.totals.total)) or "--")
end
function M.agent_statusline()
  if not cfg or not cfg.agents.enabled or not cfg.agents.show_statusline or not state.agents then return "" end
  local monitor=require("claude-usage.agents")
  local now=os.time()
  local count=0
  for _,r in ipairs(state.agents.runs) do
    if monitor.status(r,now,cfg.agents.stale_after)=="active" then count=count+1 end
  end
  local working=0
  for _,session in ipairs(state.agents.sessions) do
    if monitor.session_status(session,now,cfg.agents.session_stale_after,cfg.agents.session_tool_stale_after)=="working" then working=working+1 end
  end
  local pieces={}
  if working>0 then pieces[#pieces+1]="W~"..working end
  if count>0 then pieces[#pieces+1]="A~"..count end
  return #pieces>0 and (" | "..table.concat(pieces," ")) or ""
end
function M.native_statusline()
  return ((M.statusline()..M.agent_statusline()):gsub("%%","%%%%"))
end
function M.color()
  if not cfg then return {} end
  local l=state.limits
  local max=0
  for _,key in ipairs({"five_hour","seven_day","context"}) do
    local m=l[key]
    if m and os.time()-m.updated_at<=cfg.stale_after and (not m.resets_at or m.resets_at>os.time()) then max=math.max(max,m.used_percentage) end
  end
  return {fg=max>=80 and "#e06c75" or max>=50 and "#e5c07b" or "#98c379"}
end
function M.summary()
  if not cfg then M.setup() end
  local t,l=state.totals,state.limits
  local lines={"Claude Usage v"..M.version, M.statusline()}
  for _,k in ipairs({"five_hour","seven_day"}) do
    if l[k] and l[k].resets_at then
      lines[#lines+1]=k.." resets: "..os.date("%Y-%m-%d %H:%M:%S",l[k].resets_at)
    end
  end
  lines[#lines+1]=state.updated_at and (not state.diagnostics or state.diagnostics.root_available) and ("Requests: %d | Input: %d | Output: %d\nCache creation: %d | Cache read: %d"):format(t.requests,t.input,t.output,t.cache_creation,t.cache_read) or "Waiting for transcript scan..."
  if state.partial then lines[#lines+1]="Partial/unavailable local transcripts; see Health" end
  lines[#lines+1]="~ = stale/partial | -- = not available"
  vim.notify(table.concat(lines,"\n"),vim.log.levels.INFO,{title="Claude Usage"})
end
function M.dashboard_options()
  if not cfg then M.setup() end
  local opts=vim.deepcopy(cfg.dashboard)
  opts.stale_after=cfg.stale_after
  opts.agents=vim.deepcopy(cfg.agents)
  opts.room=vim.deepcopy(cfg.room)
  return opts
end
function M.reindex()
  if not cfg then M.setup();return end
  M.stop();start_scan()
end
function M.show() return require("claude-usage.dashboard").open(nil,M.dashboard_options()) end
function M.analytics() return require("claude-usage.dashboard").open(nil,M.dashboard_options(),"analytics") end
function M.agents() return require("claude-usage.dashboard").open(nil,M.dashboard_options(),"agents") end
function M.forecast() return require("claude-usage.dashboard").open(nil,M.dashboard_options(),"forecast") end
function M.room() return require("claude-usage.dashboard").open(nil,M.dashboard_options(),"room") end
function M.integrated() return require("claude-usage.dashboard").open("integrated",M.dashboard_options()) end
function M.menu() return require("claude-usage.dashboard").menu(M.dashboard_options()) end
function M.sidebar() return require("claude-usage.dashboard").open("sidebar",M.dashboard_options()) end
function M.float() return require("claude-usage.dashboard").open("float",M.dashboard_options()) end
function M.toggle() return require("claude-usage.dashboard").toggle(nil,M.dashboard_options()) end
function M.close() return require("claude-usage.dashboard").close() end
function M.bridge_command()
  if not cfg then M.setup() end
  assert(root,"Cannot locate plugin root")
  local script=root.."/scripts/statusline.py"
  local args={vim.fn.shellescape(cfg.python),vim.fn.shellescape(script),"--cache-dir",vim.fn.shellescape(active.cache_dir)}
  if active.strict then
    args[#args+1]="--profile-id";args[#args+1]=vim.fn.shellescape(active.identity)
    args[#args+1]="--config-dir";args[#args+1]=vim.fn.shellescape(active.config_dir)
  end
  return table.concat(args," ")
end
function M.setup_info()
  local snippet=vim.json.encode({statusLine={type="command",command=M.bridge_command()}})
  vim.notify("Merge this key into "..active.config_dir.."/settings.json (do not overwrite existing settings):\n"..snippet,vim.log.levels.INFO,{title="Claude Usage Setup"})
  return snippet
end
function M.diagnostics()
  if not cfg or not active then return {configured=false} end
  local stat=uv.fs_stat(scanner.root)
  return {configured=true,profile=active.name,workspace=scope.label,projects=stat and stat.type=="directory" or false,
    python=vim.fn.executable(cfg.python)==1,snapshots=next(state.limits)~=nil,running=state.running,
    updated_at=state.updated_at,partial=state.partial,error=state.error,errors=scanner.errors or 0,
    invalid=scanner.invalid or 0,oversized=scanner.oversized or 0,progress_error=progress_error,history_error=history_error}
end
function M.health()
  if not cfg then M.setup() end
  local lines={"Claude Usage v"..M.version, "Profile: "..active.name,"Workspace: "..scope.label,"Claude directory: "..active.config_dir,
    "Projects directory: "..(uv.fs_stat(scanner.root) and "found" or "not found"),
    "Bridge cache: "..active.cache_dir,"Forecast history: "..(cfg.persist_forecast and (history_error and "write failed: "..history_error or "enabled") or "disabled"), "Python: "..(vim.fn.executable(cfg.python)==1 and "found" or "not found"),
    "Snapshots: "..(next(state.limits) and "available" or "waiting for bridge"),
    "Room progress: "..(not cfg.room.enabled and "disabled" or progress_error and "write/load failed" or cfg.room.persist and "persistent" or "in memory"),
    "Agent observations: "..(state.agents and #state.agents.runs or 0), "Recent transcript files: "..scanner.scanned, "Scan errors: "..scanner.errors, "Malformed rows: "..(scanner.invalid or 0), "Oversized rows: "..(scanner.oversized or 0),
    "Coverage: "..(state.partial and "partial/unavailable" or state.updated_at and "observed retained logs" or "waiting"),
    "Last scan: "..(state.updated_at and os.date("%Y-%m-%d %H:%M:%S",state.updated_at) or "not completed"),
    "State: "..(state.error or (state.running and "scanning" or "idle"))}
  vim.notify(table.concat(lines,"\n"),vim.log.levels.INFO,{title="Claude Usage Health"})
end
return M
