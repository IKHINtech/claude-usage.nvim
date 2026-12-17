-- Forecast only from distinct, fresh quota observations within one reset window.
local M={}
local function finite(n)return type(n)=="number" and n>=0 and n<math.huge end
function M.new() return {samples={}} end
local keys={"five_hour","seven_day"}
local function usable(m,now,stale)
  return type(m)=="table" and finite(m.used_percentage) and m.used_percentage<=100
    and finite(m.updated_at) and m.updated_at<=now+60 and now-m.updated_at<=stale
    and finite(m.resets_at) and m.resets_at>now
end
function M.observe(history,limits,now,opts)
  if opts.enabled==false then return end
  for _,key in ipairs(keys) do
    local m=limits[key]
    if usable(m,now,opts.stale_after) then
      local series=history.samples[key]
      local old=series and series.points[#series.points]
      if (not series or series.reset~=m.resets_at) and (not old or m.updated_at>old.t) then
        series={reset=m.resets_at,points={}};history.samples[key]=series
      end
      local p=series.points
      local last=p[#p]
      if series.reset==m.resets_at and (not last or m.updated_at>last.t) then
        -- Gaps or decreases are not burn: discard the earlier trend.
        if last and (m.updated_at-last.t>opts.max_gap_seconds or m.used_percentage<last.pct) then
          p={};series.points=p
        end
        p[#p+1]={t=m.updated_at,pct=m.used_percentage}
        local cutoff=m.updated_at-opts.lookback_seconds
        while #p>1 and (p[1].t<cutoff or #p>512) do table.remove(p,1) end
      end
    end
  end
end
function M.predict(history,key,m,now,opts)
  if opts.enabled==false then return {status="disabled"} end
  if not usable(m,now,opts.stale_after) then return {status="unavailable"} end
  if m.used_percentage>=100 then return {status="at_limit",pct=m.used_percentage,reset=m.resets_at} end
  local series=history.samples[key]
  if not series or series.reset~=m.resets_at then return {status="insufficient",pct=m.used_percentage,reset=m.resets_at} end
  local p=series.points
  local last=p[#p]
  if not last or last.t~=m.updated_at or last.pct~=m.used_percentage then
    return {status="insufficient",pct=m.used_percentage,reset=m.resets_at}
  end
  local first=p[1]
  local span=last.t-first.t
  local delta=last.pct-first.pct
  local out={status="insufficient",samples=#p,span=span,pct=last.pct,reset=series.reset,observed_at=last.t}
  if #p<opts.min_samples or span<opts.min_span_seconds then return out end
  if delta<opts.min_delta_pp then out.status="steady";return out end
  local per_second=delta/span
  local eta=last.t+(100-last.pct)/per_second
  out.rate_per_hour=per_second*3600
  out.eta=eta
  if eta<=now then out.status="projection_elapsed"
  elseif eta<series.reset then out.status="before_reset"
  else out.status="after_reset" end
  return out
end
function M.snapshot(history,limits,now,opts)
  local out={}
  for _,key in ipairs(keys) do out[key]=M.predict(history,key,limits[key],now,opts) end
  return out
end
return M
