package.path="./lua/?.lua;./lua/?/init.lua;"..package.path
_G.vim={fn={expand=function(s)return s end},o={columns=120},bo={filetype="lua"}}
local local_spec=dofile("examples/lazyvim.lua")
local remote=dofile("examples/lazyvim-github.lua")
assert(remote[1][1]=="IKHINtech/claude-usage.nvim" and remote[1].dir==nil)
assert(remote[1].branch=="main" and remote[1].main=="claude-usage")
assert(remote[1].keys==nil and remote[2].optional)
assert(remote[2].dependencies[1][1]==remote[1][1] and remote[2].dependencies[1].dir==nil)
local function same(a,b)
  if type(a)~=type(b) then return false end
  if type(a)~="table" then return a==b end
  for k,v in pairs(a) do if not same(v,b[k]) then return false end end
  for k in pairs(b) do if a[k]==nil then return false end end
  return true
end
assert(same(remote[1].opts,local_spec[1].opts))
assert(same(remote[1].cmd,local_spec[1].cmd))
local opts={sections={lualine_x={"filetype"}}}
remote[2].opts(nil,opts);remote[2].opts(nil,opts)
assert(#opts.sections.lualine_x==2 and opts.sections.lualine_x[2]=="filetype")
print("PASS GitHub LazyVim spec: remote identity, option/command parity, non-destructive integration")
