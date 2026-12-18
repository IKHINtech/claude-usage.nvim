-- Optional, global UI preferences only. Never store transcript or account data.
local M={}
local layout=require("claude-usage.layout")
function M.validate(raw)
  local out={schema=1,sizes={}}
  if type(raw)~="table" or raw.schema~=1 then return out end
  if layout.valid_mode(raw.mode) then out.mode=raw.mode end
  if type(raw.sizes)=="table" then
    for _,mode in ipairs({"float","sidebar","integrated"}) do
      local size=raw.sizes[mode]
      if type(size)=="table" then
        local clean={}
        for _,key in ipairs({"width","height"}) do
          local n=size[key]
          if type(n)=="number" and n>=1 and n<=10000 and n%1==0 then clean[key]=n end
        end
        out.sizes[mode]=clean
      end
    end
  end
  return out
end
local function path() return vim.fn.stdpath("cache").."/claude-usage-layout.json" end
function M.load(file)
  file=file or path()
  local ok,raw=pcall(function()
    local stat=vim.uv.fs_stat(file)
    if not stat or stat.type~="file" or stat.size>8192 then return nil end
    return vim.json.decode(table.concat(vim.fn.readfile(file),"\n"))
  end)
  return M.validate(ok and raw or nil)
end
function M.save(state,file)
  file=file or path()
  local temp
  local ok=pcall(function()
    temp=file.."."..vim.fn.getpid().."."..tostring(vim.uv.hrtime())..".tmp"
    assert(vim.fn.writefile({vim.json.encode(M.validate(state))},temp)==0)
    assert(vim.uv.fs_rename(temp,file))
  end)
  if temp then pcall(vim.uv.fs_unlink,temp) end
  return ok
end
return M
