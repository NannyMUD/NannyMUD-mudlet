-- timers.lua: effects that run for a while, each started and ended by a line of game text: a chip
-- on the foe's line of the vitals strip counts it down. A timer's length is learned from the
-- last one that ran its course; until then the chip counts up.

NannyBasics = NannyBasics or {}
local N = NannyBasics

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

-- in the order the chips show; `bar`: the colour of its segment in the thin bar at the foe gauge's foot
N.TIMERS = {
  -- `foe`: it is on the foe, so it ends with the fight
  { key = "enrage", label = "enraged", bg = "#a02828", fg = "#ffe0e0", bar = "#e03030", foe = true,
    stop = [[^(.+) loses interest in you\.]] },
  { key = "haste", label = "haste", bg = "#1f5f8a", fg = "#e0f0ff", bar = "#3a9ae0",
    start = [[^You feel yourself moving faster!]], stop = [[^You feel yourself slowing down\.]] },
  -- the Strigoi's curses: the game wraps these where the foe's name puts the break, so each is
  -- known by what always begins a line
  { key = "wither", label = "wither", bg = "#4a5a1a", fg = "#e8f0c0", bar = "#9ab838", foe = true,
    start = [[^You mutter dark words, eyes glowing with malice]], stop = [[^The effects of Wither fade]] },
  { key = "bane", label = "bane", bg = "#5a2a6a", fg = "#f0d8ff", bar = "#b060d8", foe = true,
    start = [[^You focus on .+, your connection to their blood|you cast blood bane\.]],
    stop = [[^The effects of blood bane have worn off]] },
}
N.tm = N.tm or {}

local function now()
  local ok, e = pcall(getEpoch)
  if ok and type(e) == "number" then return e end
  return os.time()
end
N.timer_now = now

-- the learned lengths, "key seconds" a line, kept in the profile
local function len_file() return getMudletHomeDir() .. "/nanny_timers.txt" end
function N.timer_len(key)
  if not N.tmLen then
    N.tmLen = {}
    local fh = io.open(len_file(), "r")
    if fh then
      for l in fh:lines() do
        local k, v = l:match("^(%S+)%s+(%d+)$")
        if k then N.tmLen[k] = tonumber(v) end
      end
      fh:close()
    end
  end
  return N.tmLen[key]
end
local function save_len()
  local fh = io.open(len_file(), "w")
  if not fh then return end
  local ks = {}
  for k in pairs(N.tmLen or {}) do ks[#ks + 1] = k end
  table.sort(ks)
  for _, k in ipairs(ks) do fh:write(k, " ", N.tmLen[k], "\n") end
  fh:close()
end

local function redraw()
  if N.strip and N.strip.draw_foe then pcall(N.strip.draw_foe) end
end

local function stop(key)
  local t = N.tm[key]
  if t and t.timer then pcall(killTimer, t.timer) end
  N.tm[key] = nil
end

function N.timer_start(key, who)
  stop(key)
  N.tm[key] = { t0 = now(), who = who, foe = N.foeV and N.foeV.name or nil }
  if type(tempTimer) == "function" then N.tm[key].timer = tempTimer(0.5, function() N.timer_tick() end, true) end
  redraw()
end

-- one that ran its course teaches its length
function N.timer_end(key)
  local t = N.tm[key]
  if not t then return end
  stop(key)
  local d = now() - t.t0
  if d >= 2 then
    N.timer_len(key)
    N.tmLen[key] = math.floor(d + 0.5)
    save_len()
  end
  redraw()
end

-- no end line (the foe died first, or it was lost unseen): let it go soon after it should
-- have ended, unlearned
function N.timer_tick()
  for key, t in pairs(N.tm) do
    local len = N.timer_len(key)
    if now() - t.t0 > (len and len + 10 or 300) then stop(key) end
  end
  redraw()
end

-- the foe as Char.Foe names it now: a timer on the foe ends, unlearned, when it dies or another
-- takes its place; one started with no foe in sight takes the first that comes
function N.timer_foe(name)
  local gone = false
  for _, def in ipairs(N.TIMERS) do
    local t = N.tm[def.key]
    if def.foe and t then
      if not name then stop(def.key) ; gone = true
      elseif not t.foe then t.foe = name
      elseif t.foe ~= name then stop(def.key) ; gone = true end
    end
  end
  if gone then redraw() end
end

-- the chips for the foe's line: "enraged 12s", or while a length is unknown the time so far
function N.timer_chips()
  local out = {}
  for _, def in ipairs(N.TIMERS) do
    local t = N.tm[def.key]
    if t then
      local len, d = N.timer_len(def.key), math.max(0, now() - t.t0)
      local s = len and (math.ceil(math.max(0, len - d)) .. "s") or (math.floor(d) .. "s?")
      out[#out + 1] = "<span style='background-color:" .. def.bg .. "; color:" .. def.fg .. "; font-weight:bold;'>&nbsp;"
        .. esc(def.label) .. " " .. s .. "&nbsp;</span>"
    end
  end
  return #out > 0 and table.concat(out, " ") or nil
end

-- the running timers of known length as segments of one bar: { key, colour, share 0..1 } with the
-- seconds left on one scale (the longest length running), the most left first so the least is drawn in front
function N.timer_bars()
  local out, scale = {}, 0
  for _, def in ipairs(N.TIMERS) do
    local t, len = N.tm[def.key], N.timer_len(def.key)
    if def.bar and t and len then
      scale = math.max(scale, len)
      out[#out + 1] = { key = def.key, col = def.bar, left = math.max(0, len - (now() - t.t0)) }
    end
  end
  for _, b in ipairs(out) do b.frac = math.min(1, b.left / scale) end
  table.sort(out, function(a, b) if a.left ~= b.left then return a.left > b.left end return a.key < b.key end)
  return out
end

for _, id in pairs(N.tmTrig or {}) do pcall(killTrigger, id) end
N.tmTrig = {}
if type(tempRegexTrigger) == "function" then
  for _, def in ipairs(N.TIMERS) do
    local key = def.key
    if def.start then N.tmTrig[#N.tmTrig + 1] = tempRegexTrigger(def.start, function() N.timer_start(key) end) end
    if def.stop then N.tmTrig[#N.tmTrig + 1] = tempRegexTrigger(def.stop, function() N.timer_end(key) end) end
  end
end
