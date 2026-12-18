-- Standalone contract test with a minimal fake Neovim API; the real API is tested separately by headless.lua.
package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local buffers,windows,events,timers={},{},{},{}
local seq=0
local function id()seq=seq+1;return seq end
local function opts()return setmetatable({},{__index=function(t,k)local v={};rawset(t,k,v);return v end}) end
local api={}
function api.nvim_create_namespace()return id() end
function api.nvim_set_hl() end
function api.nvim_create_buf()local k=id();buffers[k]={};return k end
function api.nvim_buf_is_valid(b)return buffers[b]~=nil end
function api.nvim_win_is_valid(w)return windows[w]~=nil end
function api.nvim_open_win(b,_,conf)local k=id();windows[k]={buf=b,conf=conf};return k end
function api.nvim_win_get_tabpage()return 1 end
function api.nvim_get_current_tabpage()return 1 end
function api.nvim_win_get_width(w)return windows[w].conf.width end
function api.nvim_win_get_height(w)return windows[w].conf.height or 40 end
function api.nvim_win_call(_,cb)return cb() end
function api.nvim_buf_set_lines(b,_,_,_,lines)buffers[b]=lines end
function api.nvim_buf_clear_namespace()end
function api.nvim_buf_add_highlight()end
function api.nvim_set_current_win()end
function api.nvim_create_augroup()return id() end
function api.nvim_del_augroup_by_id(g)events[g]=nil end
function api.nvim_create_autocmd(event,opt)
  events[opt.group]=events[opt.group] or {}
  events[opt.group][type(event)=="string" and event or event[1]]=opt
end
function api.nvim_win_close(w)
  local b=windows[w].buf;windows[w]=nil;buffers[b]=nil
  for _,group in pairs(events) do
    if group.WinClosed and group.WinClosed.pattern==tostring(w) then
      group.WinClosed.callback();break
    end
  end
end
_G.vim={api=api,bo=opts(),wo=opts(),o={columns=100,lines=40,cmdheight=1},
  fn={strdisplaywidth=function()return 1 end,winsaveview=function()return {lnum=1,topline=1} end,winrestview=function()end},
  uv={new_timer=function()
    local timer={start=function(self,_,_,cb)self.cb=cb end,stop=function(self)self.stopped=true end,
      close=function(self)self.closed=true end};timers[#timers+1]=timer;return timer
  end},schedule_wrap=function(f)return f end,
  keymap={set=function()end},deep_equal=function()return false end,
  notify=function(message)error(message)end,log={levels={ERROR=4,WARN=3,INFO=2}}}
local settings={style="float",width=52,height=29,sidebar_width=40,side="right",border="rounded",unicode=false,stale_after=900}
local refreshes=0
package.loaded["claude-usage"]={dashboard_options=function()return settings end,
  get=function()return {limits={},totals={}} end,refresh=function()refreshes=refreshes+1 end}
local d=require("claude-usage.dashboard")
local float=d.open()
assert(d.is_open() and windows[float].conf.relative=="editor")
assert(#buffers[windows[float].buf]>4 and refreshes==1)
assert(d.open()==float and #timers==1)
assert(d.open("float",settings,"room")==float and #timers==1)
assert(buffers[windows[float].buf][1]:find("ORBIT ROOM",1,true))
timers[1].cb()
local side=d.open("sidebar")
assert(not windows[float] and timers[1].stopped and timers[1].closed)
assert(windows[side].conf.split=="right" and #timers==2)
assert(d.toggle() and not d.is_open() and timers[2].closed)
local reopened=d.open("float")
api.nvim_win_close(reopened)
assert(not d.is_open() and timers[3].closed)
-- A queued timer callback after closure is harmless.
timers[3].cb()
assert(d.close())
print("PASS dashboard mocked lifecycle: open, reuse, switch, toggle, external close, timer cleanup")
