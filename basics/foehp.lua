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
local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end
-- XP this soon after a new foe is the last one's kill, as killfx counts it
F.SETTLE = 1.5
-- Mudlet handles a packet's GMCP before its text: a death line this soon after the next foe came
-- is about the one before it
F.SAME = 0.5
F.SAMPLES = 5                          -- rates kept per foe and half; their middle one is used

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
  local s = F.rates[key(c.name)] or {}
  -- the middle one: a kill's XP taken for a hit now and then does not move it
  local all = s[h .. "s"] or { s[h] }
  all[#all + 1] = r
  while #all > F.SAMPLES do table.remove(all, 1) end
  local by = { unpack(all) }
  table.sort(by)
  local n = #by
  s[h] = n % 2 == 1 and by[(n + 1) / 2] or (by[n / 2] + by[n / 2 + 1]) / 2
  s[h .. "s"] = all
  c.rate[h] = #all > 2 and s[h] or r
  F.rates[key(c.name)] = s
  save()
end

-- a foe from here on; `after`: when the one before it went, whose kill may still pay
local function start(name, shape, L, after)
  F.cur = { name = name, shape = shape, L = L, anchor = L == 90 and 100 or L + 5, exact = L == 90, xp = 0, rate = {},
    at = now(), after = after }
end

-- Char.Foe: a new foe starts full if undamaged; a change of shape is a known point, and the XP
-- since the last one teaches the rate
function F.foe(v)
  local name = type(v) == "table" and v.name ~= "" and v.name or nil
  local L = band(v)
  if not (name and L) then
    if F.cur then F.left = now() end
    F.cur = nil
    return
  end
  local c = F.cur
  -- after a death, or undamaged after a hurt one of the same name: the next of them
  if not c or c.name ~= name or c.dead or (L == 90 and c.L < 90) then
    start(name, v.shape, L, c and (c.dead or now()) or F.left)
    return
  end
  c.shape = v.shape
  if L == c.L then return end
  if L < c.L then
    local drop = c.anchor - top(L)
    if c.exact and not c.missed and c.xp > 0 and drop > 0 then learn(c, half(c.L), c.xp / drop) end
    c.anchor = top(L)
  else
    c.anchor = L                       -- healed past the floor of a better shape
    c.up = now()
  end
  c.L, c.xp, c.exact, c.missed = L, 0, true, nil
end

-- the game's line that something died: the next foe may have the same name, and any shape
function F.died(text)
  local function bare(s) return (s:lower():gsub("^%s+", ""):gsub("^the ", ""):gsub("^an? ", "")) end
  local who = text:gsub("<[^<>]*>", ""):gsub("^[>%s]+", ""):match("^(.-) died%.")
  local c = F.cur
  if not (who and c and bare(who) == bare(c.name)) then return end
  local t = now()
  if t - c.at < F.SAME then return end
  if c.up and t - c.up < F.SAME then start(c.name, c.shape, c.L, t) else c.dead = t end
end

-- Char.Status: XP gained while a foe is on counts toward its health
function F.status(v)
  local e = type(v) == "table" and tonumber(v.exp)
  if not e then return end
  local before = F.exp
  F.exp = e
  if not (before and e > before and F.cur) then return end
  local c = F.cur
  -- the next foe has the last one's shape, so no message told of it
  if c.dead and now() - c.dead >= F.SETTLE then
    start(c.name, c.shape, c.L)
    c = F.cur
  end
  local after = c.dead or c.after
  if after and now() - after < F.SETTLE then
    c.missed = true                    -- may have been a hit: not a rate to learn from
    return
  end
  local r = rate(c, half(c.L))
  -- more than the foe has left is no hit on it (a kill, a quest)
  if r and r > 0 and (e - before) / r > c.anchor - c.xp / r + 10 then return end
  c.xp = c.xp + (e - before)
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

if type(tempRegexTrigger) == "function" then
  if F.diedT and type(killTrigger) == "function" then pcall(killTrigger, F.diedT) end
  F.diedT = tempRegexTrigger([[ died\.]], function() NannyBasics.foehp.died(line or "") end)
end

N.verbs = N.verbs or {}
N.verbs.foe = F.cmd
