local M={}
local progress=require("claude-usage.progression")
function M.load(profile,now)
  local fd=io.open(profile.cache_dir.."/room-progress.json","rb")
  if not fd then return {} end
  local raw=fd:read(32769);fd:close()
  if not raw or #raw>32768 then return {} end
  local ok,data=pcall(vim.json.decode,raw)
  if not ok or type(data)~="table" or data.schema~=1 or data.profile~=profile.identity then return {} end
  return progress.clean(data.days,now)
end
local function save_locked(profile,days,now)
  local merged=progress.merge(M.load(profile,now),days,now)
  local payload=vim.json.encode({schema=1,profile=profile.identity,days=merged})
  local fd,tmp=vim.uv.fs_mkstemp(profile.cache_dir.."/.room-XXXXXX")
  if not fd then return false,tmp end
  local wrote,write_err=vim.uv.fs_write(fd,payload,0)
  vim.uv.fs_close(fd)
  if wrote~=#payload then vim.uv.fs_unlink(tmp);return false,write_err or "short write" end
  local moved,move_err=vim.uv.fs_rename(tmp,profile.cache_dir.."/room-progress.json")
  if not moved then vim.uv.fs_unlink(tmp);return false,move_err end
  return true,merged
end
function M.save(profile,days,now)
  local ok,err=pcall(vim.fn.mkdir,profile.cache_dir,"p",448)
  if not ok then return false,err end
  -- Exclusive directory creation serializes read/merge/write across instances.
  -- Never wait or steal a lock: retry on the next scan. If an instance crashes
  -- while holding it, remove the empty lock directory after closing all Nvim.
  local lock=profile.cache_dir.."/.room-progress.lock"
  local acquired,lock_err=vim.uv.fs_mkdir(lock,448)
  if not acquired then return false,lock_err or "progress lock busy" end
  local called,saved,result=pcall(save_locked,profile,days,now)
  local unlocked=vim.uv.fs_rmdir(lock)
  if not called then return false,saved end
  if not unlocked then return false,"progress lock cleanup failed" end
  return saved,result
end
return M
