package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
local layout=require("claude-usage.layout")
local store=require("claude-usage.layout_store")
assert(layout.is_claude_terminal("term:///home/test//42:/usr/bin/claude --model haiku"))
assert(layout.is_claude_terminal("term:///home/test//42:claude"))
assert(layout.is_claude_terminal("term:///home/test//42:'/path with spaces/claude'"))
assert(not layout.is_claude_terminal("term:///home/test//42:bash"))
assert(not layout.is_claude_terminal("term:///home/test//42:claude-helper"))
assert(not layout.is_claude_terminal("term:///home/claude//42:vim"))
assert(layout.split_height(30,16)==16 and layout.split_height(12,20)==6)
assert(layout.split_height(11,10)==nil)
assert(layout.auto_mode("float")=="sidebar")
local raw=store.validate({schema=1,mode="integrated",sizes={integrated={width=36,height=15},float={width=-1,height=1.2}},secret="test"})
assert(raw.mode=="integrated" and raw.sizes.integrated.height==15 and raw.secret==nil)
assert(raw.sizes.float.width==nil and raw.sizes.float.height==nil)
assert(store.validate({schema=2,mode="float"}).mode==nil)
local wins={[1]={ft="lua",height=40,relative=""},[2]={ft="snacks_picker_list",height=30,relative="win"},[3]={ft="snacks_layout_box",height=30,relative=""},[4]={ft="neo-tree",height=30,relative=""}}
_G.vim={bo=setmetatable({},{__index=function(_,id)return {filetype=wins[id].ft} end}),api={
 nvim_get_current_tabpage=function()return 1 end,
 nvim_win_is_valid=function(id)return wins[id]~=nil end,
 nvim_win_get_tabpage=function()return 1 end,
 nvim_win_get_height=function(id)return wins[id].height end,
 nvim_win_get_config=function(id)return {relative=wins[id].relative} end,
 nvim_tabpage_list_wins=function()return {1,2,3,4} end,
 nvim_win_get_buf=function(id)return id end,
}}
assert(layout.anchor()==4)
_G.Snacks={picker={get=function(filter)
 assert(filter.source=="explorer")
 return {{layout={root={win=3,opts={position="left"}}}}}
end}}
assert(layout.anchor()==3)
_G.Snacks.picker.get=function()return {{layout={root={win=2,opts={position="left"}}}}} end
assert(layout.anchor()==4)
wins[4].height=8
assert(layout.anchor()==nil)
_G.Snacks=nil
print("PASS explorer anchor selection, fallback, terminal recognition, preference validation")
