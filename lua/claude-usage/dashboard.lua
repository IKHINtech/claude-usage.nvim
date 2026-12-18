local M={}
local api=vim.api
local view=require("claude-usage.dashboard_view")
local analytics_view=require("claude-usage.analytics_view")
local agents_view=require("claude-usage.agents_view")
local forecast_view=require("claude-usage.forecast_view")
local profiles_view=require("claude-usage.profiles_view")
local room_view=require("claude-usage.room_view")
local ns=api.nvim_create_namespace("claude-usage-dashboard")
local layout=require("claude-usage.layout")
local store=require("claude-usage.layout_store")
local panel
local preferences
local auto_group,auto_generation
local pages={{"Usage","usage"},{"Hourly","hourly"},{"Weekly","weekly"},{"Models","models"},{"Projects","projects"},{"Agents","agents"},{"Forecast","forecast"},{"Profiles","profiles"},{"Orbit Room","room"}}
local function core() return require("claude-usage") end
local function valid(p)
  return p and api.nvim_win_is_valid(p.win) and api.nvim_buf_is_valid(p.buf)
end
function M.highlights()
  local links={Heading="Title",Muted="Comment",Normal="DiagnosticOk",
    Warning="DiagnosticWarn",Critical="DiagnosticError"}
  for k,v in pairs(links) do api.nvim_set_hl(0,"ClaudeUsage"..k,{default=true,link=v}) end
end
local function remember(p)
  if not p.opts.remember_layout or not preferences or not valid(p) then return end
  preferences.mode=p.requested
  preferences.sizes[p.mode]={width=api.nvim_win_get_width(p.win),height=api.nvim_win_get_height(p.win)}
end
local function save(p)
  if p.opts.remember_layout and preferences then store.save(preferences) end
end
local function cleanup(p)
  if not p then return end
  if p.timer then p.timer:stop();p.timer:close();p.timer=nil end
  if p.group then pcall(api.nvim_del_augroup_by_id,p.group);p.group=nil end
  if panel==p then save(p);panel=nil end
end
local function dimensions(opts)
  local w=math.max(1,math.min(opts.width, vim.o.columns-4))
  local available=math.max(1,vim.o.lines-vim.o.cmdheight-4)
  local h=math.min(opts.height,available)
  -- No negative coordinates, even for an unusually tiny UI.
  return {relative="editor",width=w,height=h,
    row=math.max(0,math.floor((available-h)/2)),
    col=math.max(0,math.floor((vim.o.columns-w-2)/2)),
    style="minimal",border=vim.o.columns>=5 and vim.o.lines>=6 and opts.border or "none",
    title=vim.o.columns>=22 and vim.o.lines>=6 and opts.border~="none" and " Claude Usage " or nil,
    title_pos=vim.o.columns>=22 and vim.o.lines>=6 and opts.border~="none" and "center" or nil}
