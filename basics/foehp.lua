-- foehp.lua: the foe's health between its shapes. The game sends only the shape, a tenth of
-- its health; each hit's experience is a fixed share of the foe's health, so the XP since the
-- last change of shape, at a rate learned per foe, places it within the shape's band.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.foehp = N.foehp or {}
local F = N.foehp

-- each shape's band, from its floor to the next one's
F.BANDS = { ["undamaged"] = 90, ["superior"] = 80, ["very good"] = 70, ["good"] = 60, ["fair"] = 50,
  ["fairly poor"] = 40, ["poor"] = 30, ["weak"] = 20, ["very weak"] = 10, ["deplorable"] = 0 }

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function file() return getMudletHomeDir() .. "/nanny_foehp.lua" end
local function band(v) return type(v) == "table" and F.BANDS[tostring(v.shape or ""):lower()] end
local function top(L) return L == 90 and 100 or L + 10 end
-- a hit pays one rate while the foe has more than half its experience, another after
local function half(L) return L >= 50 and "up" or "low" end
local function key(name) return tostring(name):lower() end

if not F.rates then
  F.rates = {}
  if type(table.load) == "function" then pcall(table.load, file(), F.rates) end
end

local function save()
  if type(table.save) == "function" then pcall(table.save, file(), F.rates) end
end

-- XP for one percent of the foe's health in one half, from this fight or an earlier one
local function rate(c, h)
  return c.rate[h] or (F.rates[key(c.name)] or {})[h]
end

local function learn(c, h, r)
  c.rate[h] = r
  local s = F.rates[key(c.name)] or {}
  s[h] = s[h] and (s[h] + r) / 2 or r
  F.rates[key(c.name)] = s
  save()
end

-- Char.Foe: a new foe starts full if undamaged; a change of shape is a known point, and the XP
-- since the last one teaches the rate
function F.foe(v)
  local name = type(v) == "table" and v.name ~= "" and v.name or nil
  local L = band(v)
  if not (name and L) then F.cur = nil return end
  local c = F.cur
  if not c or c.name ~= name then
    F.cur = { name = name, shape = v.shape, L = L, anchor = L == 90 and 100 or L + 5, exact = L == 90, xp = 0, rate = {} }
    return
  end
  c.shape = v.shape
  if L == c.L then return end
  if L < c.L then
    local drop = c.anchor - top(L)
    if c.exact and c.xp > 0 and drop > 0 then learn(c, half(c.L), c.xp / drop) end
    c.anchor = top(L)
  else
    c.anchor = L                       -- healed past the floor of a better shape
  end
  c.L, c.xp, c.exact = L, 0, true
end

-- Char.Status: XP gained while a foe is on counts toward its health
function F.status(v)
  local e = type(v) == "table" and tonumber(v.exp)
  if not e then return end
  local before = F.exp
  F.exp = e
  if not (before and e > before and F.cur) then return end
  local c = F.cur
  c.xp = c.xp + (e - before)
  local r = rate(c, half(c.L))
  if r and r > 0 then F.dmg = (F.dmg or 0) + (e - before) / r end
end

-- the foe's health in percent the XP since the last call took, if a rate was known; once
function F.take_dmg()
  local d = F.dmg
  F.dmg = nil
  return d
end

-- the foe's health in percent, kept inside its shape's band; nil for a shape not known
function F.pct(v)
  local L = band(v)
  if not L then return nil end
  local c = F.cur
  if not (c and c.name == v.name and c.L == L) then return L == 90 and 95 or L + 5 end
  local r = rate(c, half(L))
  local est
  if r and r > 0 then est = c.anchor - c.xp / r
  else est = c.exact and L + 5 or c.anchor end
  return math.max(L, math.min(est, top(L)))
end

-- ---- the command ----

function F.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local who = rest:match("^forget%s*(.*)$")
  if who == "all" then
    F.rates = {} ; save()
    say("forgot every foe's rates.")
  elseif who then
    local k = who ~= "" and who or (F.cur and key(F.cur.name))
    if not k then say("'nanny foe forget <name>', or in a fight, the foe's.") return end
    F.rates[k] = nil ; save()
    say("forgot the rates for " .. k .. ".")
  else
    local n = 0
    for _ in pairs(F.rates) do n = n + 1 end
    local c = F.cur
    local s = n .. " foe" .. (n == 1 and "" or "s") .. " learned."
    if c then
      local r = F.rates[key(c.name)] or {}
      local function f(x) return x and string.format("%.1f", x) or "?" end
      s = s .. string.format(" %s: about %d%%, XP per 1%%: %s above half, %s below.", c.name,
        math.floor((F.pct({ name = c.name, shape = c.shape }) or 0) + 0.5), f(c.rate.up or r.up), f(c.rate.low or r.low))
    end
    say(s .. " 'nanny foe forget [name|all]' drops what was learned.")
  end
end

N.verbs = N.verbs or {}
N.verbs.foe = F.cmd
