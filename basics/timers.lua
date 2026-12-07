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
  -- the Simyarin's: a long name may wrap the end line before "has been broken"
  { key = "spiritlink", label = "spirit link", bg = "#1a5a5a", fg = "#d0f4f0", bar = "#38c0b0", foe = true, upkeep = true,
    start = [[^You make some magical gestures and put a Spirit Link on ]],
    stop = [[^Your Spirit Link to (?:.+ has been broken|[^.]+$)]] },
  -- one circle at a time, on yourself, named by its colour; `up`: no length, only whether it is
  -- up, since an action breaks it (the black one by chance), as does SP run out
  { key = "circle", label = "circle", bg = "#3a3a4e", fg = "#e4e4f4", variant = true, up = true, max = 3600,
    start = [[^You make some magical gestures and you draw an? (\w+) circle\.]],
    stop = [[^Your circle breaks]] },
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

-- `variant`: the kind the start line named ("black" for a black circle), in the label, with a
-- length of its own
function N.timer_start(key, who, variant)
  stop(key)
  variant = variant and variant ~= "" and variant:lower() or nil
  local max, upkeep, up
  for _, def in ipairs(N.TIMERS) do if def.key == key then max, upkeep, up = def.max, def.upkeep, def.up end end
  N.tm[key] = { t0 = now(), who = who, foe = N.foeV and N.foeV.name or nil, variant = variant,
                lk = variant and (key .. "_" .. variant:gsub("%s+", "_")) or key, max = max, upkeep = upkeep,
                up = up }
  if type(tempTimer) == "function" then N.tm[key].timer = tempTimer(0.5, function() N.timer_tick() end, true) end
  redraw()
end

-- the length a running timer goes by: its variant's; none for one only up or not
local function run_len(key)
  local t = N.tm[key]
  if t and t.up then return nil end
  return N.timer_len(t and t.lk or key)
end

-- SP under a tenth: an effect paid for each tick has likely ended for want of it
local function sp_low()
  local v = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Vitals
  local sp, max = type(v) == "table" and tonumber(v.sp), type(v) == "table" and tonumber(v.maxsp)
  return sp and max and max > 0 and sp < max / 10 or false
end

-- one that ran its course teaches its length; `cut` ends it early, teaching nothing, as does
-- an upkeep's end with SP run low
function N.timer_end(key, cut)
  local t = N.tm[key]
  if not t then return end
  stop(key)
  local d = now() - t.t0
  if d >= 2 and not cut and not t.up and not (t.upkeep and sp_low()) then
    N.timer_len(t.lk or key)
    N.tmLen[t.lk or key] = math.floor(d + 0.5)
    save_len()
  end
  redraw()
end

-- no end line (the foe died first, or it was lost unseen): let it go soon after it should
-- have ended, unlearned
function N.timer_tick()
  for key, t in pairs(N.tm) do
    local len = run_len(key)
    if now() - t.t0 > (len and len + 10 or t.max or 300) then stop(key) end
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
      local len, d = run_len(def.key), math.max(0, now() - t.t0)
      local s = t.up and "" or " " .. (len and (math.ceil(math.max(0, len - d)) .. "s") or (math.floor(d) .. "s?"))
      local label = t.variant and (t.variant .. " " .. def.label) or def.label
      out[#out + 1] = "<span style='background-color:" .. def.bg .. "; color:" .. def.fg .. "; font-weight:bold;'>&nbsp;"
        .. esc(label) .. s .. "&nbsp;</span>"
    end
  end
  return #out > 0 and table.concat(out, " ") or nil
end

-- the running timers of known length as segments of one bar: { key, colour, share 0..1 } with the
-- seconds left on one scale (the longest length running), the most left first so the least is drawn in front
function N.timer_bars()
  local out, scale = {}, 0
  for _, def in ipairs(N.TIMERS) do
    local t, len = N.tm[def.key], run_len(def.key)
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
    if def.start then
      N.tmTrig[#N.tmTrig + 1] = tempRegexTrigger(def.start, function()
        N.timer_start(key, nil, def.variant and matches and matches[2] or nil)
      end)
    end
    if def.stop then N.tmTrig[#N.tmTrig + 1] = tempRegexTrigger(def.stop, function() N.timer_end(key) end) end
    if def.cut then N.tmTrig[#N.tmTrig + 1] = tempRegexTrigger(def.cut, function() N.timer_end(key, true) end) end
  end
end
