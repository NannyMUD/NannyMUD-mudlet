-- Load the real nannybasics.lua with stubbed Mudlet globals and render a Guild.Strigoi payload
-- (placement, gauges, text, merging, and that a squeezed pane never spills past its box).
--   luajit basics/tests/test_guild.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
Geyser = any
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return "." end
function calcFontSize() return 8, 15 end
function getEpoch() return os.time() end
function getMousePosition() return nil end
yajl = { to_string = function(t) return "{...}" end }

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
local default_dark = N.iconSet == "dark"
local default_chips = N.stackStyle == "chips"
N.iconSet = "emoji"   -- the emoji checks below; the dark set is tested on its own
N.stackStyle = "icons"   -- likewise the icon stack; chips are tested on their own

-- record what the pane widgets are given
local rec = {}
local function recorder(name)
  return setmetatable({}, { __index = function(t, k)
    if k == "echo" then return function(_, s) rec[name] = s end end
    if k == "setValue" then return function(_, v, m, s) rec[name] = { v, m, s } end end
    if k == "front" or k == "back" then return any end
    return function() return t end
  end })
end
N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt = recorder("head"), recorder("gp"), recorder("pen"), recorder("wasp"), recorder("txt")

-- the markup of an icon in its fixed slot: on a bar, and in the stack
local function bar(icon, text)
  return "<table cellspacing='0' cellpadding='0'><tr><td width='24' align='center'>" .. icon ..
    "</td><td>&nbsp;" .. text .. "</td></tr></table>"
end
local function slot(inner) return "<td width='30' align='center'>" .. inner .. "</td>" end
local function sub(n) return "<sub style='color:#e0b64a; font-weight:bold;'>" .. n .. "</sub>" end

local fails = 0
local function check(ok, msg) print((ok and "ok   " or "FAIL ") .. msg) ; if not ok then fails = fails + 1 end end

check(MudletBorders.where("nanny:guild") == nil, "no guild data yet: guild pane parked")
check(default_dark, "the dark icons are the default")
check(default_chips, "the stack as chips is the default")

N.on_event(nil, "gmcp.Guild.Strigoi")   -- gmcp table empty: v is nil, must not error
gmcp.Guild = { Strigoi = {
  str = 0, stack_size = 6, soultick = { hb = 466, guild_points = 0, combat_hb = 1 }, active = { "wasp" },
  temp = {}, form = "human", penalty = 0, next = 19588066, stack = {}, con = 0, int = 0,
  wasp = { maxhp = 120, level = 8, hp = 120, out = 1 }, dex = 0, points = 121862337, level = 56,
  damage = { "hand-to-hand", "default" } } }
N.on_event(nil, "gmcp.Guild.Strigoi")

