-- The kill burst: what counts as a kill, and the animation run against fake widgets.
--   luajit basics/tests/test_killfx.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return os.getenv("TEMP") or "." end
function calcFontSize() return 8, 15 end
local clock = 1000
function getEpoch() return clock end
function getMousePosition() return nil end
yajl = { to_string = function() return "{...}" end }
os.remove(getMudletHomeDir() .. "/nanny_fx.txt")

local made = {}
raises = 0
local function widget(o)
  local w = { o = o, shown = true, px = 0, py = 0, pw = 100, ph = 20 }
  setmetatable(w, { __index = function() return function() end end })
  function w:echo(s) self.text = s end
  function w:setValue(v, m, s) self.v, self.m, self.label = v, m, s end
  function w:move(x, y) self.x, self.y = x, y end
  function w:resize(a, b) self.w, self.h = a, b end
  function w:show() self.shown = true end
  function w:hide() self.shown = false end
  function w:setStyleSheet(s) self.css = s end
  function w:raise() raises = raises + 1 ; self.z = raises end
  function w:get_x() return self.px end
  function w:get_y() return self.py end
  function w:get_width() return self.pw end
  function w:get_height() return self.ph end
  if o and o.name then made[o.name] = w end
  return w
end
local function gauge(o)
  local g = widget(o)
  g.front, g.back, g.text = widget({}), widget({}), widget({})
  return g
end
Geyser = setmetatable({ Container = { new = function(_, o) return widget(o) end },
  Label = { new = function(_, o) return widget(o) end },
  Gauge = { new = function(_, o) return gauge(o) end } }, { __index = function() return any end })

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
dofile(HERE .. "killfx.lua")
local K = N.killfx

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local played
local real_play = K.play
K.play = function(name, gain) played = { name = name, gain = gain } end
local function ev(name, v)
  local a, b = name:match("^(%w+)%.(%w+)$")
  gmcp[a] = gmcp[a] or {}
  gmcp[a][b] = v
  N.on_event(nil, "gmcp." .. name)
end

