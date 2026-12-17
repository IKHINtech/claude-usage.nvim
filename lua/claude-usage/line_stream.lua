-- Incremental newline framing with bounded memory. Oversized lines are discarded
-- until their terminating newline; incomplete lines remain pending across scans.
local M={}
function M.new(limit)
  return {limit=limit,parts={},size=0,dropping=false}
end
function M.feed(s,chunk,callback)
  local from=1
  local skipped=0
  while from<=#chunk do
    local ending=chunk:find("\n",from,true)
    local last=ending and ending-1 or #chunk
    local n=last-from+1
    if not s.dropping then
      if s.size+n>s.limit then
        s.parts={};s.size=0;s.dropping=true
        skipped=skipped+1
      elseif n>0 then
        s.parts[#s.parts+1]=chunk:sub(from,last);s.size=s.size+n
      end
    end
    if not ending then break end
    if not s.dropping then callback(table.concat(s.parts))
    else callback(nil) end
    s.parts={};s.size=0;s.dropping=false
    from=ending+1
  end
  return skipped
end
return M
