-- The Strigoi level costs from 'foresee', and the guild bar filled from them.
--   luajit basics/tests/test_foresee.lua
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
local lineFn
function tempRegexTrigger(p, f) if p == "^" then lineFn = f end ; return 1 end
function killTrigger() lineFn = nil end

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
dofile(HERE .. "strip.lua")
dofile(HERE .. "foresee.lua")
local G, S = N.foresee, N.strip

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function game(...) for _, l in ipairs({ ... }) do line = l ; if lineFn then lineFn() end end end

-- the lines
local l, p, cur = G.parse("   57    129815337  ")
eq(l, 57, "a row: the level") ; eq(p, 129815337, "...its cost") ; eq(cur, false, "...not yours")
l, p, cur = G.parse(">  58    141450403 <")
eq(l, 58, "your row: the level") ; eq(cur, true, "...marked")
eq(G.parse("<green>  59    153904335</green>"), 59, "tags are cut")
eq(G.parse("You have 12 points."), nil, "other lines are not rows")

-- only after 'foresee' is typed
game("   59    153904335  ")
eq(G.cost[59], nil, "not read unasked")
G.sent("foresee")
game("foresee", "   57    129815337  ", ">  58    141450403 <", "   59    153904335  ", "> ")
eq(G.cost[58], 141450403, "read after 'foresee'")
eq(G.cost[59], 153904335, "...each row")
eq(G.cap, nil, "...until the table ends")
game("   60    167219571  ")
eq(G.cost[60], nil, "...and no further")

-- the bar
N.guildName, N.gd = "Strigoi", { level = 58, points = 147677369 }
local done, whole, tip = S.guild_progress()
eq(done, 147677369 - 141450403, "the bar: points past your level's cost")
eq(whole, 153904335 - 141450403, "...of the whole level")
eq(tip:find("153,904,335", 1, true) ~= nil or tip:find("153904335", 1, true) ~= nil, true, "...the next cost on hover")
-- the formula: every row foresee printed
local rows = { [49]=61577617,[50]=68024643,[51]=75000001,[52]=82535443,[53]=90664029,[54]=99420051,
  [55]=108839107,[56]=118958126,[57]=129815337,[58]=141450403,[59]=153904335,[60]=167219571,
  [61]=181440001,[62]=196610931,[63]=212779227,[64]=229993219,[65]=248302785,[66]=267759376,
  [67]=288415975,[68]=310327251 }
local fits = 0
for L, c in pairs(rows) do if G.formula(L) == c then fits = fits + 1 end end
eq(fits, 20, "the formula gives every row")
N.gd = { level = 70, points = 340000000 }
done, whole = S.guild_progress()
eq(whole, G.formula(71) - G.formula(70), "a level never seen: from the formula")
G.cost[70] = G.formula(70) + 5
done = S.guild_progress()
eq(done, 340000000 - G.formula(70) - 5, "...what the game printed wins")
N.gd = { points = 160000000 }
done, whole, tip = S.guild_progress()
eq(done, 0, "no level: empty")
eq(tip, "GP 160,000,000", "...the points on hover")
-- the game sends 'next' again: the top of the bar is its figure
N.gd = { level = 58, points = 147830668, next = 6073667 }
done, whole, tip = S.guild_progress()
eq(whole, 147830668 + 6073667 - 141450403, "with 'next': the top is points + next")
eq(147830668 + 6073667, G.formula(59), "...which the formula agrees with")
N.gd = { level = 58, points = 147830668, next = 1000 }
done, whole = S.guild_progress()
eq(whole, 147830668 + 1000 - 141450403, "...and the game's figure wins where they differ")

print(string.format("foresee: %d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
