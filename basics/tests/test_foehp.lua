-- The foe's health between shapes: XP since the last change of shape at a learned rate.
--   luajit basics/tests/test_foehp.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return os.getenv("TEMP") or "." end
function calcFontSize() return 8, 15 end
function getEpoch() return 1000 end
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
local function gain(n) xp = xp + n ; F.status({ exp = xp }) end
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

gain(1000)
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

-- forget
F.cmd("forget the gloop")
eq(F.rates["the gloop"], nil, "forget one")

print(string.format("foehp: %d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
