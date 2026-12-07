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

-- the first status only sets where XP stands
ev("Char.Status", { name = "Testa", level = 10, exp = 5000 })
eq(played, nil, "first status plays nothing")

-- foe gone, then XP up
ev("Char.Foe", { name = "the gloop", shape = "weak" })
clock = clock + 1 ; ev("Char.Foe", {})
clock = clock + 1 ; ev("Char.Status", { name = "Testa", level = 10, exp = 5400 })
eq(played and played.name, "the gloop", "foe then XP: a kill")
eq(played and played.gain, 400, "foe then XP: the gain")

-- XP up, then foe gone
played = nil
ev("Char.Foe", { name = "Grumble", shape = "poor" })
ev("Char.Status", { name = "Testa", level = 10, exp = 5500 })
eq(played, nil, "XP alone is no kill")
clock = clock + 0.5 ; ev("Char.Foe", {})
eq(played and played.name, "Grumble", "XP then foe: a kill")

-- fleeing: foe gone, no XP
played = nil
ev("Char.Foe", { name = "the gloop", shape = "good" })
clock = clock + 1 ; ev("Char.Foe", {})
eq(played, nil, "fled: nothing")
-- XP long after is not that foe's
clock = clock + 10 ; ev("Char.Status", { name = "Testa", level = 10, exp = 5600 })
eq(played, nil, "XP long after a flight: nothing")

-- one foe killed, the next steps in
ev("Char.Foe", { name = "the gloop", shape = "fair" })
clock = clock + 1 ; ev("Char.Foe", { name = "the other gloop", shape = "good" })
ev("Char.Status", { name = "Testa", level = 10, exp = 5700 })
eq(played and played.name, "the gloop", "replaced foe: the first one died")

-- off: nothing plays
played = nil
K.cmd("kill off")
eq(K.on, false, "kill off")
clock = clock + 1 ; ev("Char.Foe", {})
ev("Char.Status", { name = "Testa", level = 10, exp = 5800 })
eq(played, nil, "off: no burst")
K.cmd("kill on")
eq(K.on, true, "kill on")

-- the animation: classic, on the foe gauge, to its end
K.play = real_play
N.comps = { vitals = { box = widget({ name = "Pane" }) } }
N.foe = widget({ name = "Foe" })
N.foe.px, N.foe.py, N.foe.pw, N.foe.ph = 10, 4, 300, 20
N.strip = { style = "classic" }
K.play("the gloop", 1234)
eq(made.NannyKill_flash and made.NannyKill_flash.shown, true, "flash shown")
eq(made.NannyKill_flash.x, 10, "flash on the gauge")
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
S.foe.px, S.foe.py, S.foe.pw, S.foe.ph = 400, 30, 300, 20
S.xp.px, S.xp.py, S.xp.pw, S.xp.ph = 10, 60, 200, 6
N.strip = S
N.xpProg = { cur = 50, need = 100 }
K.play("the gloop", 1234)
local aim = true
for _, s in ipairs(K.anim.stars) do if s.x1 ~= 110 then aim = false end end
eq(aim, true, "every star aims at the end of the fill")
local sawStar, sawGlow, xpGone = false, false, nil
ok, err = true, nil
for i = 1, 120 do
  clock = clock + 0.03
  local o, e = pcall(K.frame)
  if not o then ok, err = false, e ; break end
  if made.NannyKill_st1 and made.NannyKill_st1.shown then
    sawStar = true
    if not made.NannyKill_xp.shown then xpGone = true end
  end
  if made.NannyKill_glow and made.NannyKill_glow.shown then sawGlow = true end
  if not K.anim then break end
end
eq(ok, true, "strip frames run: " .. tostring(err))
eq(sawStar, true, "stars fly")
eq(xpGone, true, "the text is gone once the stars fly")
eq(sawGlow, true, "the XP bar glows")
eq(K.anim, nil, "strip burst over")
eq(restored >= 1, true, "the XP bar put back")
eq(made.NannyKill_glow.shown, false, "glow hidden at the end")

print(string.format("killfx: %d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
