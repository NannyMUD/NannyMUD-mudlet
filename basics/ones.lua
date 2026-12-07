-- ones.lua: The Ones, the superguild held beside a guild: one line in the vitals strip's middle
-- column with the faction, and whether you are in a link and with whom.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function cap(s) s = tostring(s or "?") ; return s:sub(1, 1):upper() .. s:sub(2) end
local GREY = "color:#9a93b0;"

-- who else is in your link
local function partners(g)
  local me = N.st and N.st.name and tostring(N.st.name):lower()
  local out = {}
  local m = type(g.link) == "table" and type(g.link.members) == "table" and g.link.members or {}
  for _, who in ipairs(m) do
    if tostring(who):lower() ~= me then out[#out + 1] = esc(who) end
  end
  return out
end

-- ---- enrage: a timer (timers.lua) started by a jeer the rage follows ----
-- The jeer alone is also the plain emote: "red rage" must follow on that line or the next.
N.ENRAGE_JEER = [[^You jeer at (.+?)(?:,? and\b.*|\.)?$]]
N.ENRAGE_RAGE = [[red rage|^rage takes hold|takes hold\. A curse]]

function N.enrage_jeer(who, l)
  if tostring(l or ""):find("red rage", 1, true) then N.enrPend = nil return N.timer_start("enrage", who) end
  N.enrPend = { who = who, t = N.timer_now() }
end
function N.enrage_rage()
  local p = N.enrPend
  N.enrPend = nil
  if p and N.timer_now() - p.t <= 2 then N.timer_start("enrage", p.who) end
end

for _, k in ipairs({ "enrJeerT", "enrRageT", "enrEndT" }) do if N[k] then pcall(killTrigger, N[k]) end end
if type(tempRegexTrigger) == "function" then
  N.enrJeerT = tempRegexTrigger(N.ENRAGE_JEER, function() N.enrage_jeer(matches[2], line) end)
  N.enrRageT = tempRegexTrigger(N.ENRAGE_RAGE, function()
    if not tostring(line or ""):find("^You jeer at ") then N.enrage_rage() end
  end)
end

-- the short form, for the end of a guild's first line: "Ones: Bob", or "Ones: not linked"
function N.ones_short(g)
  local who = partners(g)
  return "<b>Ones:</b> " .. (#who > 0 and ("<span style='color:#70c070;'>" .. table.concat(who, ", ") .. "</span>")
    or ("<span style='" .. GREY .. "'>not linked</span>"))
end

-- "The Ones · Tengu · linked with Bob", or "... · not linked"
function N.ones_line(g)
  local who = partners(g)
  local link = #who > 0 and ("<span style='color:#70c070;'>linked with</span> " .. table.concat(who, ", "))
    or ("<span style='" .. GREY .. "'>not linked</span>")
  return "<b>The Ones</b> <span style='" .. GREY .. "'>&#183; " .. esc(g.name or cap(g.main)) .. " &#183;</span> " .. link
end
