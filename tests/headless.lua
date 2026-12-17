-- Run with: nvim --headless -u NONE -l tests/headless.lua
vim.opt.runtimepath:prepend(vim.fn.getcwd())
local dir=vim.fn.tempname()
local projects=dir.."/projects/demo"
local cache=dir.."/cache"
vim.fn.mkdir(projects,"p")
vim.fn.mkdir(cache,"p")
local stamp=os.date("!%Y-%m-%dT%H:%M:%SZ")
local function record(id,out)
  return vim.json.encode({timestamp=stamp,requestId="r",message={id=id,usage={input_tokens=10,output_tokens=out}}})
end
local function append(path, line)
  local fd=assert(io.open(path,"ab"));fd:write(line.."\n");fd:close()
end
local session=projects.."/test.jsonl"
append(session,record("one",2))
append(session,record("one",4))
append(session,vim.json.encode({type="assistant",timestamp=stamp,message={stop_reason="tool_use",content={
  {type="tool_use",name="Agent",id="test-agent",input={subagent_type="reviewer"}}
}}}))
append(session,vim.json.encode({type="user",timestamp=stamp,message={content={
  {type="tool_result",tool_use_id="test-agent",content="<usage>subagent_tokens: 42</usage>"}
}}}))

local snapshot={schema=1,updated_at=os.time(),workspace=vim.fn.getcwd(),
  five_hour={used_percentage=42,resets_at=os.time()+3600},
  seven_day={used_percentage=68,resets_at=os.time()+3600},
  context={used_percentage=31}}
vim.fn.writefile({vim.json.encode(snapshot)},cache.."/abcdef.json")
local mod=require("claude-usage")
mod.setup({config_dir=dir,cache_dir=cache,refresh_interval=3600})
assert(vim.wait(10000,function() return mod.get().updated_at~=nil and not mod.get().running end,20))
local data=mod.get()
assert(data.totals.requests==1 and data.totals.total==14,vim.inspect(data))
assert(data.analytics.week.total==14 and #data.analytics.days==7 and #data.analytics.hours==24)
assert(#data.agents.runs==1 and data.agents.runs[1].reported_tokens==42)
assert(mod.statusline():find("5h 42%%"))
assert(mod.statusline():find("CTX 31%%"))
append(session,record("two",3))
mod.refresh()
assert(vim.wait(10000,function() return not mod.get().running end,20))
assert(mod.get().totals.requests==2 and mod.get().totals.total==27)
-- Verify missing/expired limits don't report zero.
snapshot.five_hour.resets_at=os.time()-1
vim.fn.writefile({vim.json.encode(snapshot)},cache.."/abcdef.json")
mod.refresh()
assert(mod.statusline():find("5h %-%-"))
assert(vim.wait(10000,function() return not mod.get().running end,20))
-- Native Neovim window integration: source plugin commands and exercise both modes.
vim.cmd("runtime plugin/claude-usage.lua")
local dashboard=require("claude-usage.dashboard")
vim.o.columns=100
vim.o.lines=40
vim.cmd("ClaudeUsageFloat")
assert(dashboard.is_open())
local floating=vim.api.nvim_get_current_win()
local buf=vim.api.nvim_win_get_buf(floating)
assert(vim.api.nvim_win_get_config(floating).relative=="editor")
assert(vim.bo[buf].buftype=="nofile" and not vim.bo[buf].modifiable)
local lines=table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n")
assert(lines:find("Weekly / 7d  68%%"))
assert(lines:find("CTRL")==nil)
vim.cmd("ClaudeUsageAnalytics")
local analytics_lines=table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n")
assert(analytics_lines:find("CLAUDE ANALYTICS / WEEKLY",1,true))
vim.cmd("ClaudeUsageAgents")
local crew_lines=table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n")
assert(crew_lines:find("CLAUDE CREW / LOCAL",1,true))
assert(crew_lines:find("COMPLETED",1,true))
vim.cmd("ClaudeUsageForecast")
local forecast_lines=table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n")
assert(forecast_lines:find("CLAUDE FORECAST",1,true))
assert(mod.get().monitoring.daily_tokens==27)
vim.cmd("ClaudeUsageRoom")
assert(table.concat(vim.api.nvim_buf_get_lines(buf,0,-1,false),"\n"):find("ORBIT ROOM",1,true))
assert(mod.get().progression.xp==15)
assert(mod.diagnostics().projects and not mod.diagnostics().partial)
assert(vim.fn.filereadable(cache.."/room-progress.json")==1)

vim.cmd("ClaudeUsageSidebar")
assert(not vim.api.nvim_win_is_valid(floating))
local sidebar=vim.api.nvim_get_current_win()
assert(vim.api.nvim_win_get_config(sidebar).relative=="")
assert(vim.wo[sidebar].winfixwidth)
vim.cmd("ClaudeUsageToggle")
assert(not dashboard.is_open())
vim.cmd("ClaudeUsageFloat")
assert(dashboard.is_open())
vim.api.nvim_win_close(vim.api.nvim_get_current_win(),true)
assert(not dashboard.is_open())
vim.cmd("ClaudeUsageFloat")
vim.cmd("ClaudeUsageClose")
assert(not dashboard.is_open())
-- Profile-specific integration using isolated temporary directories and tagged snapshots.
local work=dir.."/work"
local workcache=dir.."/workcache"
-- Existing legacy directory is a parent of work; use sibling profile directories instead.
local personal=dir.."/personal"
local personalcache=dir.."/personalcache"
vim.fn.mkdir(work.."/projects/demo","p")
vim.fn.mkdir(personal.."/projects/demo","p")
vim.fn.mkdir(workcache,"p");vim.fn.mkdir(personalcache,"p")
append(personal.."/projects/demo/p.jsonl",record("personal",2))
append(work.."/projects/demo/w.jsonl",record("work",5))
mod.setup({profiles={personal={config_dir=personal,cache_dir=personalcache},work={config_dir=work,cache_dir=workcache}},active_profile="personal",refresh_interval=3600})
assert(vim.wait(10000,function() return mod.get().updated_at~=nil and not mod.get().running end,20))
assert(mod.get().profile=="personal" and mod.get().totals.total==12)
mod.switch_profile("work")
assert(vim.wait(10000,function() return mod.get().updated_at~=nil and not mod.get().running end,20))
assert(mod.get().profile=="work" and mod.get().totals.total==15)
vim.cmd("ClaudeUsageAccounts")
local profile_lines=table.concat(vim.api.nvim_buf_get_lines(vim.api.nvim_get_current_buf(),0,-1,false),"\n")
assert(profile_lines:find("work (selected)",1,true))
vim.cmd("ClaudeUsageClose")
vim.cmd("ClaudeUsageClose")
local work_file=work.."/projects/demo/w.jsonl"
append(work_file,"{broken")
mod.refresh()
assert(vim.wait(10000,function() return not mod.get().running end,20))
assert(mod.get().partial and mod.get().diagnostics.invalid==1)
-- Verify public snapshots do not expose mutable internal state.
local copy=mod.get();copy.totals.total=999
assert(mod.get().totals.total==15)
mod.stop()
vim.fn.delete(dir,"rf")
print("PASS Neovim headless integration")