check(N.guildName == "Strigoi", "guild name taken from the package")
check(MudletBorders.where("nanny:guild") == "c2", "guild pane placed in c2 on first message")
local c2 = {}
for _, id in ipairs({ "nanny:guild", "nanny:channels" }) do c2[#c2 + 1] = MudletBorders.byId[id] end
check(c2[1] and c2[2] and c2[1].y < c2[2].y, "guild sits above chat in c2")
check(MudletBorders.slots["nanny:guild"].title == "Strigoi", "strip titled Strigoi")
print("  head: " .. tostring(rec.head))
check(rec.gp and rec.gp[2] == 121862337 + 19588066, "GP bar max = points + next (" .. tostring(rec.gp and rec.gp[3]) .. ")")
check(rec.pen and rec.pen[3] == "Penalty  0%", "penalty label " .. tostring(rec.pen and rec.pen[3]))
check(rec.wasp and rec.wasp[3] == "Wasp L8  120/120", "wasp label " .. tostring(rec.wasp and rec.wasp[3]))
print("  txt: " .. tostring(rec.txt))
check(rec.txt and rec.txt:find("<td>0/6 &#183;&nbsp;</td><td>empty</td>", 1, true), "stack 0/6 empty")
check(rec.txt and rec.txt:find(">Str</td><td align='right'>?</td>", 1, true), "no stat changes, no base: plain ?")
check(not rec.txt:find("#6fb8e0", 1, true), "empty temp: no harvest parenthesis")

-- a later message with penalty, a stack, a stat change, a harvest gain, wasp gone
gmcp.Guild.Strigoi = { penalty = 40, stack = { "claw", "drain" }, str = 2, con = -1,
  int = 3, wasp = { out = 0, hp = 0, maxhp = 120, level = 8 }, temp = { int = 3 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.pen[3] == "Penalty  40%" and N.gPenCol == "#b03030", "penalty 40% turns red")
check(rec.wasp[3] == "Wasp: not out", "wasp not out")
check(rec.txt:find("<td>2/6 &#183;&nbsp;</td><td>&nbsp;claw&nbsp;</td>" ..
  slot("<span style='font-size:13pt;'>🩸</span>"), 1, true),
  "stack: claw as text (no icon), drain as its icon in a slot")
gmcp.Guild.Strigoi = { stack = { "acidic touch two", "shadow leeches of essence" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(slot("<span style='font-size:13pt;'>🧪</span>" .. sub(2)) ..
  slot("<span style='font-size:13pt;'>🪱</span>" .. sub(2)), 1, true),
  "variants sharing an icon carry their number")
-- the dark set: tinted glyphs, asking for the plain form of the skull
N.iconSet = "dark"
gmcp.Guild.Strigoi = { stack = { "skullburst", "acidic touch one" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(slot("<span style='font-size:14pt; color:#d8cfb8;'>☠\239\184\142</span>") ..
  slot("<span style='font-size:14pt; color:#8aa83a;'>⁂\239\184\142</span>" .. sub(1)), 1, true),
  "dark set: skull in bone, acid in rot, the number kept")
N.iconSet = "emoji"
-- the stack as chips: short names on a ground in the power's colour group
N.stackStyle = "chips"
gmcp.Guild.Strigoi = { stack = { "bane", "acidic touch one", "shadow leeches of essence", "claw" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
local function chip(ground, s)
  return "<span style='background-color:" .. ground .. "; color:#e6dcc8;'>&nbsp;" .. s .. "&nbsp;</span>"
end
check(rec.txt:find(">Stack</td><td>4/6 &#183; " .. chip("#34421a", "bane") .. " " .. chip("#34421a", "acid 1") ..
  " " .. chip("#3b2a55", "leech ess") .. " " .. chip("#333333", "claw") .. "</td>", 1, true),
  "chips: bane and acid in rot, the leech in bruise, an unknown name plain")
gmcp.Guild.Strigoi = { stack = { "extra combat damage", "a very long name nobody knows" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find("2/6 &#183; " .. chip("#5a1818", "+dmg") .. " " .. chip("#333333", "a very long n…"), 1, true),
  "extra combat damage as +dmg in blood; an unknown long name cut at 14")
N.stackStyle = "icons"
gmcp.Guild.Strigoi = { stack = { "claw", "drain" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(">Int</td><td align='right'>? <span style='color:#6fb8e0;'>(+3)</span>", 1, true),
  "harvest-only change: no guild parenthesis, harvest in its own colour")
check(rec.txt:find("? <span style='color:#70c070;'>(+2)</span>", 1, true), "no base stats yet: ? and the change")

-- base stats arrive: totals with the guild's change in parentheses, and the pane refreshes
gmcp.Char = { Status = { str = 20, con = 20, int = 18, dex = 20 } }
N.on_event(nil, "gmcp.Char.Status")
check(rec.txt:find("22 <span style='color:#70c070;'>(+2)</span>", 1, true)
  and rec.txt:find("19 <span style='color:#d06060;'>(-1)</span>", 1, true)
  and rec.txt:find(">Int</td><td align='right'>21 <span style='color:#6fb8e0;'>(+3)</span>", 1, true),
  "totals: base + change")

-- the live shape: int 9 of which 3 from harvest -> total base+9, (+6) guild, (+3) harvest
gmcp.Guild.Strigoi = { int = 9, temp = { int = 3 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(">Int</td><td align='right'>27 <span style='color:#70c070;'>(+6)</span> " ..
  "<span style='color:#6fb8e0;'>(+3)</span>", 1, true), "Int 27 (+6) (+3)")
check(rec.gp[3]:find("141,450,403", 1, true), "merged: GP total kept from the first message")

-- base (the level's starting GP) makes the bar fill within the level; the label stays cumulative
gmcp.Guild.Strigoi = { points = 121920430, base = 118958126, next = 7894907 }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.gp[1] == 121920430 - 118958126 and rec.gp[2] == 121920430 + 7894907 - 118958126,
  "GP bar fills within the level")
check(rec.gp[3] == "GP  121,920,430 / 129,815,337", "GP label cumulative " .. tostring(rec.gp[3]))

-- cooldowns: a length is learned from when a name comes and goes; the wasp and the
-- *_cast_timestamp twins are not cooldowns
local clock = 1000
getEpoch = function() return clock end
gmcp.Guild.Strigoi = { temp = {} }       -- the harvest from above wears off
N.on_event(nil, "gmcp.Guild.Strigoi")
N.sbuffs.learned.harvest = nil
local cdRec = {}
for i = 1, 8 do
  N.cRows[i] = setmetatable({}, { __index = function(t, k)
    if k == "setValue" then return function(_, v, m, s) cdRec[i] = { v, m, s } end end
    if k == "front" or k == "back" or k == "text" then return any end
    return function() return t end
  end })
end
gmcp.Guild.Strigoi = { active = { "wasp", "shift", "shift_cast_timestamp" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(N.cdShown == 1 and cdRec[1][3] == bar("🔄", "shift  0s, learning"), "one bar, shift, learning: " .. tostring(cdRec[1][3]))
clock = 1030
gmcp.Guild.Strigoi = { active = { "wasp" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(N.cd.learned.shift and N.cd.learned.shift[1] == 30, "shift learned as 30 s")
check(cdRec[1][3] == bar("🔄", "shift  ready") and cdRec[1][1] == 1 and cdRec[1][2] == 1, "shift ready, bar full")
clock = 2000
gmcp.Guild.Strigoi = { active = { "shift", "shift_cast_timestamp" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
clock = 2010
N.draw_cooldowns()
check(cdRec[1][3] == bar("🔄", "shift  20s") and cdRec[1][1] == 10 and cdRec[1][2] == 30, "ten seconds in: 20s left, bar a third full")
gmcp.Guild.Strigoi = { active = {} }
N.on_event(nil, "gmcp.Guild.Strigoi")
-- running before the session's first message: its start is unknown, so nothing is learned
N.cd.primed = false
clock = 3000
gmcp.Guild.Strigoi = { active = { "neutrino" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
clock = 3005
gmcp.Guild.Strigoi = { active = {} }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(N.cd.learned.neutrino == nil and N.cdShown == 1, "a cooldown already running at the start teaches nothing")
-- the totem: no bar, and a length learned for it earlier is not shown either
N.cd.learned.totem = { 2 }
gmcp.Guild.Strigoi = { active = { "totem", "totem_cast_timestamp" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(N.cd.on.totem == nil and N.cdShown == 1, "totem: no bar, none tracked")
N.cd.learned.totem = nil
gmcp.Guild.Strigoi = { active = {} }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(#N.cd.learned.shift == 2 and N.cd.learned.shift[2] == 10, "second timing of shift kept: 10 s")
gmcp.Guild.Strigoi = { active = { "purge_of_flesh", "shadow_curse" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(cdRec[1][3] == bar("🍖", "purge of flesh  0s, learning")
  and cdRec[2][3] == bar("🪱", "shadow curse  0s, learning"),
  "an icon found by the first word: purge, shadow")
N.iconSet = "dark"
N.draw_cooldowns()
check(cdRec[1][3] == bar("<span style='color:#d8cfb8;'>∅\239\184\142</span>", "purge of flesh  0s, learning"),
  "dark set on a bar: the glyph in bone " .. tostring(cdRec[1][3]))
N.iconSet = "emoji"
gmcp.Guild.Strigoi = { active = {} }
N.on_event(nil, "gmcp.Guild.Strigoi")

-- harvest, from the game's lines alone: a gain starts or restarts the bar, the fade ends it
local function harvest_row()
  for i = 1, N.cdShown do
    local r = cdRec[i]
    if r and r[3]:find("harvest bonus", 1, true) then return r end
  end
end
local before = N.cdShown
N.sbuffs.learned.harvest = nil
clock = 4000
N.harvest_line("fills you")
N.draw_cooldowns()
local hr = harvest_row()
check(N.cdShown == before + 1 and hr and hr[3] == bar("🌾", "harvest bonus  0s, learning"), "harvest on: a bar, learning")
check(cdRec[1][3]:find("harvest bonus", 1, true) ~= nil and N.cdGroup[1] == 1 and N.cdGroup[2] == 2,
  "buffs on top, the cooldowns after them")
clock = 4010
gmcp.Guild.Strigoi = { soultick = { total = 5 } }   -- guild data, no harvest in it
N.on_event(nil, "gmcp.Guild.Strigoi")
check(N.sbuffs.on.harvest and N.sbuffs.on.harvest.t == 4000, "guild data leaves the bar alone")
clock = 4003
N.harvest_line("fills you")
check(N.sbuffs.on.harvest.t == 4000, "the same harvest's line moments later changes nothing")
clock = 4100
N.harvest_line("empowers you")
check(N.sbuffs.on.harvest.t == 4100, "a second harvest restarts it")
clock = 4400
N.harvest_line("fades")
check(N.harvest_left() == nil, "a fade hides the bar at once")
N.harvest_finish(N.sbuffs.on.harvest)               -- no gain came after it
N.draw_cooldowns()
check(N.sbuffs.on.harvest == nil and N.sbuffs.learned.harvest[1] == 300 and N.cdShown == before,
  "the fade ends it: 300 s learned, the bar goes")
clock = 5000
N.harvest_line(nil)                                  -- "Your muscles swell..." captures nothing
clock = 5100
N.draw_cooldowns()
hr = harvest_row()
check(hr and hr[3] == bar("🌾", "harvest bonus  200s") and hr[1] == 200 and hr[2] == 300,
  "learned: the time left, the bar emptying")
-- a refresh: the fade, then a gain at once; it restarts and teaches nothing
clock = 5200
N.harvest_line("fades")
local fading = N.sbuffs.on.harvest
N.harvest_line("fills you", "The magical essence of the dead fills you, granting their power!")
N.harvest_finish(fading)
check(N.sbuffs.on.harvest and N.sbuffs.on.harvest.t == 5200 and #N.sbuffs.learned.harvest == 1,
  "refresh: a new run, nothing learned")
check(N.sbuffs.on.harvest.stats[1] == "Int", "...naming its stat")
clock = 5000
N.sbuffs.on.harvest = { t = 5000, clean = true, stats = {} }
-- a fade never seen: dropped a minute past its length, nothing learned
N.harvest_expire(5000 + 300 + 59)
check(N.sbuffs.on.harvest ~= nil, "still within the grace")
N.harvest_expire(5000 + 300 + 61)
check(N.sbuffs.on.harvest == nil and #N.sbuffs.learned.harvest == 1, "past it: dropped, nothing learned")
N.sbuffs.learned.harvest = nil
clock = 6000
N.harvest_line("fills you")
N.harvest_expire(6000 + N.HARVEST_MAX - 1)
check(N.sbuffs.on.harvest ~= nil, "unlearned: kept up to the cap")
N.harvest_expire(6000 + N.HARVEST_MAX + 1)
check(N.sbuffs.on.harvest == nil, "unlearned: dropped past the cap")
N.draw_cooldowns()

-- a squeezed pane must not draw past its box: rows that do not fit are hidden
local function tracker()
  local o = { hidden = false, y = 0, h = 0 }
  function o:show() o.hidden = false end
  function o:hide() o.hidden = true end
  function o:move(_, y) o.y = y end
  function o:resize(_, h) o.h = h end
  return o
end
N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt = tracker(), tracker(), tracker(), tracker(), tracker()
local fit = N.comps.guild.fit
fit(400, 70)                                   -- room for about three gauge rows only
local spill = false
for _, w in ipairs({ N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt }) do
  if not w.hidden and w.y + w.h > 70 then spill = true end
end
check(not spill, "squeezed guild pane: nothing visible crosses its bottom edge")
check(N.gWasp.hidden and N.gTxt.hidden, "rows that do not fit are hidden")
fit(400, 400)
check(not N.gWasp.hidden and not N.gTxt.hidden and N.gTxt.y + N.gTxt.h == 400, "given room again, all rows return and text fills to the bottom")

-- soultick as the game shows it: total, per beat, per combat beat (rounded down)
N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt = recorder("head"), recorder("gp"), recorder("pen"), recorder("wasp"), recorder("txt")
gmcp.Guild.Strigoi = { soultick = { guild_points = 89472, hb = 3728, combat_hb = 360 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find("89,472 gp &#183; 24 per beat &#183; 248 per combat beat", 1, true),
  "soultick per beat and per combat beat")
gmcp.Guild.Strigoi = { soultick = { guild_points = 0, hb = 0, combat_hb = 0 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(">Soultick</td><td>0 gp</td>", 1, true), "no beats yet: total only, no division by zero")

check(rec.txt:find(">GP/hr</td><td style='color:#b8a6e6;'>...</td>", 1, true), "no beats yet: GP/hr waits")
-- GP/hr from soultick, 1800 beats an hour
gmcp.Guild.Strigoi = { soultick = { guild_points = 89472, hb = 3728, combat_hb = 360 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(">GP/hr</td><td style='color:#b8a6e6;'>43k/hr</td>", 1, true), "89,472 gp in 3,728 beats is 43k/hr")
gmcp.Guild.Strigoi = { soultick = { guild_points = 300, hb = 1800, combat_hb = 0 } }
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find(">300/hr</td>", 1, true), "under a thousand: no k")
-- the game's present shape: total and the rates, stats as words, wasp health in percent
gmcp.Guild.Strigoi = { soultick = { total = 1978, per_heartbeat = 8, per_combat_heartbeat = 329 },
  str = "crippled", int = "exceptional", dex = "normal", con = "enhanced", wasp = { out = 1, hp = 100 } }
N.gd = {}
N.on_event(nil, "gmcp.Guild.Strigoi")
check(rec.txt:find("1,978 gp &#183; 8 per beat &#183; 329 per combat beat", 1, true), "soultick from total and rates")
check(rec.txt:find(">14k/hr</td>", 1, true), "GP/hr from the rate per beat")
check(rec.txt:find("<span style='color:#f0a8a0;'>&#8722;5</span>", 1, true), "crippled: -5, red")
check(rec.txt:find("<span style='color:#a8e0a0;'>+2</span>", 1, true), "enhanced: +2, green")
check(rec.txt:find("<span style='color:#a8e0a0;'>+5</span>", 1, true), "exceptional: +5")
check(N.harvest_stat("The magical essence of the dead fills you, granting their power!") == "Int", "int's harvest line")
check(N.harvest_stat("The essence of the dead fades.") == nil, "the fade names no stat")
check(rec.txt:find("<span style='color:#8a8496;'>0</span>", 1, true), "normal: 0")
check(select(1, N.stat_word("dazzling")) == "dazzling", "a word off the scale shows as itself")
check(rec.wasp[1] == 100 and rec.wasp[2] == 100 and rec.wasp[3] == "Wasp  100%", "wasp health in percent")
check(rec.pen[3] == "Penalty: not sent", "no penalty sent: said so, not 0%")
gmcp.Guild.Strigoi = { soultick = { guild_points = 300, hb = 1800, combat_hb = 0 } }

-- the score card: paragon level from (exp + needexp - baseexp), the live payload of plvl 20
N.stTitle, N.stXp, N.stTxt = recorder("stTitle"), recorder("stXp"), recorder("stTxt")
N.status({ level = 19, exp = 16007908, baseexp = 431524, needexp = 5423616, name = "Testchar",
  guild = "Strigoi", race = "human", gold = 1, qp = 1 })
check(rec.stTitle:find("Level 19 &#183; Paragon 20 &#183; Strigoi &#183; human", 1, true), "paragon 20 on the subtitle")
local keepG, keepSG = N.guildName, N.stripG
N.guildName, N.stripG = nil, { Cthulhu = {} }
N.status({ level = 19, exp = 426113, name = "Testchar" })
check(rec.stTitle:find(">Level 19 &#183; Paragon 20 &#183; Cthulhu</span>", 1, true), "no guild or race sent: the guild from its package, no ?")
N.stripG = {}
N.status({ level = 19, exp = 426113, name = "Testchar" })
check(rec.stTitle:find(">Level 19 &#183; Paragon 20</span>", 1, true), "...nor from a package: left out")
N.guildName, N.stripG = keepG, keepSG
N.status({ level = 19, exp = 16007908, baseexp = 431524, needexp = 5423616, name = "Testchar",
  guild = "Strigoi", race = "human", gold = 1, qp = 1 })
-- to paragon 21: 21M spent and 1M left, so 22M over baseexp
check(rec.stXp[1] == 16007908 - 431524 and rec.stXp[2] == 22000000
  and rec.stXp[3] == "Paragon  15,576,384 / 22,000,000", "paragon bar " .. tostring(rec.stXp[3]))
check(not rec.stTxt:find(">NP<", 1, true), "no NP row")
check(N.lv.testchar.para == 20 and N.lv.testchar.base == 431524, "paragon level and baseexp learned")
-- past the server's 21M the need fields are left out; the target still holds
N.status({ level = 19, exp = 21781524, name = "Testchar" })
check(N.st.needexp == nil and N.st.baseexp == nil, "a whole message drops the need it no longer carries")
check(rec.stXp[3] == "Paragon  21,350,000 / 22,000,000" and N.stXpOver == false, "past 21M, short of 22M: still counting " .. tostring(rec.stXp[3]))
N.status({ level = 19, exp = 22781524, name = "Testchar" })
check(rec.stXp[1] == 22000000 and rec.stXp[2] == 22350000
  and rec.stXp[3] == "Paragon  22,000,000 reached  +350,000", "reached: fill to the target, surplus beyond " .. tostring(rec.stXp[3]))
check(rec.stTitle:find("Paragon 20", 1, true) and N.stXpOver == true, "...still Paragon 20, the surplus in gold")
N.status({ gold = 5 })
check(rec.stXp[3] == "Paragon  22,000,000 reached  +350,000", "a message without a level is merged")
-- a new session that never saw the need: the learned target still applies
N.st = {}
N.status({ level = 19, exp = 22781524, name = "Testchar" })
check(rec.stXp[3] == "Paragon  22,000,000 reached  +350,000", "a fresh session past the target still knows it")
-- taking paragon 21 spends its 21M: the base moves up, and 23M is the next target
N.status({ level = 19, exp = 22781524, baseexp = 21431524, needexp = 20650000, name = "Testchar" })
check(rec.stXp[3] == "Paragon  1,350,000 / 23,000,000" and N.stXpOver == false, "advanced: the next target, gold gone " .. tostring(rec.stXp[3]))
check(rec.stTitle:find("Paragon 21", 1, true), "...and the title says Paragon 21")
-- below paragon: NP against the level's target, learned the same way
N.status({ level = 12, exp = 1, np = 50000, neednp = 10000, basenp = 40000, name = "Lowchar" })
check(not rec.stTitle:find("Paragon", 1, true) and rec.stXp[3] == "NP  50,000 / 60,000", "below 19: an NP bar " .. tostring(rec.stXp[3]))
check(rec.stXp[1] == 10000 and rec.stXp[2] == 20000, "...filled within the level")
N.status({ level = 12, exp = 1, np = 65000, name = "Lowchar" })
check(rec.stXp[3] == "NP  60,000 reached  +5,000", "past it: reached, and the surplus " .. tostring(rec.stXp[3]))
N.status({ level = 13, exp = 1, np = 65000, name = "Lowchar" })
check(rec.stXp[3] == "XP 1", "a level not seen yet: plain XP")
-- Mudlet merges each message into gmcp: a key the server stops sending stays unless cleared
gmcp.Char = gmcp.Char or {}
gmcp.Char.Status = { level = 12, exp = 1, np = 50000, neednp = 10000, basenp = 40000, name = "Lowchar" }
N.on_event(nil, "gmcp.Char.Status")
check(gmcp.Char.Status.neednp == nil and gmcp.Char.Status.np == 50000, "once read, only the need fields are cleared from gmcp")
gmcp.Char.Status.np = 59000                     -- the next message, merged in, with no neednp
N.on_event(nil, "gmcp.Char.Status")
check(rec.stXp[3] == "NP  59,000 / 60,000", "a merged message uses the learned target, not a stale need")

-- the druid pane, from live payloads: a pet, fireflies on, barkskin on
N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt = recorder("head"), recorder("gp"), recorder("pen"), recorder("wasp"), recorder("txt")
local petRec = {}
N.gPetRows[1] = setmetatable({}, { __index = function(t, k)
  if k == "setValue" then return function(_, v, m, s) petRec = { v, m, s } end end
  return function() return t end
end })
local barkRec = {}
N.gBark = setmetatable({}, { __index = function(t, k)
  if k == "setValue" then return function(_, v, m, s) barkRec = { v, m, s } end end
  if k == "front" or k == "back" or k == "text" then return any end
  return function() return t end
end })
gmcp.Guild.Druid = { harmony = 0, arch = 0, tree = "Willow", staff = { fireflies = 1, wielded = 0, held = 1 },
  pets = { { here = 1, hp = 100, name = "Squirrel" } }, pets_max = 1, effects = {},
  barkskin = { on = 1, shimmering = 0 }, points = 30060, level = 5, wand = { held = 0 } }
N.on_event(nil, "gmcp.Guild.Druid")
check(N.guildName == "Druid" and MudletBorders.slots["nanny:guild"].title == "Druid", "pane retitled Druid")
check(rec.head:find("<b>Level 5</b> &#183; <b>Willow</b>", 1, true), "druid header: level and tree")
check(rec.txt:find("color:#555555;'>arch", 1, true), "arch dim while you are not the arch druid")
check(rec.txt:find(">Points</td><td>30,060</td>", 1, true), "points, no bar")
check(rec.txt:find("color:#70c070; font-weight:bold;'>fireflies", 1, true)
  and rec.txt:find("color:#555555;'>harmony", 1, true), "fireflies lit, harmony dim")
check(not rec.txt:find(">barkskin", 1, true), "barkskin is a bar now, not a tag")
check(barkRec[3] == "barkskin  on" and N.gBark.cdCol == "#4f7f3f",
  "barkskin already on at the first message: on, no time " .. tostring(barkRec[3]))
check(rec.txt:find(">staff</span>", 1, true) and rec.txt:find(">no wand</span>", 1, true), "gear: staff, no wand")
check(rec.txt:find(">Pets</td><td>1/1</td>", 1, true), "pets 1/1")
check(petRec[3] == "Squirrel  100%", "pet gauge " .. tostring(petRec[3]))
check(not rec.txt:find("Effects", 1, true), "no effects row while there are none")
gmcp.Guild.Druid = { arch = 1, barkskin = { on = 1, shimmering = 1 }, pets = { { here = 0, hp = 40, name = "Squirrel" } },
  effects = { "arch_druid" } }
N.on_event(nil, "gmcp.Guild.Druid")
check(rec.txt:find("color:#70c070; font-weight:bold;'>arch", 1, true), "arch lit among the buffs")
check(not rec.txt:find("Effects", 1, true), "arch_druid not repeated under Effects")
gmcp.Guild.Druid = { effects = { "arch_druid", "entangle" } }
N.on_event(nil, "gmcp.Guild.Druid")
check(rec.txt:find(">Effects</td><td>entangle</td>", 1, true), "other effects still listed")
check(N.gBark.cdCol == "#b07a20", "shimmering barkskin turns the bar amber")
-- barkskin's length is learned from on to off, then the bar empties as it wears off
clock = 5000
gmcp.Guild.Druid = { barkskin = { on = 0, shimmering = 0 } }
N.on_event(nil, "gmcp.Guild.Druid")
check(barkRec[3] == "barkskin  off" and N.buffs.learned.barkskin == nil, "off; a start not seen taught nothing")
gmcp.Guild.Druid = { barkskin = { on = 1, shimmering = 0 } }
N.on_event(nil, "gmcp.Guild.Druid")
clock = 5010
N.draw_bark()
check(barkRec[3] == "barkskin  10s, learning", "a start seen: counts up " .. tostring(barkRec[3]))
clock = 5090
gmcp.Guild.Druid = { barkskin = { on = 0, shimmering = 0 } }
N.on_event(nil, "gmcp.Guild.Druid")
check(N.buffs.learned.barkskin and N.buffs.learned.barkskin[1] == 90, "barkskin learned as 90 s")
clock = 6000
gmcp.Guild.Druid = { barkskin = { on = 1, shimmering = 0 } }
N.on_event(nil, "gmcp.Guild.Druid")
clock = 6030
N.draw_bark()
check(barkRec[3] == "barkskin  60s" and barkRec[1] == 60 and barkRec[2] == 90, "30 s in: 60 s left, bar two thirds")
check(N.cd.learned.barkskin == nil, "buffs and cooldowns are kept apart")
-- the wand's stored spells, and an Elder's gexp and place (shapes guessed from the help)
gmcp.Guild.Druid = { wand = { held = 1, spells = { "drench", "moonbeam" } }, gexp = "42%", place = 3 }
N.on_event(nil, "gmcp.Guild.Druid")
check(rec.txt:find(">wand</span>: drench, moonbeam", 1, true), "wand with its spells")
check(rec.head:find("&#183; gexp 42% &#183; #3", 1, true), "elder: gexp and place " .. tostring(rec.head))
gmcp.Guild.Druid = { wand = { held = 1, spells = { drench = 2, starfire = 1 } } }
N.on_event(nil, "gmcp.Guild.Druid")
check(rec.txt:find(">wand</span>: drench &#215;2, starfire", 1, true), "wand spells as counts")
-- the owl's report: its own chat tab; the Owl key never lands in the druid's data
local sent
local channel = N.channel
N.channel = function(v) sent = v end
gmcp.Guild.Druid.Owl = { line = "A troll arrives from the north." }
N.on_event(nil, "gmcp.Guild.Druid.Owl")
N.on_event(nil, "gmcp.Guild.Druid")   -- Mudlet raises the parent event too
check(sent and sent.channel == "Owl" and sent.text == "[Owl] A troll arrives from the north.", "owl line to the Owl tab")
check(N.gd.Owl == nil, "Owl kept out of the druid's data")
sent = nil
N.owl("A bat flutters past.")
check(sent and sent.text == "[Owl] A bat flutters past.", "owl line sent as a plain string")
N.channel = channel
gmcp.Guild.Druid.Owl = nil
check(petRec[3] == "Squirrel  40%  (away)", "pet away " .. tostring(petRec[3]))
-- the alchemy pane, from the live payload with the golem and the pelican called out
local petRec2 = {}
N.gPetRows[2] = setmetatable({}, { __index = function(t, k)
  if k == "setValue" then return function(_, v, m, s) petRec2 = { v, m, s } end end
  return function() return t end
end })
local out = { follow = 1, hp = 100, state = "out", foe = "", fighting = 0, here = 1, guiding = 0, camp = 0, chore = "" }
gmcp.Guild.Alchemy = { materials = { earth = 2056, wind = 2087, mercury = 0, water = 1290, metal = 633 },
  concoction_slots = { max = 42, held = 1 }, concoctions = { nigredo = 1 }, slots = { max = 3, out = 2 },
  minions = { golem = out, pelican = out, clockwork = { hp = 100, state = "packed" },
    mandrake = { state = "none" }, ouroboros = { hp = 100, state = "packed" },
    camel = { hp = 100, state = "packed" }, homunculus = { hp = 100, state = "packed" } } }
N.on_event(nil, "gmcp.Guild.Alchemy")
check(N.guildName == "Alchemy" and MudletBorders.slots["nanny:guild"].title == "Alchemy", "pane retitled Alchemy")
check(rec.head:find("Slots 2/3</b> &#183; Held 1/42", 1, true), "alchemy header " .. tostring(rec.head))
check(petRec[3] == "Golem  100%" and petRec2[3] == "Pelican  100%", "golem and pelican bars, in name order")
check(rec.txt:find(">Earth</td><td align='right'>2,056</td>", 1, true)
  and rec.txt:find(">Mercury</td><td align='right'>0</td>", 1, true), "materials grid")
check(rec.txt:find(">Concoctions</td><td>nigredo &#215;1</td>", 1, true), "concoctions with counts")
check(rec.txt:find(">Packed</td><td>camel</td><td align='right' style='color:#dddddd;'>100%</td>" ..
  "<td width='16'></td><td>clockwork</td>", 1, true) and rec.txt:find("<td>ouroboros</td>", 1, true),
  "packed minions two to a line, with HP")
local _, lines = rec.txt:gsub("<tr>", "")
check(lines == 3 + 1 + 2, "four packed minions take two lines (" .. lines .. " rows in all)")
check(not rec.txt:find("mandrake", 1, true), "the mandrake (none) is not listed")
gmcp.Guild.Alchemy = { minions = { camel = { hp = 30, state = "packed" }, clockwork = { hp = 60, state = "packed" } } }
N.on_event(nil, "gmcp.Guild.Alchemy")
check(rec.txt:find("<td>camel</td><td align='right' style='color:#d06060;'>30%</td>", 1, true)
  and rec.txt:find("<td>clockwork</td><td align='right' style='color:#e0a030;'>60%</td>", 1, true),
  "a hurt packed minion stands out: red below 40%, amber below 75%")
gmcp.Guild.Alchemy = { minions = { golem = { follow = 0, hp = 60, state = "out", foe = "a rat", fighting = 1, here = 0 } } }
N.on_event(nil, "gmcp.Guild.Alchemy")
check(petRec[3] == "Golem  60%  fighting a rat  (away)  (staying)", "golem fighting, away, staying: " .. tostring(petRec[3]))

-- the vampire pane, from the fields 'help vampire_gmcp' names (no live payload seen yet)
N.hp, N.sp = recorder("hp"), recorder("sp")
N.gHead, N.gTxt = recorder("head"), recorder("txt")
gmcp.Guild.Vampire = { bp = 140, maxbp = 200, gen = 4, potency = 12, age = 4560, veil = 1, celerity = 0,
  toggles = { bpinfo = 1, autosuck = 0, shape = 1, wimpy = 40, hide_shape = 0 }, hunger = "thirsty" }
N.on_event(nil, "gmcp.Guild.Vampire")
check(N.guildName == "Vampire" and MudletBorders.slots["nanny:guild"].title == "Vampire", "pane retitled Vampire")
check(rec.hp and rec.hp[3] == "BP 140/200" and N.bloodMode == true, "blood in the vitals bar: " .. tostring(rec.hp and rec.hp[3]))
check(rec.head == "<b>Gen 4</b> &#183; 140/200 BP &#183; <span style='color:#9a93b0;'>age 3d 4h</span>",
  "vampire header " .. tostring(rec.head))
check(rec.txt:find(">Potency</td><td style='color:#9a93b0;'>12</td>", 1, true), "potency on a row of its own")
local on_ = function(s) return "<span style='color:#70c070; font-weight:bold;'>" .. s .. "</span>" end
local off_ = function(s) return "<span style='color:#555555;'>" .. s .. "</span>" end
check(rec.txt:find(on_("veil") .. " &#183; " .. off_("celerity"), 1, true), "veil lit, celerity dim")
check(rec.txt:find(on_("bpinfo") .. " &#183; " .. off_("autosuck") .. " &#183; " .. on_("shape") ..
  " &#183; " .. on_("wimpy 40 bp") .. " &#183; " .. off_("hide shape"), 1, true), "toggles in order, wimpy in BP")
check(rec.txt:find(">Other</td><td>hunger thirsty</td>", 1, true), "a field the help does not name is shown")
gmcp.Guild.Vampire = { veil = false, celerity = "on", toggles = { "bpinfo", "autosuck" }, age = 75 }
N.on_event(nil, "gmcp.Guild.Vampire")
check(rec.txt:find(off_("veil") .. " &#183; " .. on_("celerity"), 1, true), "flags as true/false and on/off")
check(rec.txt:find(on_("bpinfo") .. " &#183; " .. on_("autosuck"), 1, true), "toggles as a list of what is on")
check(rec.head:find("age 1h 15m", 1, true), "age under a day: hours and minutes")
-- the game's present shape: no gen, blood age and potency as sentences, potence
N.gd = {}
gmcp.Guild.Vampire = { bp = 420, maxbp = 600, veil = 1, celerity = 0, potence = 1, toggles = { wimpy = 0 },
  potency = "Your blood is potent.", blood_age = "Your blood is young." }
N.on_event(nil, "gmcp.Guild.Vampire")
check(rec.head:find("^<b>Vampire</b> &#183; 420/600 BP"), "no gen: no 'Gen ?'")
check(rec.txt:find(on_("potence"), 1, true), "potence among the powers")
check(rec.txt:find(">Blood</td><td style='color:#9a93b0;'>Your blood is young.</td>", 1, true), "blood age as its sentence")
check(not rec.txt:find(">Other<", 1, true), "blood_age and potence are not 'other'")
gmcp.Char.Vitals = { hp = 50, maxhp = 100, sp = 20, maxsp = 40 }
N.on_event(nil, "gmcp.Char.Vitals")
check(N.bloodMode == false and rec.hp[3] == "HP 50/100" and rec.sp[3] == "SP 20/40", "Char.Vitals again: HP and SP back")

-- the Vikings pane
dofile(HERE .. "vikings.lua")
gmcp.Guild.Vikings = { effects = {}, legend = 0, level = 15, max_level = 15, progress = "", rank = "Elder Viking",
  respite = 0, skillpoints = 43, skills = { { god = "thor", level = 13, name = "berserk", ready = 0, skill = "perfect" } },
  gods = { { demand = "an iron shortsword", favour = "holds you in the highest regard", god = "thor" },
           { demand = "a boot", favour = "holds you in some regard", god = "baldur" } } }
N.on_event(nil, "gmcp.Guild.Vikings")
check(N.guildName == "Vikings" and MudletBorders.slots["nanny:guild"].title == "Vikings", "pane retitled Vikings")
check(rec.head == "<b>Elder Viking</b> &#183; L15 &#183; 43 skill points", "vikings header " .. tostring(rec.head))
check(rec.txt:find(">Thor&nbsp;</td><td><span style='color:#e0b64a;'>highest regard</span>", 1, true), "Thor's favour, highest in gold")
check(rec.txt:find("some regard</span> <span style='color:#9a93b0;'>&#183; wants</span> a boot", 1, true), "...Baldur wants a boot")
check(not rec.txt:find("berserk", 1, true), "...no skills")
gmcp.Char.Vitals = { hp = 50, maxhp = 100, sp = 20, maxsp = 40, tox = 0 }
N.on_event(nil, "gmcp.Char.Vitals")
check(rec.txt:find("color:#d04040; font-weight:bold;'>Tox 0% sober", 1, true), "Tox 0: sober, in red")
gmcp.Char.Vitals = { tox = 35 }
N.on_event(nil, "gmcp.Char.Vitals")
check(rec.txt:find("color:#6fbf4f; font-weight:bold;'>Tox 35%", 1, true), "Tox redrawn when it changes")
N.vik_points("876", "3rd")
check(rec.txt:find("876 viking points, 3rd on the toplist", 1, true), "viking points from score")
check(not rec.txt:find("respite", 1, true), "respite off: not shown")
gmcp.Guild.Vikings = { respite = 1 }
N.on_event(nil, "gmcp.Guild.Vikings")
check(rec.txt:find(">respite granted</span>", 1, true), "respite granted: shown")
local lines = N.vik_strip_lines(N.gd)
check(#lines == 3 and lines[1]:find("L15 &#183; Elder Viking", 1, true) and lines[2]:find("width='35%'", 1, true)
  and lines[2]:find("Tox 35%", 1, true), "strip: rank, then Tox as a gauge")
check(lines[3] == "<span style='color:#e0b64a;'>Thor</span> &#183; Baldur <span style='color:#9a93b0;'>some regard</span>"
  .. " &#183; <span style='color:#70c070;'>respite granted</span>", "...gods in one line, words only below the highest: " .. lines[3])
dofile(HERE .. "chatcmds.lua")
check(N.listed_cmd("vikings") == "V", "the Vikings line talks with V")

-- the Khorne pane
os.remove("./nanny_khorne_ranks.txt")
dofile(HERE .. "khorne.lua")
N.gGp = recorder("gp")
gmcp.Guild.Khorne = { armour = 18, bite = 3, bite_ready = 1, boots = 3, daemon_name = "Zzq'ar", fear = 1,
  gloves = 3, hellblade = 0, helmet = 3, next = 400, points = 1000, rank = 25, ratio = "Pleased",
  sacrifices = 3369, session = 0, skin = 3 }
N.on_event(nil, "gmcp.Guild.Khorne")
check(N.guildName == "Khorne" and MudletBorders.slots["nanny:guild"].title == "Khorne", "pane retitled Khorne")
check(rec.head == "<b>Rank 25</b> &#183; <span style='color:#e05a4a; font-weight:bold;'>Pleased</span>", "khorne header " .. tostring(rec.head))
check(rec.gp[1] == 1000 and rec.gp[2] == 1400 and rec.gp[3]:find("400 to rank 26", 1, true), "GXP gauge, base unknown: from 0")
check(rec.txt:find("3,369 <span style='color:#9a93b0;'>&#183; +0 this session", 1, true), "sacrifices, none this session yet")
check(rec.txt:find("bite ready", 1, true) and rec.txt:find("<b>18</b>", 1, true), "bite and armour")
check(rec.txt:find("color:#555555;'>hellblade</span> &#183; <span style='color:#70c070; font-weight:bold;'>fear", 1, true), "hellblade dim, fear lit")
gmcp.Guild.Khorne = { rank = 26, points = 1500, next = 600, sacrifices = 3371, bite_ready = 0 }
N.on_event(nil, "gmcp.Guild.Khorne")
check(rec.gp[1] == 100 and rec.gp[2] == 700, "a rank up: the gauge fills within the new rank: " .. tostring(rec.gp[1]) .. "/" .. tostring(rec.gp[2]))
check(rec.txt:find("+2 this session", 1, true), "two sacrifices this session")
check(N.kh_bite_html(N.gd):find("bite not ready", 1, true), "bite not ready")
local kl = N.kh_strip_lines(N.gd)
check(kl[1]:find("rank 26", 1, true) and kl[1]:find("Pleased", 1, true) and kl[2]:find("<b>+2</b>", 1, true), "strip: rank, ratio, sacrifices")
N.khEnds = nil
check(N.kh_progress(N.gd) == 100, "rank ends kept in the profile")
os.remove("./nanny_khorne_ranks.txt")

-- the Dark pane
dofile(HERE .. "dark.lua")
gmcp.Guild.Dark = { level = 200, points = 4025012, powers = { "appraise", "bladeweave" },
  progress = "Your chant surpasses that of the novices.",
  skills = { balance = 100, devotion = 90, insight = 100, patience = 100, prowess = 100 } }
N.on_event(nil, "gmcp.Guild.Dark")
check(N.guildName == "Dark" and MudletBorders.slots["nanny:guild"].title == "Dark", "pane retitled Dark")
check(rec.head == "<b>Level 200</b> &#183; 4,025,012 guild points", "dark header " .. tostring(rec.head))
check(rec.txt:find("Balance <span style='color:#d0d0d0;'>100</span> &#183; Devotion <span style='color:#e0a030;'>90</span>", 1, true),
  "skills in order, one below 100 in amber")
check(rec.txt:find(">Chant&nbsp;</td><td>Your chant surpasses that of the novices.</td>", 1, true), "the chant")
check(not rec.txt:find("bladeweave", 1, true), "...no powers")

-- The Ones
dofile(HERE .. "ones.lua")
N.st.name = "Hero"
gmcp.Guild.Ones = { link = { members = { "Bob", "Hero" } }, main = "tengu", name = "Tengu", powers = {
  { faction = "tengu", key = "weapon_spec", level = 4, status = "Active: other", title = "Iron Discipline" },
  { faction = "timelord", key = "time_walk", level = 4, status = "Ready", title = "Time Walk" },
  { faction = "painpriest", key = "enrage", level = 4, title = "Enrage" } } }
N.on_event(nil, "gmcp.Guild.Ones")
check(N.guildName == "Dark" and MudletBorders.slots["nanny:guild"].title == "Dark", "the superguild leaves the guild and its pane as they are")
local ol = N.ones_line(N.stripG.Ones)
check(ol:find("The Ones", 1, true) and ol:find("Tengu", 1, true) and ol:find("linked with</span> Bob", 1, true)
  and not ol:find("Hero", 1, true) and not ol:find("Time Walk", 1, true), "its line: faction, the link without yourself, no powers")
gmcp.Guild.Ones = { link = { members = { "Hero" } }, name = "Tengu" }
N.on_event(nil, "gmcp.Guild.Ones")
check(N.ones_line(N.stripG.Ones):find(">not linked</span>", 1, true), "only yourself in the link: not linked")
gmcp.Guild.Ones = { link = { members = { "Bob", "Hero", "Cara", "Dana" } }, name = "Tengu" }
N.on_event(nil, "gmcp.Guild.Ones")
check(N.ones_line(N.stripG.Ones):find("linked with</span> Bob, Cara, Dana", 1, true), "a link of several: all of them, but you")
local keepSt = N.st
N.st, N.guildName = {}, nil
check(N.guild_label() == nil, "the superguild is never taken for the guild")
N.st = keepSt

-- a reload over need fields an older copy left in gmcp drops them, as a restart would
gmcp.Char.Status = { level = 19, exp = 21781524, baseexp = 431524, needexp = 1431524, name = "Testchar" }
N.st = { level = 19, exp = 21781524, baseexp = 431524, needexp = 1431524, name = "Testchar" }
-- a reload restyles the kept widgets: give it stubs, not the recorders
N.stTitle, N.stXp, N.stTxt, N.hp, N.sp, N.foe = any, any, any, any, any, any
N.gHead, N.gGp, N.gPen, N.gWasp, N.gTxt = any, any, any, any, any
dofile(HERE .. "nannybasics.lua")
check(gmcp.Char.Status.needexp == nil and N.st.needexp == nil and N.st.exp == 21781524, "reload: stale need fields dropped, the rest kept")
check(N.lv.testchar.para == 21, "...and nothing learned from them")

-- the other guilds in the game's present shapes: no '?' for what is not sent
N.gHead, N.gTxt = recorder("head"), recorder("txt")
N.render_druid({ tree = "Birch", arch = 0, harmony = 0, pets = {}, barkskin = { on = 0 }, staff = { held = 1 }, wand = { held = 0 } })
check(rec.head == "<b>Birch</b>" and not rec.txt:find(">Points<", 1, true), "druid with no level or points: neither shown")
N.render_dark({ level = 12, points = 864, blessing = 1, runes = { "balance" }, solid_balance = 2,
  blade_runes = { "dark fire" }, skills = { prowess = 40 }, free_points = 14, next_points = 900 })
check(rec.head:find("blessed", 1, true), "dark: blessed in the header")
check(rec.txt:find(">Runes&nbsp;</td><td>balance &#183; solid balance &#215;2</td>", 1, true), "dark: runes on you")
check(rec.txt:find(">Blade&nbsp;</td><td>dark fire</td>", 1, true), "dark: runes on the blade")
check(rec.txt:find("14 to spend &#183; 900 to the next level", 1, true), "dark: points to spend and to the next level")
N.render_vikings({ rank = "Raider", gods = {}, skillpoints = 3, respite = 0, effects = {} })
check(not rec.head:find("L?", 1, true), "vikings with no level: no 'L?'")

-- cooldown bars without the game's 'active': a power sent, the SP drops, a bar for its learned length
N.guildName, N.activeSent, N.cd.on = "Strigoi", false, {}
local keepLearned = N.cd.learned
N.cd.learned = { shift = { 76 }, shadow_curse = { 112 }, shadow_leeches = { 60 }, purge_of_flesh = { 322 } }
check(N.cd_key("shift") == "shift", "cd key: the power's own name")
check(N.cd_key("purge") == "purge_of_flesh", "cd key: the first word when only one fits")
check(N.cd_key("shadow curse bob") == "shadow_curse", "cd key: the second word when two share the first")
check(N.cd_key("shadow") == nil and N.cd_key("say hi") == nil, "cd key: none when it cannot tell")
clock = 9000
N.cd_vitals({ sp = 200 })
N.cd_sent("shadow curse")
N.cd_vitals({ sp = 205 })
check(N.cd.on.shadow_curse == nil, "SP rising: not yet")
N.cd_vitals({ sp = 170 })
check(N.cd.on.shadow_curse and N.cd.on.shadow_curse.t == 9000, "SP dropping after the send: the bar starts")
N.cd_sent("shift")
clock = 9010
N.cd_vitals({ sp = 150 })
check(N.cd.on.shift == nil, "the drop came too late after the send: no bar")
N.cd_expire(9000 + 111)
check(N.cd.on.shadow_curse ~= nil, "still running before its length")
N.cd_expire(9000 + 112)
check(N.cd.on.shadow_curse == nil and #N.cd.learned.shadow_curse == 1, "ended at its length, nothing learned")
N.activeSent = true
N.cd_vitals({ sp = 200 }) ; N.cd_sent("shift") ; N.cd_vitals({ sp = 100 })
check(N.cd.on.shift == nil, "while the game sends 'active', the sends start nothing")
N.cd.learned, N.cd.on, N.activeSent = keepLearned, {}, nil

-- forgetting a learned length
N.sbuffs.learned.harvest = { 12, 15 }
N.cd_cmd("forget harvest bonus")
check(N.sbuffs.learned.harvest == nil, "cd forget: the harvest's length dropped, named as its bar shows it")

-- the party as Party.Info: gauges from hp and maxhp, an empty map clears the members
N.partyBox = any
N.partyRows = { { name = recorder("pName"), hp = recorder("pHp"), sp = recorder("pSp") } }
gmcp.Party = { Info = { name = "UNNAMED", members = { { name = "Bob", level = 12, hp = 50, maxhp = 200,
  sp = 30, maxsp = 60, leader = 1, following = 0, never = 0, here = 1 } } } }
N.on_event(nil, "gmcp.Party.Info")
check(rec.pName == "Bob  (leader)", "Party.Info: a member's row")
check(rec.pHp[1] == 25 and rec.pHp[3] == "HP 50", "HP gauge from hp and maxhp")
check(rec.pSp[1] == 50, "SP gauge from sp and maxsp")
check(gmcp.Party.Info.members == nil, "members cleared after reading, so an empty map shows no party")
check(table.concat(N.WANT, ","):find("Party 1", 1, true), "Party asked for")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
