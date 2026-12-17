local M={}
function M.normalize(path)
  assert(type(path)=="string" and path~="","expected non-empty path")
  local p=vim.fn.fnamemodify(vim.fn.expand(path),":p"):gsub("\\","/")
  -- Resolve existing ancestor symlinks even when the leaf does not yet exist.
  local suffix={}
  local cursor=p:gsub("/+$","")
  if cursor=="" then cursor="/" end
  if cursor:match("^%a:$") then cursor=cursor.."/" end
  while true do
    local real=vim.uv.fs_realpath(cursor)
    if real then
      p=real:gsub("\\","/"):gsub("/+$","")
      for i=#suffix,1,-1 do p=p.."/"..suffix[i] end
      if p=="" then p="/" end
      if p:match("^%a:$") then p=p.."/" end
      break
    end
    local parent,leaf=cursor:match("^(.*)/([^/]+)$")
    if not parent or not leaf or parent==cursor then break end
    suffix[#suffix+1]=leaf
    if parent=="" then parent="/" end
    if parent:match("^%a:$") then parent=parent.."/" end
    cursor=parent
  end
  p=p:gsub("/+$","")
  if p=="" then p="/" end
  if p:match("^%a:$") then p=p.."/" end
  if vim.fn.has("win32")==1 then p=p:lower() end
  return p
end
function M.contains(root,path)
  if type(root)~="string" or type(path)~="string" then return false end
  if root==path then return true end
  local prefix=root:sub(-1)=="/" and root or root.."/"
  return path:sub(1,#prefix)==prefix
end
local function overlap(a,b)return M.contains(a,b) or M.contains(b,a) end
function M.build(cfg)
  local input=cfg.profiles
  assert(type(input)=="table","profiles must be a table")
  local explicit=next(input)~=nil
  if not explicit then input={default={config_dir=cfg.config_dir or vim.env.CLAUDE_CONFIG_DIR or "~/.claude",cache_dir=cfg.cache_dir}} end
  local all,names={},{}
  for name,entry in pairs(input) do
    assert(type(name)=="string" and name:match("^[%w_-]+$") and #name<=40,"invalid profile name")
    assert(type(entry)=="table","invalid profile "..name)
    local dir=entry.config_dir
    if not explicit and dir=="" then dir="~/.claude" end
    assert(type(dir)=="string" and dir~="","profile "..name.." requires config_dir")
    dir=M.normalize(dir)
    local cache=M.normalize(entry.cache_dir or (vim.fn.stdpath("cache").."/claude-usage/"..vim.fn.sha256(dir):sub(1,16)))
    local p={name=name,config_dir=dir,cache_dir=cache,identity=vim.fn.sha256(dir),strict=explicit,workspaces={}}
    assert(type(entry.workspaces or {})=="table","invalid workspaces for "..name)
    for key,path in pairs(entry.workspaces or {}) do
      assert(type(key)=="string" and key~="all" and key~="cwd" and key:match("^[%w_-]+$"),"invalid workspace name")
      p.workspaces[key]=M.normalize(path)
    end
    for other,q in pairs(all) do
      assert(not overlap(dir,q.config_dir),"profiles "..name.." and "..other.." have overlapping config directories")
      assert(not overlap(cache,q.cache_dir),"profiles "..name.." and "..other.." have overlapping caches")
      assert(not overlap(dir,q.cache_dir) and not overlap(cache,q.config_dir),"profile directory/cache conflict")
    end
    assert(cache~=dir and not overlap(cache,dir.."/projects"),"profile cache must not overlap transcript directories")
    all[name]=p;names[#names+1]=name
  end
  table.sort(names)
  local selected=cfg.active_profile or (explicit and names[1] or "default")
  assert(all[selected],"active_profile not found: "..tostring(selected))
  return all,names,selected
end
function M.resolve_workspace(profile,value,cwd)
  value=value or "all"
  assert(type(value)=="string" and value~="","invalid workspace")
  if value=="all" then return {mode="all",label="all"} end
  if value=="cwd" then return {mode="cwd",label="cwd",root=M.normalize(cwd)} end
  if profile.workspaces[value] then return {mode="named",label=value,root=profile.workspaces[value]} end
  return {mode="path",label=value,root=M.normalize(value)}
end
-- Filter only explicit cwd/project paths; encoded fallback project keys are not a path.
function M.filter(scope)
  if not scope.root then return nil end
  local memo={}
  return function(path,inferred)
    if inferred or type(path)~="string" or not (path:match("^/") or path:match("^%a:[/\\]") or path:match("^\\\\")) then return false end
    if memo[path]==nil then memo[path]=M.contains(scope.root,M.normalize(path)) end
    return memo[path]
  end
end
return M