end
local function draw(p)
  if not valid(p) then cleanup(p);return end
  if api.nvim_win_get_tabpage(p.win)~=api.nvim_get_current_tabpage() then return end
  local w=api.nvim_win_get_width(p.win)
  local opts={width=w,now=os.time(),stale_after=p.opts.stale_after,
    unicode=p.opts.unicode and vim.fn.strdisplaywidth("━")==1 and vim.fn.strdisplaywidth("─")==1}
  local height=api.nvim_win_get_height(p.win)
  opts.compact=p.compact
  if opts.compact==nil then
    opts.compact=p.opts.compact==true or p.opts.compact=="auto" and (p.mode=="integrated" or w<=32 or height<=18)
  end
  p.render_compact=opts.compact
  local c=core()
  local data=c._view and c._view(p.page) or c.get()
  opts.agents=p.opts.agents
  opts.room=p.opts.room
  local rows=p.page=="usage" and view.render(data,opts) or p.page=="agents" and agents_view.render(data,opts) or p.page=="forecast" and forecast_view.render(data,opts) or p.page=="profiles" and profiles_view.render(data,opts) or p.page=="room" and room_view.render(data,opts) or analytics_view.render(data,opts,p.page)
  if data.partial and p.page~="usage" and p.page~="profiles" then
    table.insert(rows,2,{text=("Partial logs - see Health"):sub(1,w),group="ClaudeUsageWarning"})
  end
  table.insert(rows,2,{text=("Menu [m/Enter] | i layout"):sub(1,w),group="ClaudeUsageHeading",action="menu"})
  if p.previous and vim.deep_equal(rows,p.previous) then return end
  local lines={}
  for i,row in ipairs(rows) do lines[i]=row.text end
  local saved=api.nvim_win_call(p.win,function() return vim.fn.winsaveview() end)
  vim.bo[p.buf].modifiable=true
  local ok,err=pcall(api.nvim_buf_set_lines,p.buf,0,-1,false,lines)
  vim.bo[p.buf].modifiable=false
  if not ok then error(err) end
  api.nvim_buf_clear_namespace(p.buf,ns,0,-1)
  for i,row in ipairs(rows) do
    if row.group then
      local seg=row.segments and row.segments[1]
      api.nvim_buf_add_highlight(p.buf,ns,row.group,i-1,0,seg and seg.start or -1)
      if seg and seg.finish>seg.start then api.nvim_buf_add_highlight(p.buf,ns,seg.group,i-1,seg.start,seg.finish) end
    end
  end
  saved.lnum=math.min(saved.lnum,#lines)
  saved.topline=math.min(saved.topline,#lines)
  api.nvim_win_call(p.win,function() vim.fn.winrestview(saved) end)
  p.previous=rows
end
local function safe_draw(p)
  local ok,err=pcall(draw,p)
  if not ok and not p.draw_error then
    p.draw_error=true
    vim.notify("Claude Usage: dashboard render failed: "..tostring(err),vim.log.levels.ERROR)
  end
end
function M.close()
  local p=panel
  if not p then return true end
  if valid(p) then
    remember(p)
    local ok=pcall(api.nvim_win_close,p.win,true)
    if not ok then
      vim.notify("Cannot close the last window; open another window first.",vim.log.levels.WARN)
      return false
    end
  end
  cleanup(p)
  return true
end
function M.is_open()
  return not not valid(panel)
end
function M.toggle(mode,opts)
  if valid(panel) and (not mode or mode==panel.requested) then return M.close() end
  return M.open(mode,opts)
end
function M.has_anchor()
  local ok,win=pcall(layout.anchor)
  return ok and win or nil
end
function M.menu(opts)
  vim.ui.select(pages,{prompt="Claude Usage",format_item=function(item) return item[1] end},function(item)
    if not item then return end
    if valid(panel) and api.nvim_win_get_tabpage(panel.win)==api.nvim_get_current_tabpage() then
      M.open(panel.requested,panel.opts,item[2])
    else M.open(nil,opts,item[2]) end
  end)
end
function M.open(mode,opts,page,enter)
  opts=opts or core().dashboard_options()
  if opts.remember_layout then preferences=preferences or store.load() end
  mode=mode or (opts.remember_layout and preferences.mode) or opts.style
  if enter==nil then enter=true end
  page=page=="analytics" and "weekly" or page or "usage"
  assert(layout.valid_mode(mode),"invalid dashboard mode")
  if valid(panel) and mode==panel.requested and api.nvim_win_get_tabpage(panel.win)==api.nvim_get_current_tabpage()
      and not (mode=="integrated" and panel.mode=="sidebar" and M.has_anchor()) then
    if enter then api.nvim_set_current_win(panel.win) end;panel.page=page;panel.previous=nil;safe_draw(panel);return panel.win
  end
  if not M.close() then return end
  local requested=mode
  local anchor
  if mode=="integrated" then
    anchor=M.has_anchor()
    if not anchor then mode="sidebar" end
  end
  local size=opts.remember_layout and preferences.sizes[mode] or {}
  size=size or {}
  local effective={}
  for k,v in pairs(opts) do effective[k]=v end
  if mode=="float" then effective.width=size.width or opts.width;effective.height=size.height or opts.height
  elseif mode=="sidebar" then effective.sidebar_width=size.width or opts.sidebar_width
  else effective.integrated_height=size.height or opts.integrated_height or 16 end
  local function sidebar_config()
    return {split=opts.side,win=-1,width=math.max(1,math.min(opts.sidebar_width,math.floor(vim.o.columns/2)))}
  end
  M.highlights()
  local buf=api.nvim_create_buf(false,true)
  vim.bo[buf].bufhidden="wipe";vim.bo[buf].swapfile=false
  vim.bo[buf].buftype="nofile";vim.bo[buf].filetype="claude-usage"
  vim.bo[buf].modifiable=false
  local conf
  if mode=="float" then conf=dimensions(effective)
  elseif mode=="sidebar" then
    conf=sidebar_config()
    conf.width=math.max(1,math.min(effective.sidebar_width,math.floor(vim.o.columns/2)))
  else
    conf={split="below",win=anchor,height=layout.split_height(api.nvim_win_get_height(anchor),effective.integrated_height)}
  end
  local ok,win=pcall(api.nvim_open_win,buf,enter,conf)
  if not ok and mode=="integrated" then
    mode="sidebar";anchor=nil
    ok,win=pcall(api.nvim_open_win,buf,enter,sidebar_config())
  end
  if not ok then
    pcall(api.nvim_buf_delete,buf,{force=true})
    vim.notify("Claude Usage: could not open dashboard: "..tostring(win),vim.log.levels.ERROR)
    return
  end
  local p={buf=buf,win=win,mode=mode,requested=requested,anchor=anchor,opts=opts,effective=effective,page=page}
  panel=p
  local wo=vim.wo[win]
  wo.number=false;wo.relativenumber=false;wo.signcolumn="no";wo.foldcolumn="0"
  wo.wrap=false;wo.cursorline=false;wo.spell=false;wo.list=false
  wo.statuscolumn="";wo.colorcolumn=""
  if mode=="sidebar" or mode=="integrated" then wo.winfixwidth=true end
  if mode=="integrated" then wo.winfixheight=true end
  remember(p)
  local function map(key,fn) vim.keymap.set("n",key,fn,{buffer=buf,silent=true,nowait=true}) end
  map("q",M.close);map("<Esc>",M.close)
  map("r",function() core().refresh() end)
  map("s",function() M.open(p.mode=="float" and "sidebar" or "float",p.opts,p.page) end)
  map("i",function() M.open(p.mode=="integrated" and "sidebar" or "integrated",p.opts,p.page) end)
  map("c",function() p.compact=not p.render_compact;p.previous=nil;safe_draw(p) end)
  map("m",function() M.menu(p.opts) end)
  map("<CR>",function()
    local line=api.nvim_win_get_cursor(p.win)[1]
    if p.previous and p.previous[line] and p.previous[line].action=="menu" then M.menu(p.opts) end
  end)
  map("<LeftMouse>",function()
    local pos=vim.fn.getmousepos()
    if pos.winid~=p.win or not p.previous or not p.previous[pos.line] then return end
    pcall(api.nvim_win_set_cursor,p.win,{pos.line,0})
    if p.previous[pos.line].action=="menu" then M.menu(p.opts) end
  end)
  local function go(page_name)
    p.page=page_name;p.previous=nil
    safe_draw(p)
    pcall(api.nvim_win_set_cursor,p.win,{1,0})
  end
  map("a",function() go(p.page=="usage" and "weekly" or "usage") end)
  map("1",function() go("usage") end);map("2",function() go("hourly") end)
  map("3",function() go("weekly") end);map("4",function() go("models") end)
  map("5",function() go("projects") end)
  map("6",function() go("agents") end);map("g",function() go("agents") end)
  map("7",function() go("forecast") end);map("f",function() go("forecast") end)
  map("8",function() go("profiles") end)
  map("9",function() go("room") end)
  map("p",function() core().account() end);map("w",function() core().workspace() end)
  map("h",function() core().health() end)
  map("?",function() vim.notify("1 usage | 2 hours | 3 days | 4 models | 5 projects | 6 agents | 7 forecast | 8 profiles | 9 room | p account | w workspace | a analytics | r refresh | s float/sidebar | i integrated | c compact | m menu | q/Esc close | h health\nScroll with j/k or Ctrl-d/Ctrl-u.",vim.log.levels.INFO) end)
  p.group=api.nvim_create_augroup("ClaudeUsageDashboard",{clear=true})
  api.nvim_create_autocmd("User",{group=p.group,pattern="ClaudeUsageUpdated",callback=function() safe_draw(p) end})
  api.nvim_create_autocmd({"WinResized","TabEnter","ColorScheme","VimResized"},{group=p.group,callback=function(ev)
    if ev.event=="ColorScheme" then M.highlights() end
    if valid(p) and p.mode=="float" and ev.event=="VimResized" then
      pcall(api.nvim_win_set_config,p.win,dimensions(p.effective))
    end
    if ev.event=="WinResized" then remember(p) end
    safe_draw(p)
  end})
  api.nvim_create_autocmd("WinClosed",{group=p.group,pattern=tostring(win),callback=function() cleanup(p) end})
  if anchor then
    api.nvim_create_autocmd("WinClosed",{group=p.group,pattern=tostring(anchor),callback=function()
      vim.schedule(function() if panel==p then M.close() end end)
    end})
  end
  api.nvim_create_autocmd("BufWipeout",{group=p.group,buffer=buf,callback=function() cleanup(p) end})
  api.nvim_create_autocmd("VimLeavePre",{group=p.group,callback=function() remember(p);cleanup(p) end})
  p.timer=vim.uv.new_timer()
  p.timer:start(1000,1000,vim.schedule_wrap(function()
    if panel==p and (p.page=="usage" or p.page=="agents" or p.page=="forecast" or p.page=="room") then safe_draw(p) end
  end))
  safe_draw(p)
  core().refresh()
  return win
end
-- Auto-open only actual Claude terminal buffers, once per buffer. No focus stealing.
function M.configure_auto(enabled)
  auto_generation=(auto_generation or 0)+1
  local generation=auto_generation
  if auto_group then pcall(api.nvim_del_augroup_by_id,auto_group);auto_group=nil end
  preferences=nil
  if not enabled then return end
  local seen={}
  local function check(buf)
    if seen[buf] or not api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype~="terminal"
        or not layout.is_claude_terminal(api.nvim_buf_get_name(buf)) then return end
    local tab=api.nvim_get_current_tabpage()
    vim.schedule(function()
      if generation~=auto_generation or seen[buf] or not api.nvim_buf_is_valid(buf)
          or tab~=api.nvim_get_current_tabpage() then return end
      local visible=false
      for _,win in ipairs(api.nvim_tabpage_list_wins(tab)) do
        if api.nvim_win_get_buf(win)==buf then visible=true;break end
      end
      if not visible then return end
      seen[buf]=true
      if not M.is_open() then
        local opts=core().dashboard_options()
        M.open(layout.auto_mode(opts.style),opts,"usage",false)
      end
    end)
  end
  auto_group=api.nvim_create_augroup("ClaudeUsageAutoOpen",{clear=true})
  api.nvim_create_autocmd({"TermOpen","BufEnter"},{group=auto_group,callback=function(ev) check(ev.buf) end})
  api.nvim_create_autocmd("BufWipeout",{group=auto_group,callback=function(ev) seen[ev.buf]=nil end})
  check(api.nvim_get_current_buf())
end
return M