local xp = 5000
local function gain(n) xp = xp + n ; ev("Char.Status", { name = "Testa", level = 10, exp = xp }) end
local traced = {}
function cecho(s) traced[#traced + 1] = s end

-- the first status only sets where XP stands
ev("Char.Status", { name = "Testa", level = 10, exp = xp })
eq(played, nil, "first status plays nothing")

-- hits give XP; the foe leaves, then the kill's chunk: only that chunk is the kill's
K.cmd("trace on")
ev("Char.Foe", { name = "the gloop", shape = "good" })
clock = clock + 2 ; gain(30)
clock = clock + 2 ; gain(40)
eq(played, nil, "XP for hits is no kill")
clock = clock + 2 ; ev("Char.Foe", {})
clock = clock + 0.2 ; gain(400)
eq(played, nil, "the burst waits for the XP to settle")
K.finish()
eq(played and played.name, "the gloop", "foe then XP: a kill")
eq(played and played.gain, 400, "...the kill's chunk, not the hits'")
local last = traced[#traced] or ""
eq(last:find("whole fight +470", 1, true) ~= nil, true, "the trace gives the whole fight")

-- XP with the foe's leaving, and a chunk after: summed
played = nil
ev("Char.Foe", { name = "Grumble", shape = "poor" })
clock = clock + 2 ; gain(50)
clock = clock + 2 ; gain(60)
ev("Char.Foe", {})
clock = clock + 0.1 ; gain(500)
K.finish()
eq(played and played.gain, 560, "XP with the leaving and the chunk after")

-- a minion's hit half a second before the foe leaves is not the kill's
played = nil
ev("Char.Foe", { name = "Grumble", shape = "poor" })
clock = clock + 2 ; gain(8)
clock = clock + 0.5 ; ev("Char.Foe", {})
clock = clock + 0.3 ; gain(767)
K.finish()
eq(played and played.gain, 767, "a hit just before is the fight's, not the kill's")

-- XP up, then foe gone, nothing after
played = nil
ev("Char.Foe", { name = "Grumble", shape = "poor" })
clock = clock + 2 ; gain(700)
ev("Char.Foe", {})
K.finish()
eq(played and played.gain, 700, "XP then foe: a kill")

-- a hit's XP long before the foe leaves is not the kill's
played = nil
ev("Char.Foe", { name = "Grumble", shape = "poor" })
clock = clock + 2 ; gain(20)
clock = clock + 2 ; ev("Char.Foe", {})
K.finish()
eq(played, nil, "an old hit's XP: no kill yet")
K.cmd("trace off")

-- fleeing: foe gone, no XP; XP long after is not that foe's
played = nil
ev("Char.Foe", { name = "the gloop", shape = "good" })
clock = clock + 1 ; ev("Char.Foe", {})
clock = clock + 10 ; gain(100)
K.finish()
eq(played, nil, "XP long after a flight: nothing")

-- one foe killed, the next steps in
ev("Char.Foe", { name = "the gloop", shape = "fair" })
clock = clock + 1 ; ev("Char.Foe", { name = "the other gloop", shape = "good" })
gain(100)
K.finish()
eq(played and played.name, "the gloop", "replaced foe: the first one died")

-- the fight's XP for the foe row: live, then 'last fight' until the next one gives XP
K.finish() ; K.cur, K.fight, K.pend, K.lastFight = nil, nil, nil, nil
ev("Char.Foe", { name = "the gloop", shape = "good" })
eq(K.fight_html(true), "", "a new fight: nothing yet")
clock = clock + 2 ; gain(1200)
eq(K.fight_html(true), "+1,200 XP", "the fight so far")
eq(K.fight_html():find("+1,200 XP", 1, true) ~= nil, true, "...as rich text too")
eq(K.fight_html():find("#aee9ff", 1, true) ~= nil, true, "...in pale cyan, readable on the gold gauge")
clock = clock + 2 ; ev("Char.Foe", {})
clock = clock + 0.2 ; gain(800)
eq(K.fight_html(true), "+2,000 XP", "the kill's chunk counts to the fight")
K.finish()
eq(K.fight_html(true), "last fight +2,000 XP", "over: the last fight's")
ev("Char.Foe", { name = "the other gloop", shape = "good" })
eq(K.fight_html(true), "", "the next fight starts from nothing")
clock = clock + 1 ; ev("Char.Foe", {})
clock = clock + 5 ; K.foe({})
eq(K.fight_html(true), "last fight +2,000 XP", "a fight with no XP leaves the last one")

-- off: nothing plays
played = nil
K.cmd("kill off")
eq(K.on, false, "kill off")
clock = clock + 1 ; ev("Char.Foe", {})
gain(100)
K.finish()
eq(played, nil, "off: no burst")
K.cmd("kill on")
eq(K.on, true, "kill on")

-- the animation: classic, on the foe gauge, to its end
K.play = real_play
N.comps = { vitals = { box = widget({ name = "Pane" }) } }
N.comps.vitals.box.px, N.comps.vitals.box.pw, N.comps.vitals.box.ph = 870, 300, 40
N.foe = widget({ name = "Foe" })
N.strip = { style = "classic" }
K.play("the gloop", 1234)
eq(made.NannyKill_flash and made.NannyKill_flash.shown, true, "flash shown")
eq(made.NannyKill_flash.x, 0, "classic: the flash over the top of the pane, wherever the pane is")
eq(made.NannyKill_flash.w, 300, "...as wide as it")
local ok, err = true, nil
for i = 1, 70 do
  clock = clock + 0.03
  local o, e = pcall(K.frame)
  if not o then ok, err = false, e ; break end
  if i == 15 then
    eq((made.NannyKill_text.text or ""):find("SLAIN", 1, true) ~= nil, true, "SLAIN shown")
    eq((made.NannyKill_xp.text or ""):find("1,?234 XP") ~= nil, true, "XP text")
    eq(made.NannyKill_xp.shown, true, "XP shown")
  end
end
eq(ok, true, "frames run: " .. tostring(err))
eq(K.anim, nil, "burst over")
eq(made.NannyKill_text.shown, false, "hidden at the end")
eq(made.NannyKill_st1, nil, "classic: no stars")

-- the strip: the XP text bursts into stars that fly to the XP bar, which glows
local restored = 0
local S = { style = "strip", box = widget({}), foe = gauge({}), xp = gauge({}) }
S.restyle = function() restored = restored + 1 end
S.draw = function() end
-- the screen positions are stale on purpose: the strip's own layout decides
S.foe.px, S.foe.py, S.foe.pw, S.foe.ph = 2000, 130, 500, 20
-- the XP bar 2 px from the edge: its glow would start at -2, which Mudlet puts at the right end
S.foeAt, S.xpAt = { 400, 30, 300, 20 }, { 2, 60, 200, 6 }
N.strip = S
N.xpProg = { cur = 50, need = 100 }
K.play("the gloop", 1234)
eq(made.NannyKill1_flash.x, 400, "strip: the flash where the layout put the foe gauge")
local timerBar = widget({}) ; timerBar:raise()
N.strip.tmBars = { wither = timerBar }
K.on_top()
eq(made.NannyKill1_text.z > timerBar.z, true, "SLAIN in front of a timer bar that raised itself during the burst")
local aim = true
for _, s in ipairs(K.anim.stars) do if s.x1 ~= 102 then aim = false end end
eq(aim, true, "every star aims at the end of the fill")
local sawStar, sawGlow, xpGone, negative, sawShadow = false, false, nil, nil, false
ok, err = true, nil
for i = 1, 120 do
  clock = clock + 0.03
  local o, e = pcall(K.frame)
  if not o then ok, err = false, e ; break end
  if made.NannyKill1_st1 and made.NannyKill1_st1.shown then
    sawStar = true
    if not made.NannyKill1_xp.shown then xpGone = true end
  end
  if made.NannyKill1_glow and made.NannyKill1_glow.shown then sawGlow = true end
  local xpl, shl = made.NannyKill1_xp, made.NannyKill1_xpsh
  if xpl and xpl.shown and shl and shl.shown and (xpl.z or 0) > (shl.z or 0) and shl.x == xpl.x + K.SHADOW then sawShadow = true end
  for nm, l in pairs(made) do
    if nm:find("^NannyKill1_") and l.shown and ((l.x or 0) < 0 or (l.y or 0) < 0) then negative = nm end
  end
  if not K.anim then break end
end
eq(negative, nil, "no part of the burst at a negative place")
eq(ok, true, "strip frames run: " .. tostring(err))
eq(sawStar, true, "stars fly")
eq(xpGone, true, "the text is gone once the stars fly")
eq(sawGlow, true, "the XP bar glows")
eq(sawShadow, true, "the XP text has a dark shadow behind it, a little to the right")
eq(made.NannyKill1_xpsh.shown, false, "...hidden at the end")
eq(K.anim, nil, "strip burst over")
eq(restored >= 1, true, "the XP bar put back")
eq(made.NannyKill1_glow.shown, false, "glow hidden at the end")

print(string.format("killfx: %d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
