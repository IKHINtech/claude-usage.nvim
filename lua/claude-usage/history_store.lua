-- Persist only numeric quota samples. No prompts, sessions, credentials or agent IDs.
local M={}
local function number(v,min,max)return type(v)=="number" and v>=min and v<=max and v<math.huge end
function M.validate(data,identity,now,opts)
  local out={samples={}}
  if type(data)~="table" or data.schema~=1 or data.profile~=identity or type(data.samples)~="table" then return out end
  for _,key in ipairs({"five_hour","seven_day"}) do
    local s=data.samples[key]
    if type(s)=="table" and number(s.reset,now+0.001,now+31*86400) and type(s.points)=="table" and #s.points<=512 then
      local points={}
      local prev
      local valid=true
      for _,p in ipairs(s.points) do
        if type(p)~="table" or not number(p.t,0,now+60) or not number(p.pct,0,100)
          or p.t>=s.reset or (prev and (p.t<=prev.t or p.pct<prev.pct or p.t-prev.t>opts.max_gap_seconds)) then valid=false;break end
        if p.t>=now-opts.lookback_seconds then points[#points+1]={t=p.t,pct=p.pct} end
        prev=p
      end
      if valid and #points>0 and now-points[#points].t<=opts.stale_after then
        out.samples[key]={reset=s.reset,points=points}
      end
    end
  end
  return out
end
function M.load(profile,now,opts)
  local fd=io.open(profile.cache_dir.."/forecast-history.json","rb")
  if not fd then return {samples={}} end
  local raw=fd:read(262145);fd:close()
  if not raw or #raw>262144 then return {samples={}} end
  local ok,data=pcall(vim.json.decode,raw)
  if not ok then return {samples={}} end
  return M.validate(data,profile.identity,now,opts)
end
function M.save(profile,history,now,opts)
  local safe=M.validate({schema=1,profile=profile.identity,samples=history.samples},profile.identity,now,opts)
  local payload=vim.json.encode({schema=1,profile=profile.identity,samples=safe.samples})
  local ok,err=pcall(vim.fn.mkdir,profile.cache_dir,"p",448) -- 0700
  if not ok then return false,err end
  local fd,tmp=vim.uv.fs_mkstemp(profile.cache_dir.."/.forecast-XXXXXX")
  if not fd then return false,tmp end
  local written,write_err=vim.uv.fs_write(fd,payload,0)
  vim.uv.fs_close(fd)
  if written~=#payload then vim.uv.fs_unlink(tmp);return false,write_err or "short write" end
  local moved,move_err=vim.uv.fs_rename(tmp,profile.cache_dir.."/forecast-history.json")
  if not moved then vim.uv.fs_unlink(tmp);return false,move_err end
  return true
end
-- A compact signature changes only when raw forecast observations change.
function M.signature(history)
  local parts={}
  for _,key in ipairs({"five_hour","seven_day"}) do
    local s=history.samples[key]
    if s then
      parts[#parts+1]=key..":"..tostring(s.reset)
      for _,p in ipairs(s.points) do parts[#parts+1]=tostring(p.t)..":"..tostring(p.pct) end
    end
  end
  return table.concat(parts,"|")
end
return M
