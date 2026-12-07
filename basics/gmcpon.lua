-- gmcpon.lua: 'nanny gmcp' turns on every GMCP package the game offers this character:
-- it reads 'toggle', then sends a toggle for each one that is off. Discord stays as it is.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function stop()
  local g = N.gmcpOn
  if not g then return end
  if g.trig then pcall(killTrigger, g.trig) end
  if g.timer then pcall(killTimer, g.timer) end
  N.gmcpOn = nil
end

-- what the list says is off and should be on; `section` is the command a section's lines
-- take ('toggle gmcp', 'toggle prophets'), nil for the built-in list
function N.gmcp_wanted(section, name, state)
  if state ~= "off" then return nil end
  if not section then return name == "gmcp" and "toggle gmcp" or nil end
  if section == "toggle gmcp" then
    return not name:find("^discord") and (section .. " " .. name) or nil
  end
  return name == "gmcp" and (section .. " " .. name) or nil
end

-- one line of the 'toggle' list: kept from the screen, read for what is off
function N.gmcp_line(l, say)
  local g = N.gmcpOn
  if not g then return end
  if type(deleteLine) == "function" then pcall(deleteLine) end
  if l:find("Press return for more", 1, true) then
    send("", false)
    l = l:gsub("^.-Press return for more.-> ?", "")
  end
  local sec = l:match("%('(toggle %S+) <name>'%)")
  if sec then g.section, g.sections[sec] = sec, true return end
  if l:find("'toggle table'", 1, true) then return N.gmcp_finish(say) end
  local name, state = l:match("^%s+(%S+)%s+(o[nf]f?)%s%s")
  if name then
    local cmd = N.gmcp_wanted(g.section, name, state)
    if cmd then g.todo[#g.todo + 1] = cmd end
  end
end

-- a guild's package has come (a superguild's does not count)
function N.gmcp_guild_seen()
  local gg = type(gmcp) == "table" and type(gmcp.Guild) == "table" and gmcp.Guild or {}
  for k in pairs(gg) do if not (N.SUPERGUILDS or {})[k] then return true end end
  return false
end

-- the guild's own toggle ('toggle simyarin gmcp'), when the list had no section for it: sent
-- only when no guild package has come yet, since a toggle flips and would turn one off
function N.gmcp_guild(g, say)
  local guild = N.st and N.st.guild
  local key = guild and ("toggle " .. tostring(guild):lower())
  if not key or g.sections[key] then return end
  if N.gmcp_guild_seen() then return end
  g.todo[#g.todo + 1] = key .. " gmcp"
  g.guessed = key .. " gmcp"
end

function N.gmcp_finish(say)
  local g = N.gmcpOn
  if not g then return end
  stop()
  N.gmcp_guild(g, say)
  if g.guessed then say("'toggle' lists no " .. g.guessed:match("^toggle (%S+)") .. " section; trying '" .. g.guessed .. "'.") end
  if not (N.st and N.st.guild) and not N.gmcp_guild_seen() then
    say("the game did not say your guild, so its GMCP is not turned on here: if it has one, 'toggle <guild> gmcp'.")
  end
  if #g.todo == 0 then
    say("every GMCP package the game offers you is on already.")
    return
  end
  say("turning on: " .. table.concat(g.todo, ", "))
  for _, c in ipairs(g.todo) do send(c) end
end

function N.gmcp_cmd(rest, say)
  stop()
  if type(tempRegexTrigger) ~= "function" then return end
  N.gmcpOn = { todo = {}, sections = {} }
  N.gmcpOn.trig = tempRegexTrigger(".*", function() N.gmcp_line(line, say) end)
  N.gmcpOn.timer = tempTimer(15, function()
    if N.gmcpOn then say("no answer to 'toggle' came: nothing was changed.") ; stop() end
  end)
  say("reading 'toggle'...")
  send("toggle", false)
end
