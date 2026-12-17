-- USD per million tokens, standard first-party API rates.
-- Source: https://platform.claude.com/docs/en/about-claude/pricing (2026-12-16).
local M={}
local function rate(i,o,w5,w1,r)
  return {input=i,output=o,cache_5m=w5,cache_1h=w1,cache_read=r}
end
M.defaults={
  ["claude-fable-5-2"]=rate(8,40,10,16,0.20),
  ["claude-opus-5-5"]=rate(4,20,5,8,0.20),
  ["claude-sonnet-5-5"]=rate(2,10,2.5,4,0.10),
  ["claude-sonnet-4"]=rate(3,15,3.75,6,0.30),
  ["claude-sonnet-4-5"]=rate(3,15,3.75,6,0.30),
  ["claude-sonnet-4-6"]=rate(3,15,3.75,6,0.30),
  ["claude-sonnet-5"]=rate(2,10,2.5,4,0.20),
  ["claude-opus-4"]=rate(15,75,18.75,30,1.5),
  ["claude-opus-4-1"]=rate(15,75,18.75,30,1.5),
  ["claude-opus-4-5"]=rate(5,25,6.25,10,0.5),
  ["claude-opus-4-6"]=rate(5,25,6.25,10,0.5),
  ["claude-opus-4-7"]=rate(5,25,6.25,10,0.5),
  ["claude-opus-4-8"]=rate(5,25,6.25,10,0.5),
  ["claude-opus-5"]=rate(5,25,6.25,10,0.5),
  ["claude-haiku-4-5"]=rate(1,5,1.25,2,0.10),
}
local function valid(n)return type(n)=="number" and n>=0 and n<math.huge end
function M.estimate(r,custom,enabled)
  if enabled==false or type(r.model)~="string" then return nil end
  local key=r.model:lower():gsub("%-%d%d%d%d%d%d%d%d$","")
  local p=(custom or {})[r.model] or (custom or {})[key] or M.defaults[key]
  if type(p)~="table" then return nil end
  for _,k in ipairs({"input","output","cache_5m","cache_1h","cache_read"}) do
    if not valid(p[k]) then return nil end
  end
  local created=r.cache_creation or 0
  local long=math.min(created,r.cache_1h or 0)
  local short=math.min(created-long,r.cache_5m or 0)
  local unspecified=created-long-short
  local cost=((r.input or 0)*p.input+(r.output or 0)*p.output
    +(r.cache_read or 0)*p.cache_read+(short+unspecified)*p.cache_5m+long*p.cache_1h)/1e6
  return cost,unspecified>0
end
return M
