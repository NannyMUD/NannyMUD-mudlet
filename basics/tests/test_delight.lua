-- The turkish delight bar against stubbed Mudlet globals: cooldown bracket, heal read, guess.
--   luajit basics/tests/test_delight.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
Geyser = any
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return "." end
function calcFontSize() return 8, 15 end
function getMousePosition() return nil end
yajl = { to_string = function() return "{...}" end }

local clock = 1000
function getEpoch() return clock end
function tempRegexTrigger() return 1 end
function killTrigger() end
local pending
function tempTimer(_, fn) pending = fn return 1 end
local said = {}
function cecho(s) said[#said + 1] = s end
table.save = nil

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
local DL = N.delight
DL.last, DL.lo, DL.hi, DL.bites = nil, nil, nil, {}

local fails = 0
local function check(ok, msg) print((ok and "ok   " or "FAIL ") .. msg) ; if not ok then fails = fails + 1 end end

local EAT = "You eat your turkish delight."
local TOO_SOON = "You are still filled with ecstasy from your last bite."
local function vit(hp, sp) N.delight_vitals({ hp = hp, maxhp = 244, sp = sp, maxsp = 244 }) end
-- send the bite, the vitals jump (before or after the text), the reader fires
local function bite(hp0, sp0, hp1, sp1, after)
  vit(hp0, sp0)
  N.delight_sent()
  if not after then vit(hp1, sp1) end
  N.delight_line(EAT)
  if after then vit(hp1, sp1) end
  if pending then local f = pending ; pending = nil ; f() end
end

check(not N.cd_wanted(), "never eaten: no bar")
N.delight_line(TOO_SOON)
check(DL.lo == nil, "a refusal with no bite seen teaches nothing")

bite(194, 103, 244, 244)
check(DL.last == clock and #DL.bites == 0, "the first bite starts the clock; its wait is unknown, so no sample")
check(N.cd_wanted(), "the bar appears")

clock = clock + 600
N.delight_line(TOO_SOON)
check(DL.lo == 600 and DL.last == clock - 600, "refused at 600 s: longer than that, clock not restarted")

clock = clock + 3000
bite(194, 103, 244, 244)
check(DL.hi == 3600, "a bite at 3600 s: at most that")
local b = DL.bites[1]
check(b and b.e == 3600 and b.heal == 141 and not b.exact, "both full: 141 is a floor (the SP gain)")

clock = clock + 1800
bite(100, 50, 180, 130, true)
b = DL.bites[2]
check(b and b.e == 1800 and b.heal == 80 and b.exact, "neither full: exact, read from vitals that came after the text")

clock = clock + 2400
bite(150, 20, 244, 130)
b = DL.bites[3]
check(b and b.heal == 110 and b.exact, "HP full, SP not: the SP gain is exact")

-- guesses from the bites: floors at or before, exact ceilings at or after
local lo, hi = N.delight_guess(2000)
check(lo == 80 and hi == 110, "at 2000 s: at least the 1800 s bite, at most the exact 2400 s one")
lo, hi = N.delight_guess(4000)
check(lo == 141 and hi == nil, "at 4000 s: only a floor")
lo, hi = N.delight_guess(100)
check(lo == nil and hi == 80, "before every bite: only a ceiling")

-- a bite that is late is not contradicted; one earlier than the floor drops the stale floor
DL.lo = 3000
clock = clock + 1000
bite(100, 100, 150, 150)
check(DL.lo == nil and DL.hi == 1000, "a bite at 1000 s drops a refusal floor of 3000 s")

-- a bite while full heals nothing seen: no sample
local n = #DL.bites
clock = clock + 3000
bite(244, 244, 244, 244)
check(#DL.bites == n, "a bite while full records nothing")

-- the bar draws in every state without an error
N.comps.cooldowns, N.tStored = { box = any }, any
for _, st in ipairs({ { lo = nil, hi = nil }, { lo = 600, hi = nil }, { lo = 600, hi = 3600 }, { lo = 3598, hi = 3600 } }) do
  DL.lo, DL.hi = st.lo, st.hi
  for _, dt in ipairs({ 10, 2000, 5000 }) do
    DL.last = clock - dt
    check(pcall(N.draw_cooldowns), string.format("bar draws: lo %s, hi %s, %d s in", tostring(st.lo), tostring(st.hi), dt))
  end
end
pcall(N.delight_cmd, "")
check(said[#said] and said[#said]:find("after"), "bare 'nanny delight' lists the bites")

-- hiding a Strigoi bar by its shown name
N.cd.learned.purge_of_flesh = { 30 }
N.cd_cmd("hide purge of flesh")
check(N.cdHidden.purge_of_flesh, "'nanny cd hide purge of flesh' hides it")
N.cd_cmd("hide nosuch")
check(not N.cdHidden.nosuch, "an unknown name is refused")
N.cd_cmd("show purge of flesh")
check(not N.cdHidden.purge_of_flesh, "'show' brings it back")

N.delight_cmd("forget")
check(DL.last == nil and #DL.bites == 0 and not N.cd_wanted(), "forget wipes it")

print(string.format("test_delight: %d failure(s)", fails))
os.exit(fails == 0 and 0 or 1)
