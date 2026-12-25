-- The foe's health between shapes: XP since the last change of shape at a learned rate.
--   luajit basics/tests/test_foehp.lua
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
table.save, table.load = nil, nil
local function widget()
  return setmetatable({}, { __index = function() return function() end end })
end
Geyser = setmetatable({ Container = { new = function() return widget() end },
  Label = { new = function() return widget() end },
  Gauge = { new = function() local g = widget() ; g.front, g.back, g.text = widget(), widget(), widget() ; return g end } },
  { __index = function() return any end })

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
dofile(HERE .. "foehp.lua")
local F = N.foehp
F.rates = {}

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if math.type == nil and type(got) == "number" and type(want) == "number" then
    if math.abs(got - want) > 1e-6 then
      fail = fail + 1
      print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
    end
    return
  end
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local xp = 1000
local function gain(n, dt) clock = clock + (dt or 2) ; xp = xp + n ; F.status({ exp = xp }) end
local function foe(shape) F.foe({ name = "the gloop", shape = shape }) end
local function pct(shape) return F.pct({ name = "the gloop", shape = shape }) end
F.status({ exp = xp })

-- a fresh foe: undamaged, nothing learned, the band's middle
foe("undamaged")
eq(pct("undamaged"), 95, "fresh, no rate: the middle")
gain(100)
eq(F.take_dmg(), nil, "no rate yet: no damage figure")
foe("superior")
eq(F.cur.rate.up, 10, "100 XP from full to 90%: 10 XP a percent")
eq(pct("superior"), 90, "just crossed: the band's top")
gain(30)
eq(pct("superior"), 87, "30 XP more: 3% down")
eq(F.take_dmg(), 3, "...the round's damage: 3% of its health")
eq(F.take_dmg(), nil, "...taken once")
gain(70)
foe("very good")
eq(F.cur.rate.up, 10, "the next band teaches the same")

-- down to the lower half: a rate of its own
foe("good") ; foe("fair")
gain(40)
eq(pct("fair"), 56, "the upper rate in fair")
gain(60)
foe("fairly poor")
eq(pct("fairly poor"), 45, "below half, nothing learned yet: the middle")
gain(200)
foe("poor")
eq(F.cur.rate.low, 20, "200 XP over 10% below half: 20 a percent")
gain(40)
eq(pct("poor"), 38, "the lower rate in poor")

F.take_dmg()
gain(1000)
eq(pct("poor"), 38, "a gain past all it has left is no hit on it")
eq(F.take_dmg(), nil, "...and no damage figure")
gain(200)
eq(pct("poor"), 30, "never below the band")

-- healing back up: the better band's floor
foe("fair")
eq(pct("fair"), 50, "healed into fair: its floor")

-- the next fight with the same foe starts from what was learned
F.foe({})
eq(F.cur, nil, "the fight over")
foe("undamaged")
gain(50)
eq(pct("undamaged"), 95, "learned: 50 XP from full is 5%")
eq(F.rates["the gloop"].up ~= nil, true, "kept by name, lower case")

-- a foe first seen mid-band starts from its middle
F.foe({}) ; foe("fair")
gain(20)
eq(pct("fair"), 53, "mid-band start: from the middle at the rate")

-- the vitals take it: a figure, not exact
local h, exact = N.foe_health({ name = "the gloop", shape = "fair" })
eq(h, 53, "foe_health uses the estimate")
eq(exact, false, "...as a guess")
eq(N.foe_health({ name = "the gloop", shape = "fair", health = 57 }), 57, "the game's own figure wins")

-- the next foe of the same name, with no fight's end between: the last one's kill XP is not its damage
F.take_dmg()
foe("undamaged")
eq(F.cur.xp, 0, "an undamaged foe after a hurt one: a new foe")
gain(3000, 0.5)
eq(F.take_dmg(), nil, "XP just after it came: the last kill, not counted")
eq(pct("undamaged"), 100, "...the new foe untouched")
gain(30)
eq(F.take_dmg() ~= nil, true, "a hit after that counts")

-- a death: the next one comes hurt, with a better shape than the last had
local function near(got, want, what) eq(math.floor((got or -1) * 100 + 0.5) / 100, want, what) end
F.rates = { ["the gloop"] = { up = 10, low = 10 } }
F.foe({}) ; clock = clock + 5
foe("very weak") ; gain(20) ; F.take_dmg()
F.died("The gloop died.")
foe("good")
gain(3000, 0.2)
eq(F.take_dmg(), nil, "the kill's XP is no hit on the next, which came hurt")
eq(pct("good"), 65, "...which starts in the middle of its shape")
gain(20)
near(F.take_dmg(), 2, "...and is hit from there")

-- the packet's GMCP before its text: the shape rose, then the line
clock = clock + 5
foe("weak") ; clock = clock + 5
foe("fair") ; clock = clock + 0.01
F.died("> <died>The gloop died.</died>")
eq(pct("fair"), 55, "the line just after the next foe's shape: still the next foe")
eq(F.cur.dead, nil, "...which is not the dead one")

-- the next has the same shape, so no Char.Foe comes
F.foe({}) ; clock = clock + 5
foe("undamaged") ; gain(40) ; F.take_dmg()
F.died("The gloop died.")
gain(500, 0.1)
eq(F.take_dmg(), nil, "died undamaged: the kill's XP is no hit")
gain(10)
near(F.take_dmg(), 1, "the next hit is on the next foe")
near(pct("undamaged"), 99, "...which began full")

-- another's death is not this foe's
F.died("The guard died.") ; F.died("You think the gloop died. Maybe.")
eq(F.cur.dead, nil, "only the foe's own name counts")

-- a first hit in the kill's shadow is not counted, so that shape teaches nothing
F.rates = {}
clock = clock + 5
F.died("The gloop died.") ; foe("undamaged")
gain(50, 1) ; gain(50) ; foe("superior")
eq(F.rates["the gloop"], nil, "nothing learned from a shape with XP left out")
gain(100) ; foe("very good")
eq(F.rates["the gloop"].up, 10, "the next shape teaches")

-- one bad sample among good ones does not move the rate, also one saved before
F.rates = { ["the gloop"] = { up = 90 } }
for _ = 1, 3 do
  F.foe({}) ; clock = clock + 5
  foe("undamaged") ; gain(100) ; foe("superior")
end
eq(F.rates["the gloop"].up, 10, "three fights put right a wrong saved rate")

-- forget
F.cmd("forget the gloop")
eq(F.rates["the gloop"], nil, "forget one")

print(string.format("foehp: %d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
