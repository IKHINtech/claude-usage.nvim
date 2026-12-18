local M={}
local agents=require("claude-usage.agents")
function M.render(state,opts)
  opts=opts or {}
  local room=opts.room or {}
  local width=math.max(1,opts.width or 48)
  local now=opts.now or os.time()
  local acfg=opts.agents or {}
  local out={}
  local function add(s,group)
    s=tostring(s):gsub("[^ -~]","?")
    out[#out+1]={text=s:sub(1,width),group=group}
  end
  local function blank()add("")end
  add("ORBIT ROOM / LOCAL","ClaudeUsageHeading")
  add((state.profile or "default").." / "..(state.workspace or "all"),"ClaudeUsageMuted")
  add("1 usage | 6 agents | 9 room | q close","ClaudeUsageMuted")
  if room.enabled==false then blank();add("Room disabled in configuration","ClaudeUsageMuted");return out end
  local a=state.agents
  local working,active,unknown,done,failed,idle=0,0,0,0,0,0
  local observed=a and not a.disabled and not state.error
  if observed then
    for _,s in ipairs(a.sessions or {}) do
      local st=agents.session_status(s,now,acfg.session_stale_after or 150,acfg.session_tool_stale_after or 600)
      if st=="working" then working=working+1 elseif st=="idle" then idle=idle+1 else unknown=unknown+1 end
    end
    for _,r in ipairs(a.runs or {}) do
      local st=agents.status(r,now,acfg.stale_after or 600)
      if st=="active" then active=active+1 elseif st=="completed" then done=done+1
      elseif st=="failed" or st=="stopped" then failed=failed+1 else unknown=unknown+1 end
    end
  end
  local busy=observed and (working+active>0)
  local pulse=busy and room.animate~=false and now%2==1
  local face=busy and (pulse and "o_o" or "O_O") or not observed and "?_?" or unknown>0 and "?_?" or "-_-"
  local status=not observed and (state.error and "Scan failed" or a and a.disabled and "Agent monitor off" or "Awaiting scan")
    or busy and "Activity observed ~" or unknown>0 and "Activity uncertain" or "No recent work signal"
  blank()
  local tone=busy and "ClaudeUsageNormal" or (not observed or unknown>0) and "ClaudeUsageWarning" or "ClaudeUsageMuted"
  if not opts.compact and width>=24 and room.theme~="minimal" then
    local function wall(content,group)
      add((" |%-20s|"):format(content),group)
    end
    add(" +--------------------+","ClaudeUsageMuted")
    wall("       .-^-.","ClaudeUsageMuted")
    wall("      ["..face.."]",tone)
    wall(pulse and "      /|+|\\  ." or "      /|+|\\",tone)
    wall("       / \\","ClaudeUsageMuted")
    add(" +--------------------+","ClaudeUsageMuted")
  else
    add("["..face.."] ORBIT",tone)
  end
  add(status,tone)
  if observed then
    if not opts.compact and room.theme~="minimal" and width>=32 then
      local seats={}
      for i=1,3 do seats[i]=i<=active and "[A~]" or "[--]" end
      add("Crew desks: "..table.concat(seats," ")..(active>3 and (" +"..(active-3)) or ""),active>0 and "ClaudeUsageNormal" or "ClaudeUsageMuted")
    end
    add(("Work? %d | Agent? %d | ? %d"):format(working,active,unknown))
    add(("Done %d | Stopped/failed %d"):format(done,failed))
  end
  if state.running then add("Refreshing observations...","ClaudeUsageMuted") end
  blank()
  add("PROFILE PROGRESS / 365 DAYS","ClaudeUsageHeading")
  local p=state.progression
  if not p then add("Awaiting progress","ClaudeUsageMuted");return out end
  local filled=math.floor(p.progress/5)
  add(("Level %d | %d XP"):format(p.level,p.xp),"ClaudeUsageNormal")
  add("["..string.rep("#",filled)..string.rep("-",10-filled).."] "..p.next_xp.." XP to next")
  add(("Streak %dd | Active %dd"):format(p.streak,p.days))
  local badges={}
  for _,b in ipairs(p.achievements) do if b.earned then badges[#badges+1]=b.name end end
  add("Achievements "..#badges.."/"..#p.achievements,"ClaudeUsageHeading")
  if #badges==0 then add("No achievements yet","ClaudeUsageMuted")
  else for _,b in ipairs(badges) do add("[+] "..b,"ClaudeUsageNormal") end end
  if state.progress_error then add("Progress not saved","ClaudeUsageWarning") end
  if room.persist==false then add("Progress in memory only","ClaudeUsageMuted") end
  add("Activity ~ = inferred, not live.","ClaudeUsageMuted")
  add("XP capped per active day. r refresh","ClaudeUsageMuted")
  return out
end
return M
