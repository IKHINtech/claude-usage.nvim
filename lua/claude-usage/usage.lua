-- Independent implementation of transcript usage aggregation.
local M = {}
local fields = { input = "input_tokens", output = "output_tokens",
  cache_creation = "cache_creation_input_tokens", cache_read = "cache_read_input_tokens" }
function M.zero()
  return { input = 0, output = 0, cache_creation = 0, cache_read = 0, total = 0, requests = 0 }
end
local function positive(v)
  return type(v) == "number" and v >= 0 and v <= 1e12 and v == math.floor(v) and v or 0
end
function M.timestamp(stamp)
  if type(stamp)~="string" then return end
  -- Claude transcripts usually use UTC ISO timestamps. Convert to local day.
  local y, mo, d, h, mi, s, tail = stamp:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d):(%d%d)(.*)$")
  if not y then return end
  y, mo, d, h, mi, s = tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi), tonumber(s)
  if y<1970 or y>9999 or mo<1 or mo>12 or d<1 or h>23 or mi>59 or s>59 then return end
  local leap=y%4==0 and (y%100~=0 or y%400==0)
  local lengths={31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31}
  if d>lengths[mo] then return end
  local zone=tail:gsub("^%.%d+","")
  local sign,oh,om=zone:match("^([+-])(%d%d):(%d%d)$")
  if zone~="Z" and not sign then return end
  if sign and (tonumber(oh)>23 or tonumber(om)>59) then return end
  -- Gregorian calendar to Unix epoch, independent of the host timezone/DST.
  local adjusted = y - (mo <= 2 and 1 or 0)
  local era = math.floor(adjusted / 400)
  local yoe = adjusted - era * 400
  local mp = mo + (mo > 2 and -3 or 9)
  local doy = math.floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  local day = (era * 146097 + doe - 719468)*86400 + h*3600 + mi*60 + s
  if sign then day = day - (tonumber(oh)*3600+tonumber(om)*60)*(sign=="+" and 1 or -1) end
  return day
end
function M.record(row)
  if type(row) ~= "table" then return end
  local msg = type(row.message) == "table" and row.message or {}
  local u = msg.usage or row.usage
  if type(u) ~= "table" then return end
  local day=M.timestamp(row.timestamp)
  if not day then return end
  local r = { time = day }
  if type(msg.model)=="string" and msg.model~="" then r.model=msg.model end
  if type(row.cwd)=="string" and row.cwd~="" then r.project=row.cwd end
  local detail=type(u.cache_creation)=="table" and u.cache_creation or {}
  r.cache_5m=positive(detail.ephemeral_5m_input_tokens)
  r.cache_1h=positive(detail.ephemeral_1h_input_tokens)
  for k, source in pairs(fields) do r[k] = positive(u[source]) end
  if u.cache_creation_input_tokens==nil then r.cache_creation=r.cache_5m+r.cache_1h end
  if type(msg.id) == "string" and msg.id ~= "" then
    r.key = msg.id .. ":" .. (type(row.requestId) == "string" and row.requestId or "")
  end
  return r
end
function M.merge(records, r, fallback)
  local key = r.key or fallback
  local old = records[key]
  if not old then records[key] = r; return end
  old.time = math.min(old.time, r.time)
  for k in pairs(fields) do old[k] = math.max(old[k], r[k]) end
  for _,k in ipairs({"cache_5m","cache_1h"}) do old[k]=math.max(old[k] or 0,r[k] or 0) end
  if r.model and (not old.model or r.model<old.model) then old.model=r.model end
  if r.project and (not old.project or (old.project_inferred and not r.project_inferred)
      or ((not old.project_inferred)==(not r.project_inferred) and r.project<old.project)) then
    old.project=r.project;old.project_inferred=r.project_inferred
  end
end
function M.collect(files, tick)
  local records = {}
  for path, file in pairs(files) do
    for key, r in pairs(file.records) do
      local copy = {}
      for k,v in pairs(r) do copy[k] = v end
      M.merge(records, copy, path .. ":" .. key)
      if tick then tick() end
    end
  end
  return records
end
function M.summarize(files, day)
  local records,sum=M.collect(files),M.zero()
  day=day or os.date("%Y-%m-%d")
  for _, r in pairs(records) do
    if os.date("%Y-%m-%d", r.time) == day then
      sum.requests = sum.requests + 1
      for k in pairs(fields) do sum[k] = sum[k] + r[k] end
    end
  end
  sum.total = sum.input + sum.output + sum.cache_creation + sum.cache_read
  return sum
end
return M
