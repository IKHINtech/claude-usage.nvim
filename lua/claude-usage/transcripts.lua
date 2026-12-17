local M = {}
local usage = require("claude-usage.usage")
local analytics = require("claude-usage.analytics")
local agents = require("claude-usage.agents")
local uv = vim.uv
local stream=require("claude-usage.line_stream")
local CHUNK=65536
-- Cache parsed records and byte offsets for the lifetime of this Nvim process.
function M.new(root,opts)
  opts=opts or {}
  return {root=root.."/projects",files={},errors=0,scanned=0,max_line_bytes=opts.max_line_bytes or 8*1024*1024}
end
local function parse(file, line, fallback, cutoff, monitor_agents)
  file.line = file.line + 1
  if not line then return end
  if line=="" or line:match("^%s*$") then return end
  local ok, row = pcall(vim.json.decode, line)
  if not ok or type(row)~="table" then file.invalid=file.invalid+1;return end
  local timestamp=type(row)=="table" and usage.timestamp(row.timestamp)
  if monitor_agents and timestamp and timestamp>=cutoff then agents.observe(file.agent_data,row,timestamp) end
  local r = usage.record(row)
  if r and r.time >= cutoff then
    if not r.project then r.project=fallback;r.project_inferred=true end
    usage.merge(file.records, r, "line:" .. file.line)
  end
end
local function stamp(stat)
  return stat.mtime.sec..":"..stat.mtime.nsec
end
local function compatible(before,after)
  return after and after.type=="file" and before.ino==after.ino and before.dev==after.dev
    and after.size>=before.size and (after.size>before.size or stamp(before)==stamp(after))
end
local function scan_file(state,path,stat,cutoff,monitor_agents)
  local old=state.files[path]
  local signature=stamp(stat)
  if old and old.offset==stat.size and old.stamp==signature and old.ino==stat.ino and old.dev==stat.dev then return end
  local file=old
  if not file or stat.size<=file.offset or file.ino~=stat.ino or file.dev~=stat.dev then
    file={offset=0,framing=stream.new(state.max_line_bytes),records={},line=0,ino=stat.ino,dev=stat.dev,
      agent_data=agents.new_file(),invalid=0,oversized=0}
  end
  local function failed()
    -- Discard potentially mixed old/new records. Retry next refresh from zero.
    state.files[path]=nil;state.errors=state.errors+1
  end
  local fallback=path:sub(#state.root+2):match("^([^/]+)") or "(unknown project)"
  while file.offset<stat.size do
    if not compatible(stat,uv.fs_lstat(path)) then failed();return end
    local fd=io.open(path,"rb")
    if not fd then failed();return end
    if not fd:seek("set",file.offset) then fd:close();failed();return end
    local chunk=fd:read(math.min(stat.size-file.offset,CHUNK))
    fd:close()
    if not chunk or #chunk==0 then failed();return end
    -- No file descriptor is kept across any coroutine yield.
    file.offset=file.offset+#chunk
    file.oversized=file.oversized+stream.feed(file.framing,chunk,function(line)
      local ok=pcall(parse,file,line,fallback,cutoff,monitor_agents)
      if not ok then file.invalid=file.invalid+1 end
    end)
    coroutine.yield()
  end
  if not compatible(stat,uv.fs_lstat(path)) then failed();return end
  file.stamp=signature
  state.files[path]=file
end
function M.scan(state, pricing_opts, agent_opts, filter)
  state.errors,state.scanned,state.invalid,state.oversized=0,0,0,0
  local root_stat=uv.fs_stat(state.root)
  state.root_available=root_stat and root_stat.type=="directory" or false
  local seen, dirs = {}, { state.root }
  -- Nine rolling days of files/records cover seven local calendar days, including DST.
  local now=os.time()
  local cutoff = now - 9*86400
  while #dirs > 0 do
    local dir = table.remove(dirs)
    local req = uv.fs_scandir(dir)
    if req then
      while true do
        local name, kind = uv.fs_scandir_next(req)
        if not name then break end
        local path = dir .. "/" .. name
        if kind == "directory" then dirs[#dirs+1] = path
        elseif kind == "file" and name:match("%.jsonl$") then
          local stat = uv.fs_lstat(path)
          if stat and stat.type=="file" and stat.mtime.sec >= cutoff then
            seen[path] = true
            state.scanned = state.scanned+1
            scan_file(state, path, stat, cutoff, not agent_opts or agent_opts.enabled~=false)
          end
        end
        coroutine.yield()
      end
    elseif dir ~= state.root or uv.fs_stat(dir) then state.errors = state.errors+1 end
    coroutine.yield()
  end
  for path, file in pairs(state.files) do
    if not seen[path] then state.files[path] = nil
    else
      for key, row in pairs(file.records) do
        if row.time < cutoff then file.records[key]=nil end
      end
      agents.prune(file.agent_data,cutoff)
      state.invalid=state.invalid+file.invalid
      state.oversized=state.oversized+file.oversized
    end
  end
  local n=0
  local function tick() n=n+1;if n%250==0 then coroutine.yield() end end
  local account=analytics.build(state.files,now,pricing_opts,tick)
  local account_agents=agents.build(state.files,now,agent_opts,tick)
  local scoped=filter and analytics.build(state.files,now,pricing_opts,tick,filter) or account
  local scoped_agents=filter and agents.build(state.files,now,agent_opts,tick,filter) or account_agents
  return {analytics=scoped,agents=scoped_agents,account_analytics=account,account_agents=account_agents,
    diagnostics={root_available=state.root_available,errors=state.errors,invalid=state.invalid,oversized=state.oversized,files=state.scanned}}
end
return M
