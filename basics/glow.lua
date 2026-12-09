-- glow.lua: a soft glow on the interface's small labels (tabs, headers, the banner, timers), to
-- match a console drawn with bloom. Only where Mudlet offers setLabelGlow; elsewhere nothing.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.glow = N.glow or {}
local G = N.glow

-- labels that glow, by name; a large label never does, as it would redraw all it holds
G.NAMES = { "^NBB_title", "^NBB_clock", "^NBB_ping", "^NBB_cog", "^NBB_exit", "^NBB_chip", "^NBB_cap",
  "^NChatTab_", "^NannyChatDmHead", "^NannyChatChanHead", "^NannyStTitle", "^NannyGuildHead",
  "^NannyGuildRot", "^NannyTomeStored", "^NPartyName", "^NannyStrip", "^MB_",
  "^NannyCd%d+_text$", "^NannyGuildBark_text$", "^NannyKill.-_text$", "^NannyKill.-_xp$" }
G.SKIP = { "^MB_ov_", "^MB_menu", "_back$", "_front$" }
G.MAX_AREA = 60000
G.DEFAULT = 0.7

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end

local function file()
  return type(getMudletHomeDir) == "function" and (getMudletHomeDir() .. "/nanny_glow.txt") or nil
end

if G.level == nil then
  G.level = G.DEFAULT
  local f = file()
  local fh = f and io.open(f, "r")
  if fh then
    G.level = tonumber(fh:read("*l") or "") or G.DEFAULT
    fh:close()
  end
end

function G.available() return type(setLabelGlow) == "function" end

local function wanted(name)
  for _, p in ipairs(G.SKIP) do if name:find(p) then return false end end
  for _, p in ipairs(G.NAMES) do if name:find(p) then return true end end
  return false
end

local function area(w)
  local ok, a = pcall(function() return w:get_width() * w:get_height() end)
  return ok and a or math.huge
end

-- every wanted label at the level, or none at 0; the C++ side leaves a label already at it alone
function G.apply()
  if not G.available() or type(Geyser) ~= "table" then return 0 end
  local count, seen = 0, {}
  local function walk(list)
    for _, w in pairs(list or {}) do
      if type(w) == "table" and type(w.name) == "string" and not seen[w] then
        seen[w] = true
        -- a gauge's own labels carry the gauge's type, so a label is told by what it can do
        local label = w.type == "label" or (type(w.setStyleSheet) == "function" and type(w.setValue) ~= "function")
        if label and wanted(w.name) then
          local level = area(w) <= G.MAX_AREA and G.level or 0
          if pcall(setLabelGlow, w.name, level) and level > 0 then count = count + 1 end
        end
        walk(w.windowList)
      end
    end
  end
  walk(Geyser.windowList)
  return count
end

-- one label as it is made, for those seen at once (the kill's words), not at the next round
function G.one(name)
  if G.available() and G.level > 0 and wanted(name) then pcall(setLabelGlow, name, G.level) end
end

-- labels made later (chat tabs, party rows) are caught on the next round
function G.start()
  if G.timer then pcall(killTimer, G.timer) ; G.timer = nil end
  if G.available() and type(tempTimer) == "function" then
    G.timer = tempTimer(5, function() pcall(G.apply) end, true)
    tempTimer(2, function() pcall(G.apply) end)
  end
end

-- nanny glow [off|<0 to 2>]
function G.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if not G.available() then
    return say("this Mudlet cannot make labels glow.")
  end
  local level = rest == "off" and 0 or rest == "on" and G.DEFAULT or tonumber(rest)
  if level and level >= 0 and level <= 2 then
    G.level = level
    local f = file()
    local fh = f and io.open(f, "w")
    if fh then fh:write(tostring(level)) ; fh:close() end
    G.apply()
  end
  say("the interface glow is " .. (G.level > 0 and tostring(G.level) or "off") .. ". 'nanny glow off|on|<0 to 2>'.")
end

G.start()
