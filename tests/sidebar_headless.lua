-- Real Neovim splits; no Claude process or Explorer plugin required for this fixture.
vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.o.columns=120;vim.o.lines=48
local api=vim.api
local tmp=vim.fn.tempname()
vim.fn.mkdir(tmp.."/projects","p")
local core=require("claude-usage")
core.setup({config_dir=tmp,cache_dir=tmp.."/cache",refresh_interval=3600,
  dashboard={style="integrated",integrated_height=14,compact="auto"}})
vim.cmd("runtime plugin/claude-usage.lua")
local dashboard=require("claude-usage.dashboard")
local editor=api.nvim_get_current_win()
-- No anchor: fall back to native side split, not a float.
vim.cmd("ClaudeUsageIntegrated")
local fallback=api.nvim_get_current_win()
assert(api.nvim_win_get_config(fallback).relative=="")
assert(api.nvim_win_get_width(fallback)<vim.o.columns)
dashboard.close()
-- Native file tree fixture: integration uses the tree's column, never the editor.
vim.cmd("topleft 36vnew")
local tree=api.nvim_get_current_win()
vim.bo.filetype="neo-tree"
vim.wo.winfixwidth=true
local before=api.nvim_win_get_width(tree)
api.nvim_set_current_win(editor)
vim.cmd("ClaudeUsageIntegrated")
local panel=api.nvim_get_current_win()
assert(panel~=tree and panel~=editor)
assert(api.nvim_win_get_config(panel).relative=="")
local tp,pp=api.nvim_win_get_position(tree),api.nvim_win_get_position(panel)
assert(pp[2]==tp[2] and pp[1]>tp[1],"dashboard must be below explorer")
assert(api.nvim_win_get_width(panel)==before and api.nvim_win_get_width(tree)==before)
assert(api.nvim_win_get_height(panel)==14)
local lines=table.concat(api.nvim_buf_get_lines(0,0,-1,false),"\n")
assert(lines:find("Menu [m/Enter]",1,true) and lines:find("5h",1,true))
assert(not lines:find("Cache creation",1,true))
-- Menu dispatch without requiring a UI frontend.
local original=vim.ui.select
vim.ui.select=function(items,_,cb) cb(items[9]) end
vim.cmd("ClaudeUsageMenu")
vim.ui.select=original
assert(api.nvim_get_current_win()==panel)
assert(table.concat(api.nvim_buf_get_lines(0,0,-1,false),"\n"):find("ORBIT ROOM",1,true))
api.nvim_win_close(tree,true)
assert(vim.wait(1000,function()return not dashboard.is_open()end,10))
assert(api.nvim_win_is_valid(editor))
-- Fake a real Snacks split layout root and ensure generic pickers remain ignored.
api.nvim_set_current_win(editor)
vim.cmd("topleft 32vnew")
local snacks_root=api.nvim_get_current_win()
vim.bo.filetype="snacks_layout_box"
_G.Snacks={picker={get=function(opts)
  assert(opts.source=="explorer")
  return {{layout={root={win=snacks_root,opts={position="left"}}}}}
end}}
api.nvim_set_current_win(editor)
vim.cmd("ClaudeUsageIntegrated")
panel=api.nvim_get_current_win()
assert(api.nvim_win_get_position(panel)[2]==api.nvim_win_get_position(snacks_root)[2])
assert(api.nvim_win_get_position(panel)[1]>api.nvim_win_get_position(snacks_root)[1])
dashboard.close()
_G.Snacks=nil
api.nvim_win_close(snacks_root,true)
-- Real local preferences round-trip, isolated from the user's nvim cache.
local store=require("claude-usage.layout_store")
local pref=tmp.."/layout.json"
assert(store.save({schema=1,mode="sidebar",sizes={sidebar={width=31}}},pref))
assert(store.load(pref).sizes.sidebar.width==31)
vim.fn.writefile({"broken"},pref)
assert(store.load(pref).mode==nil)
-- Auto-open on a real test executable named claude; no network or credentials.
core.setup({config_dir=tmp,cache_dir=tmp.."/cache",refresh_interval=3600,
  dashboard={style="sidebar",auto_open=true}})
local executable=tmp.."/claude"
vim.fn.writefile({"#!/bin/sh","sleep 10"},executable)
vim.fn.setfperm(executable,"rwx------")
vim.cmd("enew")
local termbuf=api.nvim_get_current_buf()
local termwin=api.nvim_get_current_win()
local job=vim.fn.termopen({executable})
assert(job>0)
assert(vim.wait(2000,function()return dashboard.is_open()end,10),"auto-open did not detect Claude terminal")
assert(api.nvim_get_current_win()==termwin,"auto-open must not steal focus")
dashboard.close()
api.nvim_exec_autocmds("BufEnter",{buffer=termbuf})
vim.wait(100,function()return false end,10)
assert(not dashboard.is_open(),"manual close must be respected")
vim.fn.jobstop(job)
dashboard.configure_auto(false)
core.stop()
vim.fn.delete(tmp,"rf")
print("PASS integrated sidebar, fallback, explorer closure, menu, Snacks root and terminal auto-open")
