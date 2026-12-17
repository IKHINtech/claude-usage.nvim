local M = {}
local uv = vim.uv
local function num(v) return type(v) == "number" and v >= 0 and v < math.huge end
local function metric(s, key, now)
  local m = s[key]
  if type(m) ~= "table" or not num(m.used_percentage) or m.used_percentage > 100 then return end
  if key ~= "context" and num(m.resets_at) and (m.resets_at<=now or m.resets_at>now+31*86400) then return end
  return { used_percentage = m.used_percentage, resets_at = key~="context" and num(m.resets_at) and m.resets_at or nil,
    updated_at = s.updated_at, size = num(m.size) and m.size<=1e12 and m.size or nil }
end
local function normalize(path)
  if type(path) ~= "string" or path == "" then return nil end
  local p = (uv.fs_realpath(path) or path):gsub("\\","/"):gsub("/+$","")
  if vim.fn.has("win32") == 1 then p=p:lower() end
  return p
end
local function matches(workspace, cwd)
  local a,b = normalize(workspace),normalize(cwd)
  return a and b and (a==b or b:sub(1,#a+1)==a.."/")
end
function M.read(dir, cwd, now, expected_profile, strict)
  now = now or os.time()
  local result = {}
  local scan = uv.fs_scandir(dir)
  if not scan then return result end
  local newest,source = {},{}
  while true do
    local name, kind = uv.fs_scandir_next(scan)
    if not name then break end
    if kind == "file" and name:match("^[a-f0-9]+%.json$") then
      local f = io.open(dir .. "/" .. name, "rb")
      if f then
        local data = f:read(65537); f:close()
        if data and #data <= 65536 then
          local ok,s = pcall(vim.json.decode, data)
          if ok and type(s)=="table" and s.schema==1 and num(s.updated_at)
             and s.updated_at <= now+60 and now-s.updated_at <= 7*86400
             and (not expected_profile or s.profile_id==expected_profile or (not strict and s.profile_id==nil)) then
            for _,key in ipairs({"five_hour","seven_day","context"}) do
              if (key~="context" or matches(s.workspace,cwd)) and type(s[key])=="table"
                 and (not newest[key] or s.updated_at > newest[key] or (s.updated_at==newest[key] and name>source[key])) then
                newest[key]=s.updated_at;source[key]=name
                result[key]=metric(s,key,now)
                if key=="context" then result.model=result[key] and s.model or nil end
              end
            end
          end
        end
      end
    end
  end
  return result
end
function M.format(m, now, stale_after)
  if not m then return "--" end
  now=now or os.time()
  if m.resets_at and m.resets_at<=now then return "--" end
  return (now-m.updated_at > stale_after and "~" or "") .. math.floor(m.used_percentage+0.5) .. "%"
end
return M
