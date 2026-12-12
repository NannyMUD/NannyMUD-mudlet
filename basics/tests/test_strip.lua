-- The vitals styles: the real nannybasics.lua and strip.lua against fake widgets.
--   luajit basics/tests/test_strip.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return os.getenv("TEMP") or "." end
function calcFontSize() return 8, 15 end
function getEpoch() return os.time() end
function getMousePosition() return nil end
yajl = { to_string = function() return "{...}" end }
-- the strip is the default; these checks start from classic, chosen earlier
do local fh = io.open(getMudletHomeDir() .. "/nanny_vitals.txt", "w") ; fh:write("classic\n") ; fh:close() end

-- fake widgets: each remembers its text, value, place and whether it is shown
local made = {}
local function widget(o)
  local w = { o = o, shown = true }
  setmetatable(w, { __index = function() return function() end end })
  function w:echo(s) self.text = s end
  function w:setValue(v, m, s) self.v, self.m, self.label = v, m, s end
  function w:move(x, y) self.x, self.y = x, y end
  function w:resize(a, b) self.w, self.h = a, b end
  function w:show() self.shown = true end
  function w:hide() self.shown = false end
  function w:setToolTip(t) self.tip = t end
  function w:setStyleSheet(s) self.css = s end
  function w:setClickCallback(f) self.click = f end
  if o and o.name then made[o.name] = w end
  return w
end
local function gauge(o)
  local g = widget(o)
  g.front, g.back, g.text = widget({}), widget({}), widget({})
  g.text.setToolTip = function(self, t) g.tip = t end
  return g
end
Geyser = setmetatable({ Container = { new = function(_, o) return widget(o) end },
  Label = { new = function(_, o) return widget(o) end },
  Gauge = { new = function(_, o) return gauge(o) end } }, { __index = function() return any end })

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
os.remove(getMudletHomeDir() .. "/nanny_vitals_rose.txt")
local sent = {}
send = function(c) sent[#sent + 1] = c end
dofile(HERE .. "banner.lua")
dofile(HERE .. "strip.lua")
dofile(HERE .. "foresee.lua")
local S = N.strip

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function has(s, part, what) eq(type(s) == "string" and s:find(part, 1, true) ~= nil, true, what) end

eq(S.style, "classic", "classic when it was chosen")
eq(S.box, nil, "...and the strip is not even made")

-- the foe's exact health, in the classic gauge too
N.foe_show({ name = "orc guard", shape = "good", health = 62.45 })
eq(made.NannyFoe.v, 62.45, "the foe gauge takes the game's own percent")
has(made.NannyFoe.label, "orc guard: good (62%)", "...and shows it")
N.foe_show({ name = "rat", shape = "poor" })
eq(made.NannyFoe.v, 35, "without one, the shape still gives a guess")

S.cmd("strip")
eq(S.style, "strip", "'nanny vitals strip' switches")
eq(made.NannyFoe.shown, false, "...the classic gauges hide")
eq(S.box.shown, true, "...the strip shows")
eq(N.comps.vitals.hint_h, S.height(), "...and the pane asks for the strip's height")

N.on_event(nil, "gmcp.Char.Vitals")
gmcp.Char = { Vitals = { hp = 168, maxhp = 202, sp = 64, maxsp = 202, tox = 3, full = 40, soak = 0 },
  Status = { name = "Hero", level = 12, guild = "Strigoi", race = "elf", exp = 5000, np = 150,
    neednp = 50, basenp = 100, gold = 1 },
  Foe = { name = "orc guard", shape = "good", health = 62.45 } }
N.on_event(nil, "gmcp.Char.Vitals")
N.on_event(nil, "gmcp.Char.Status")
N.on_event(nil, "gmcp.Char.Foe")
has(S.hp.label, "168 / 202", "HP with its figures")
eq(S.hp.v, 168, "...and its value")
has(S.sp.label, "64 / 202", "SP likewise")
has(S.name.text, "Hero", "the name by the input")
has(S.name.text, "L12 &#183; Strigoi", "...with level and guild")
eq(S.xp.v, 50, "the thin XP bar counts NP within the level")
eq(S.xp.m, 100, "...against what the level takes")
has(S.xp.tip, "NP 150 / 200", "...the figures on hover")
has(S.foeName.text, "orc guard", "the foe by name")
has(S.foeName.text, "&#183; good", "...its shape beside it")
eq(S.foe.label, "", "...not on the gauge")
has(S.foeName.text, "62.5%", "...with its exact health")
N.killfx = { fight_html = function() return "+70 XP" end }
S.draw_foe()
has(S.foe.label, "<td align='right'><b>+70 XP", "the fight's XP at the gauge's right end")
N.killfx = nil
S.draw_foe()
eq(S.foe.v, 62.45, "...on its gauge")
has(S.bodyG[1].label, "Tox 3", "the body gauges")
has(S.bodyG[1].tip, "Tox 3%", "...the whole on hover")
eq(#S.bodyG, 3, "three body gauges: tox, full, soak")
-- an older copy's fourth gauge (weight) after an update: hidden, the rest spread again
local old = { widget({}), widget({}), widget({}), widget({}) }
N.body_trim(old)
eq(#old, 3, "an older copy's extra gauge is dropped")
eq(old[2].x, "33.333333333333%", "...the rest spread over the row")
-- a reload over a score card an older copy built with four gauges
N.stBody = N.stBody or widget({})
N.stBodyG = { gauge({}), gauge({}), gauge({}), gauge({}) }
local okReload, errReload = pcall(dofile, HERE .. "nannybasics.lua")
eq(okReload, true, "a reload over an older score card: " .. tostring(errReload))
eq(#N.stBodyG, 3, "...its weight gauge dropped")
eq(S.body.y < S.hp.y and S.body.x > S.name.x, true, "...beside the name, not with the foe")
eq(S.foe.h, S.hp.h, "the foe gauge is as tall as HP")
eq(S.sess and S.sess.shown, true, "...the session under it")
has(S.sess.text, " XP &#183; ", "...XP gained and per hour")
has(S.sess.tip, "this session: ", "...and since when, on hover")
eq(S.sess.y > S.foe.y and S.sess.x == S.foe.x, true, "...placed under the foe")
eq(S.gxp.shown, false, "no guild yet: no guild bar")
eq(S.mid.shown, false, "...and no guild column")

gmcp.Guild = { Simyarin = { confidence = "total", school = "enchanters", spells = {} } }
N.on_event(nil, "gmcp.Guild.Simyarin")
has(S.sess.text, "confidence</span> <span style='color:#b8a6e6;'>total", "Simyarin: confidence on the session row")
has(S.sess.text, " XP &#183; ", "...beside the session's XP")
eq(S.sess.shown, true, "...which stays under the foe")
eq(N.guildName, nil, "...and no guild pane is made for it")
N.stripG.Simyarin = nil
gmcp.Guild = { Cthulhu = { mythos_level = 20, sanity = "almost completely sane", spells = { "Shrivelling" } } }
N.on_event(nil, "gmcp.Guild.Cthulhu")
has(S.sess.text, "mythos</span> <span style='color:#b8a6e6;'>20</span> <span style='color:#6a6478;'>&#183;</span> "
  .. "<span style='color:#b8a6e6;'>almost completely sane", "Cthulhu: mythos level and sanity on the session row")
eq(N.guildName, nil, "...no guild pane either")
N.stripG.Cthulhu = nil

-- the level costs as 'foresee' printed them
N.foresee.cost[56], N.foresee.cost[57] = 1000, 2000
gmcp.Guild = { Strigoi = { level = 56, form = "human", points = 1500, wasp = { out = 1, hp = 75 },
  str = "normal", dex = "normal", con = "normal", int = "normal" } }
N.on_event(nil, "gmcp.Guild.Strigoi")
eq(S.mid.shown, true, "a guild: its column shows")
has(S.mid.text, "L56 &#183; human", "...level and form")
has(S.mid.text, "wasp 75%", "...the wasp")
local cols = S.wh[1] - (S.rose and S.rose_w() or 0)
eq(S.mid.w < math.floor(cols * S.MID_MAX), true, "...in a column no wider than its lines want")
eq(S.mid.w >= S.mid_need(S.mid.text), true, "...yet wide enough for them")
eq(S.mid.w, math.max(S.MID_MIN_PX, S.mid_step(S.mid_need(S.mid.text))), "...however wide the strip")
eq(S.foe.x, S.mid.x + S.mid.w + S.GAP, "...the foe's column takes the rest")
eq(S.mid_need("<div style='font-size:9pt;'><div>abc</div><div><table><tr><td width='70'></td></tr></table></div></div>"),
  98, "the width guess: the widest line, its cells and fixed widths")
local sess = S.sess
eq(sess.shown, false, "a Strigoi: the session row steps aside")
S.sess = nil                       -- a Strigoi from the start never made the session row
S.fit(S.wh[1], S.wh[2])
eq(S.rot and S.rot.shown, true, "...the combat row shows under the foe")
S.sess = sess

-- the strip's default height makes room for the guild card's lines, and only grows
local function lines_html(n)
  local t = {}
  for i = 1, n do t[i] = "line " .. i end
  return "<div style='font-size:9pt;'><div>" .. table.concat(t, "</div><div>") .. "</div></div>"
end
S.fit_lines(lines_html(7))
eq(S.midLines, 7, "the guild card's lines are counted")
eq(S.height(), 7 * N.lh() + S.MID_PAD, "...and the strip is tall enough for them")
S.fit_lines(lines_html(3))
eq(S.midLines, 7, "fewer lines later: the height stays")
S.midLines = nil
eq(S.height(), math.floor(N.lh() * 1.4) + 2 * S.GH + 2 * S.THIN + 5 * S.GAP, "few lines: the gauges' own height")

-- the cards can be left out, and the others take their room
local W, H = S.wh[1], S.wh[2]
local cols0 = W - (S.rose and S.rose_w() or 0)
S.cmd("foe off")
eq(S.foe.shown or S.foeName.shown, false, "foe off: the foe card goes")
eq(S.rot.shown, false, "...with the combat row")
eq(S.foeAt, nil, "...and nothing plays on it")
eq(S.mid.x + S.mid.w, cols0, "...the guild column reaches the rose")
S.cmd("guild off")
eq(S.mid.shown, false, "guild off: the guild card goes too")
eq(S.hp.w, cols0 - 2 * S.GAP, "...yours takes the whole strip")
S.cmd("foe on")
eq(S.foe.shown, true, "foe on: back")
eq(S.foe.x, math.floor(cols0 * 0.5) + S.GAP, "...beside yours, half and half")
S.cmd("guild on")
eq(S.mid.shown, true, "guild on: back")
eq(S.foe.x, S.mid.x + S.mid.w + S.GAP, "...in its old place")
S.set_card("rose", false)
eq(S.foe.x + S.foe.w, W - S.GAP, "rose off from the settings: the foe column takes its room")
S.set_card("rose", true)
-- narrow: the guild column, then yours, give way before the foe's is too small
S.fit(900, H)
eq(S.foe.w + 2 * S.GAP >= S.FOE_MIN, true, "a narrow strip still leaves the foe its least")
eq(S.mid.w >= S.MID_SQUEEZE, true, "...the guild column squeezed no further than its least")
S.fit(W, H)

-- the vials of panaceum, counted
N.panaN = false
N.strip.draw()
eq(S.mid.text:find("panaceum", 1, true), nil, "panaceum: nothing shown before anything is known")
local later
local oldTimer = tempTimer
tempTimer = function(_, f) later = f ; return 1 end
N.pana_head() ; N.pana_inv("Eight")
later()
has(S.mid.text, "<b>8</b> panaceum", "the inventory's count shows by the wasp")
N.pana_made()
has(S.mid.text, "<b>9</b> panaceum", "...one more when a blow makes one")
has(S.mid.text, "#ffd850", "...the chip flashing gold")
has(S.mid.text, "+1", "...with the gain beside it")
for _ = 1, N.PANA_FRAMES do later() end
eq(S.mid.text:find("+1", 1, true), nil, "...faded away after its frames")
has(S.mid.text, "#3a2e14", "...back to the chip's own colour")
N.pana_used() ; N.pana_used()
has(S.mid.text, "<b>7</b> panaceum", "...one less for each quaffed")
N.pana_head()
later()
has(S.mid.text, "<b>0</b> panaceum", "an inventory without vials: none")
N.pana_head() ; N.pana_inv("A")
later()
has(S.mid.text, "<b>1</b> panaceum", "'A vial of panaceum': one")
N.pana_login()
has(S.mid.text, "<b>0</b> panaceum", "a new login: none, whatever the last session had")
N.panaN = false
N.pana_login()
eq(N.panaN, false, "...and a character never seen with any stays without the chip")
N.pana_set(1)
tempTimer = oldTimer
eq(S.gxp.shown, true, "...and the guild bar")
eq(S.gxp.v, 500, "...counting GP within the level")
eq(S.gxp.m, 1000, "...against what the level takes")
has(S.mid.text, "<b>STR</b> 0", "a card per stat, unchanged ones too")
eq(S.harv == nil or not S.harv.shown, true, "no harvest: no harvest bar")
has(S.mid.text, "<b>harvest</b> &#183; not on", "...but at L56 a line saying none is on")
eq(S.alertKind, "missing", "...and the column pulses")
N.gd.level = 15
S.draw()
eq(S.mid.text:find("harvest", 1, true), nil, "below L16, where there is no harvest yet: no line")
eq(S.alertKind, nil, "...and no pulse")
eq(S.mid.css, S.mid_css(), "...the column's own look back")
N.gd.level = 56

-- a harvest: a line and a thin bar count it down
N.sbuffs.learned.harvest = { 100 }
gmcp.Guild.Strigoi = { str = "hindered", dex = "enhanced" }
N.harvest_line("fills you")
N.harvest_line(nil, "You look lighter, your movements silent like the shadows!")
N.on_event(nil, "gmcp.Guild.Strigoi")
has(S.mid.text, "<b>STR</b> &#8722;1", "a guild loss on its card")
has(S.mid.text, "#4a1c1c", "...in red")
has(S.mid.text, "<b>DEX</b> +", "a gain on its card")
has(S.mid.text, "<b>harvest</b> Dex &#183; 1:40", "the harvest: what it gave and the time left")
has(S.mid.text, "<td width='70' bgcolor='#2f6f9a'></td>", "...a bar in the line, full at the start")
eq(S.mid.text:find("#1c2e3c", 1, true), nil, "...with nothing yet worn off")
eq(S.harv == nil or not S.harv.shown, true, "...and no widget under the text")
N.sbuffs.on.harvest.t = N.sbuffs.on.harvest.t - 40
S.draw()
has(S.mid.text, "1:00", "...counting down")
has(S.mid.text, "<td width='42' bgcolor='#2f6f9a'></td><td width='28' bgcolor='#1c2e3c'>", "...and emptying")
eq(S.alertKind, nil, "a minute left: no pulse yet")
N.sbuffs.on.harvest.t = N.sbuffs.on.harvest.t - 1
S.draw()
eq(S.alertKind, "ending", "...under a minute: the ending pulse")
eq(S.mid.css, S.mid_css(), "...which leaves the column's own look alone")
S.alertT0 = getEpoch() - S.ALERT_PERIOD / 2
S.alert_frame()
has(S.mid.text, "color:#ffbe46;'><b>harvest</b>", "...at its height the line is amber")
has(S.mid.text, "bgcolor='#ffbe46'", "...and so is its bar")
N.sbuffs.learned.harvest = nil
S.draw()
has(S.mid.text, "learning", "a length not learned yet says so")
eq(S.alertKind, nil, "...and nothing pulses, the time left being unknown")
N.harvest_line("fades")
eq(S.mid.text:find("2f6f9a", 1, true), nil, "the harvest fades: the bar goes")
has(S.mid.text, "<b>harvest</b> &#183; not on", "...and its line says none is on")
eq(S.alertKind, "missing", "...pulsing")

-- the Strigoi's row under the foe: the rotation and experience per hour
eq(S.rot and S.rot.shown, true, "a Strigoi gets a row under the foe")
eq(S.foe.h, S.hp.h, "...and the foe gauge gives up its second row for it")
has(S.rot.text, "Rotation: none set", "the rotation's line")
gmcp.Guild.Strigoi = { soultick = { total = 12000, per_heartbeat = 10, per_combat_heartbeat = 1200 } }
local savedEpoch, savedX0, savedT0, savedExp = getEpoch, N.xp0, N.xpT0, N.st.exp
getEpoch = function() return 3600 end
N.xp0, N.xpT0, N.st.exp = 1000, 0, 51000
N.on_event(nil, "gmcp.Guild.Strigoi")
has(S.mid.text, "1,200 gp/beat", "guild points per combat beat, in the guild's column")
eq(S.rot.text:find("gp/beat", 1, true), nil, "...not under the foe")
has(S.rot.text, "50k XP/hr", "under the foe: experience per hour this session")
getEpoch, N.xp0, N.xpT0, N.st.exp = savedEpoch, savedX0, savedT0, savedExp
-- what the score card had: on hover over the name
local savedSt = N.st
N.st = { name = "Testchar", race = "elf", gold = 12345, qp = 40, str = 20, dex = 18, con = 21, int = 19 }
eq(S.name_tip(), "elf\nGold 12,345\nQP 40\nStr 20  Dex 18  Con 21  Int 19", "the name's tooltip: race, gold, QP, stats")
N.st = savedSt
N.rot.saved.variants.test, N.rot.saved.current = { "claw", "drain" }, "test"
N.rot_draw()
has(S.rot.text, "next: claw", "...the next power once a list is set")
local mode = N.rot.saved.mode
S.rot.click({ button = "LeftButton" })
eq(N.rot.saved.mode ~= mode, true, "a click on it steps the mode")
N.rot.saved.mode, N.rot.saved.variants.test, N.rot.saved.current = mode, nil, nil

N.foe_show({})
has(S.foeName.text, "no foe", "the fight over: no foe")
eq(S.foe.v, 0, "...an empty gauge")

-- the compass rose at the right end
eq(S.rose, true, "the rose is on from the start")
S.cmd("rose off")
S.fit(1000, 90)
S.room({ num = 5, exits = { north = 6, east = 0, up = 7 } })
eq(S.roseCells.north.shown, false, "...and shows nothing while off")
S.cmd("rose on")
eq(S.rose, true, "'nanny vitals rose on' turns it on")
S.fit(1000, 90)
local cell = S.roseCells.north
eq(cell.shown, true, "the north cell shows")
eq(cell.text, "N", "...labelled")
eq(cell.x >= 1000 - S.rose_w(), true, "...at the strip's right end")
eq(S.foe.x + S.foe.w <= 1000 - S.rose_w(), true, "...and the fight column makes room for it")
eq(S.div.shown and S.div.x, 1000 - S.rose_w(), "...behind a thin line")
cell.click()
eq(sent[#sent], "north", "clicking a cell walks there")
eq(S.roseCells.east.text, "E", "an exit not on the map yet is shown too")
eq(S.roseCells.west.text, "", "a direction without an exit is blank")
eq(S.roseCells.x1.text, "Up", "up stands beside the rose")
eq(S.roseCells.x2.shown, false, "...with nothing below it")
eq(S.roseCells.cap1.shown, false, "no exit into another area: no caption")
-- some rooms send their exits as a bare list of directions
S.room({ num = 5, exits = { "east", "out" } })
eq(S.roseCells.east.text, "E", "exits as a list: east on the rose")
eq(S.roseCells.cap1.text, "out", "...out beside it")
eq(S.roseCells.cap2.shown or S.roseCells.x1.shown, false, "...and no '1' or '2'")
S.room({ num = 5, exits = { north = 6, up = 7, ["enter tent"] = 8 } })
eq(S.roseCells.cap1.text, "enter tent", "a special exit gets a caption")
has(S.roseCells.cap1.css, "#a070e0", "...in purple")
eq(S.roseCells.x1.text, "Up", "...while up stays beside the rose")
eq(S.roseCells.x2.shown, false, "...alone")
S.roseCells.cap1.click()
eq(sent[#sent], "enter tent", "...and a click on it goes")
S.room({ num = 5, exits = { north = 6, east = 0, up = 7 } })

-- an exit into another area: a caption with its name, left of the rose
elro = {}
roomExists = function() return true end
getRoomArea = function(id) return id == 9 and 2 or 1 end
getRoomAreaName = function(a) return a == 2 and "Darkwood" or "Town" end
getRoomName = function() return "a room" end
local w0 = S.rose_w()
S.room({ num = 5, exits = { north = 9, south = 6 } })
eq(S.roseCells.cap1.shown, true, "an exit into another area gets a caption")
has(S.roseCells.cap1.text, "Darkwood", "...naming the area")
eq(S.rose_w(), w0, "...and the rose keeps its width")
eq(S.roseCells.cap1.x < S.roseCells.northwest.x, true, "...left of the rose")
eq(S.roseCells.cap1.y, S.roseCells.north.y, "...on the row of its direction")
eq(S.foe.x + S.foe.w <= 1000 - S.rose_w(), true, "...and the fight column makes room")
S.roseCells.cap1.click()
eq(sent[#sent], "north", "clicking the caption walks there")
S.room({ num = 5, exits = { south = 6 } })
eq(S.roseCells.cap1.shown, false, "the next room without one drops it")
eq(S.rose_w(), w0, "...the rose still the same width")
getRoomAreaName = function(a) return a == 2 and "The Very Long Forest of Names" or "Town" end
S.room({ num = 5, exits = { north = 9 } })
has(S.roseCells.cap1.text, "…", "a long area name is cut to fit")
has(S.roseCells.cap1.tip, "The Very Long Forest of Names", "...and whole on hover")
-- exits the room does not list, from the map: a purple caption each; several commands all go
getSpecialExitsSwap = function() return { ["climb mountain"] = 12, ["open door;;enter"] = 13, south = 6 } end
S.room({ num = 5, exits = { south = 6 } })
local caps = {}
for i = 1, 3 do local c = S.roseCells["cap" .. i] ; if c.shown then caps[c.text] = c end end
eq(caps["climb mountain"] ~= nil, true, "a hidden exit the map knows gets a caption")
has(caps["climb mountain"] and caps["climb mountain"].css, "#a070e0", "...in purple")
has(caps["climb mountain"] and caps["climb mountain"].tip, "not listed", "...saying where it comes from")
eq(caps["→ a room"] ~= nil, true, "one taken by several commands names where it leads")
has(caps["→ a room"] and caps["→ a room"].tip, "open door, enter", "...and lists the commands on hover")
caps["→ a room"].click()
eq(sent[#sent - 1] .. "/" .. sent[#sent], "open door/enter", "...and a click sends each")
eq(caps.south, nil, "an exit the room lists is not doubled")
-- a right-click on one offers to delete it from the map
local menu, deleted
MudletBorders.popup, elro.delete_edge = function(items) menu = items end, function(a, b)
  deleted = a .. ">" .. b
  getSpecialExitsSwap = function() return { ["open door;;enter"] = 13, south = 6 } end
end
local savedGmcp = gmcp
gmcp = { Room = { Info = { num = 5, exits = { south = 6 } } } }
local nsent = #sent
caps["climb mountain"].click({ button = "RightButton" })
eq(#sent, nsent, "a right-click on a map exit sends nothing")
has(menu and menu[1][1], "Delete from the map", "...and offers to delete it")
menu[1][2]()
eq(deleted, "5>12", "...which deletes the edge from this room to its room")
local left = {}
for i = 1, 3 do local c = S.roseCells["cap" .. i] ; if c.shown then left[c.text] = true end end
eq(left["climb mountain"], nil, "...and it leaves the rose at once")
eq(left["→ a room"], true, "...the others stay")
gmcp = savedGmcp
menu = nil
S.roseCells.south.click({ button = "RightButton" })
eq(menu, nil, "...but not on an exit the room lists")
MudletBorders.popup, elro.delete_edge = nil, nil
getSpecialExitsSwap = nil
elro, roomExists, getRoomArea, getRoomAreaName, getRoomName = nil, nil, nil, nil, nil
-- the banner thins to one line while the strip has the rose
local B = N.banner
B.on = true
B.room_info({ area = "Town", name = "The green", num = 2, exits = { north = 6, up = 7 }, terrain = { "heal" } })
eq(B.height(), B.THIN_H, "with the rose on the strip the banner is thin")
B.fit(1200, B.THIN_H)
has(made.NBB_title.text, "TOWN", "...one line: the area")
has(made.NBB_title.text, "The green", "...the room")
eq(made.NBB_title.text:find("<div", 1, true), nil, "...not two")
eq(made.NBB_exit1 == nil or not made.NBB_exit1.shown, true, "...and no exits: the rose has them")
has(made.NBB_chip1.text, "healing", "a chip says what it stands for")
-- the game's clock: a card at the right edge, the chips left of it, one line while thin
eq(made.NBB_clock == nil or not made.NBB_clock.shown, true, "no Nanny.Time yet: no clock")
local T0 = { nanny = { day = 9, clock = "21:03:07", night = 1, moon = "half moon, waning", season = "spring",
  part = "night", yearname = "the Year of Light", monthname = "the Month of Water", weekdayname = "Q'sday" },
  real = { hour = 12, year = 2026, day = 7, sec = 0, min = 5, monthname = "December", weekdayname = "Monday" } }
B.time_info(T0)
eq(made.NBB_clock and made.NBB_clock.shown, true, "Nanny.Time: the clock shows")
has(made.NBB_clock.text, "🌗", "at night the moon in its phase")
has(made.NBB_clock.text, ">21:03<", "...hours and minutes")
eq(made.NBB_clock.text:find("<div", 1, true), nil, "...on one line while thin")
eq(made.NBB_chip1.x + made.NBB_chip1.w <= made.NBB_clock.x, true, "...right of the chips")
eq(made.NBB_cog.x + made.NBB_cog.w, 1200 - 8, "the settings cog at the right edge")
eq(made.NBB_clock.x + made.NBB_clock.w, made.NBB_cog.x - 6, "...the clock left of it")
eq(B.moon_glyph("full moon"), "🌕", "full moon")
eq(B.moon_glyph("crescent moon, waxing"), "🌒", "waxing crescent")
eq(B.moon_glyph("a strange moon"), "🌙", "a phase not known: the plain moon")
eq(B.clock_key({ part = "night", moon = "gibbous moon, waning" }), "moon5", "the picture: waning gibbous")
eq(B.clock_key({ night = 1, part = "evening", moon = "new moon" }), "moon0", "...night by the flag too")
eq(B.clock_key({ part = "night", moon = "odd" }), nil, "...no picture for a phase not known")
eq(B.clock_key({ part = "morning" }), "dawn", "...dawn")
eq(B.clock_key({ part = "evening" }), "dusk", "...dusk")
eq(B.clock_key({ part = "noon" }), "sun", "...the sun")
-- with the pictures where the source is
local savedSrc = N.SRC
N.SRC, B.ARTDIR = "./basics/nannybasics.lua", nil
local withPic = B.clock_html(T0, true)
has(withPic, "<img src='./basics/art/clock/wi_moon6_20.png' width='20'", "a picture where there is one: the thin size")
eq(withPic:find("🌗", 1, true), nil, "...instead of the emoji")
has(B.clock_html(T0, false), "moon6_42.png", "...the full size on the tall banner")
B.fit(1200, B.THIN_H)
eq(made.NBB_clock.text:find("moon6_20", 1, true) ~= nil, true, "...on the card")
-- the made-up clock
B.cmd("clock day")
has(made.NBB_clock.text, "sun_20.png", "'clock day': the sun")
eq(B.time.nanny.clock, "21:03:07", "...over the game's own time")
B.time_info({ nanny = { part = "night", moon = "full moon", clock = "22:00:00" } })
has(made.NBB_clock.text, "sun_20.png", "...the game's updates wait")
B.cmd("clock night half moon, waxing")
has(made.NBB_clock.text, "moon2_20.png", "'clock night half moon, waxing'")
B.cmd("clock off")
has(made.NBB_clock.text, "moon4_20.png", "'clock off': the game's latest time")
eq(B.faking, nil, "...and no longer made up")
B.time_info(T0)
N.SRC, B.ARTDIR = savedSrc, nil
local full = B.clock_html({ nanny = { part = "evening", clock = "18:40:00", weekdayname = "Q'sday", day = 9 } }, false)
has(full, "🌇", "evening: its glyph")
has(full, "evening &#183; Q'sday<", "...the part and the weekday under the time")
has(B.clock_tip(T0), "Q'sday, day 9 of the Month of Water, the Year of Light", "the tooltip: the date")
has(B.clock_tip(T0), "real time: Monday 7 December 2026, 12:05", "...and the real time")
B.time = nil
S.cmd("rose off")
eq(S.roseCells.north.shown, false, "'rose off' hides it")
eq(S.div.shown, false, "...and its line")
eq(N.banner.height(), N.banner.H, "...and the banner is tall again, with its own rose")
eq(S.foe.x + S.foe.w > 1000 - S.rose_w(), true, "...and the fight column takes the room back")
os.remove(getMudletHomeDir() .. "/nanny_vitals_rose.txt")

-- the compass rose in one place, and the banner's parts
B.time = T0
eq(B.rose_where(), "banner", "the strip's rose off: the banner has it")
B.rose_cmd("off")
eq(B.rose_where(), "off", "'nanny rose off': nowhere")
eq(B.height(), B.THIN_H, "...the banner one line")
B.fit(1200, B.THIN_H)
eq(made.NBB_exit1 == nil or not made.NBB_exit1.shown, true, "...and no exits while the buttons are off")
B.set_part("buttons", true)
B.fit(1200, B.THIN_H)
eq(made.NBB_exit1 and made.NBB_exit1.shown, true, "buttons on: every exit as a button")
B.rose_cmd("strip")
eq(B.rose_where(), "strip", "'nanny rose strip': in the strip")
eq(S.rose, true, "...the strip's own choice follows")
B.fit(1200, B.THIN_H)
eq(made.NBB_exit1.shown, true, "...and the buttons stay, as asked")
B.set_part("buttons", false)
B.fit(1200, B.THIN_H)
eq(made.NBB_exit1.shown, false, "buttons off: gone")
B.cmd("rose on")
eq(B.rose_where(), "banner", "'nanny banner rose on': the banner has it")
eq(S.rose, false, "...the strip no longer")
eq(B.height(), B.H, "...the banner tall")
B.set_part("time", false)
B.fit(1200, B.H)
eq(made.NBB_clock.shown, false, "time off: no clock")
B.set_part("time", true)
B.fit(1200, B.H)
eq(made.NBB_clock.shown, true, "time on: back")
B.set_part("chips", false)
B.fit(1200, B.H)
eq(made.NBB_chip1.shown, false, "chips off: none")
B.set_part("chips", true)
B.fit(1200, B.H)
eq(made.NBB_chip1.shown, true, "chips on: back")
B.time = nil
os.remove(getMudletHomeDir() .. "/nanny_banner_parts.lua")

-- hits: a ghost and a number on HP and on the foe
local T = 1000
local realEpoch = getEpoch
getEpoch = function() return T end
S.fx = {}
gmcp.Char.Vitals = { hp = 200, maxhp = 200 }
N.on_event(nil, "gmcp.Char.Vitals")
eq(S.hp.label:find("rgba", 1, true), nil, "no change yet: no number")
gmcp.Char.Vitals = { hp = 150 }
N.on_event(nil, "gmcp.Char.Vitals")
local gh = S.ghosts and S.ghosts.hp
eq(gh and gh.shown, true, "a loss leaves a ghost")
eq(gh.x, "75.00%", "...from the new level")
eq(gh.w, "25.00%", "...up to the old")
has(S.hp.label, ">-50</span>", "...and the loss by the figures")
T = T + 0.5
gmcp.Char.Vitals = { hp = 140 }
N.on_event(nil, "gmcp.Char.Vitals")
has(S.hp.label, ">-60</span>", "hits close together are summed")
eq(gh.w, "30.00%", "...and the ghost reaches back to where they began")
T = T + 0.3
S.fx_tick(0.05)
eq(gh.w, "30.00%", "the ghost holds a moment")
T = T + 0.5
S.fx_tick(0.05)
eq(gh.w, "26.00%", "...then drains")
for _ = 1, 20 do S.fx_tick(0.05) end
eq(gh.shown, false, "...until it is gone")
T = T + 2
S.fx_tick(0.05)
eq(S.hp.label:find(">-60<", 1, true), nil, "the number fades away")
eq(S.fxTimer, nil, "...and nothing keeps ticking")
T = T + 5
gmcp.Char.Vitals = { hp = 180 }
N.on_event(nil, "gmcp.Char.Vitals")
has(S.hp.label, ">+40</span>", "a heal shows as a gain")
eq(gh.shown, false, "...without a ghost")
gmcp.Char.Vitals = { maxhp = 300 }
N.on_event(nil, "gmcp.Char.Vitals")
eq(S.fx.hp.frac, 0.6, "max HP alone moves the level, not a hit")

N.foe_show({ name = "troll", shape = "good", health = 80 })
eq(S.ghosts.foe == nil or not S.ghosts.foe.shown, true, "a new foe: no ghost")
N.foe_show({ name = "troll", shape = "good", health = 72.5 })
eq(S.ghosts.foe.shown, true, "a hit on the foe leaves a ghost")
has(S.foeName.text, ">-7.5%</span>", "...and its loss by its health")
N.foe_show({ name = "ogre", shape = "good", health = 90 })
eq(S.ghosts.foe.shown, false, "the next foe starts clean")
eq(S.foeName.text:find("-7.5", 1, true), nil, "...without the last one's number")
N.foe_show({})
getEpoch = realEpoch
gmcp.Char.Vitals = { hp = 200, maxhp = 202 }
N.on_event(nil, "gmcp.Char.Vitals")

-- wimpy: a tick on the HP gauge, read off what the game prints
os.remove(getMudletHomeDir() .. "/nanny_wimpy.lua")
S.wimpy = {}
eq(S.wimpy_hp(), nil, "no wimpy known: no tick")
local function line(i, ...) N.WIMPY_LINES[i][2]({ "", ... }) end
line(1, "40", "202")
eq(S.wimpy_hp(), 40, "'wimpy' prints the HP you flee at")
eq(S.ticks.strip.shown, true, "...a tick on the strip's HP gauge")
eq(S.ticks.strip.x, "19.80%", "...at that share of max HP")
has(S.ticks.strip.tip, "below 40 HP", "...saying so on hover")
line(1, "50", "250")
eq(S.wimpy.hero, "fifth", "a figure of max/5 is plain wimpy on")
gmcp.Char.Vitals = { maxhp = 300 }
N.on_event(nil, "gmcp.Char.Vitals")
eq(S.wimpy_hp(), 60, "...which follows max HP")
line(2)
eq(S.wimpy_hp(), nil, "'Brave mode.' takes it away")
eq(S.ticks.strip.shown, false, "...and the tick")
line(3, "70")
eq(S.wimpy_hp(), 70, "score's 'Wimpy mode [70]'")
line(3, "on")
eq(S.wimpy_hp(), 60, "...and '[on]'")
line(4, "0")
eq(S.wimpy_hp(), nil, "toggle's '0 hp' is off")
line(4, "80")
eq(S.wimpy_hp(), 80, "...and a figure is that figure")
os.remove(getMudletHomeDir() .. "/nanny_wimpy.lua")

S.cmd("classic")
eq(S.ticks.classic and S.ticks.classic.shown, true, "the classic HP gauge gets the tick too")
eq(S.ticks.strip.shown, false, "...and the strip's hides")
eq(S.box.shown, false, "back to classic: the strip hides")
eq(made.NannyFoe.shown, true, "...the classic gauges show")
eq(N.comps.vitals.hint_h, 2 * N.BAR, "...at their own height")
S.cmd("fancy")
eq(S.style, "classic", "an unknown style changes nothing")
os.remove(getMudletHomeDir() .. "/nanny_vitals.txt")

-- The Ones, beside the guild: a line under its own
dofile(HERE .. "timers.lua")
dofile(HERE .. "ones.lua")
N.st.name = "Hero"
N.gd, N.guildName = { level = 56, form = "human", penalty = 0 }, "Druid"
N.stripG.Ones = { name = "Tengu", link = { members = { "Bob", "Hero" } } }
local oh = S.guild_html()
has(oh, "<b>Druid</b>", "The Ones: the guild stays first")
has(oh, "</div><div><b>The Ones</b>", "...the superguild on a line of its own")
has(oh, "linked with</span> Bob", "...with the link")
N.gd, N.guildName = { level = 56, form = "human", penalty = 0, temp = {} }, "Strigoi"
local sh = S.guild_html()
eq(select(2, sh:gsub("<div>", "")), 4, "a Strigoi: no line of its own, so the harvest's line still fits")
has(sh, "&#183;</span> <b>Ones:</b> <span style='color:#70c070;'>Bob</span></div>", "...the short form at the end of the first line")
N.stripG.Ones = nil

-- enrage: on the foe's line and a bar along the foe gauge, its length learned
local clock = 1000
local oldEpoch = getEpoch
getEpoch = function() return clock end
os.remove(getMudletHomeDir() .. "/nanny_timers.txt")
N.tmLen, N.tm = nil, {}
N.gd, N.guildName = {}, nil
S.combatShown = false
N.foeV = { name = "elite guard", shape = "good", health = 80 }
N.enrage_jeer("Bob", "You jeer at Bob.")
eq(N.tm.enrage, nil, "a plain jeer emote starts nothing")
clock = 1005
N.enrage_rage()
eq(N.tm.enrage, nil, "...nor a rage long after it")
N.enrage_jeer("the elite guard", "You jeer at the elite guard, and a red")
N.enrage_rage()
eq(N.tm.enrage and N.tm.enrage.who, "the elite guard", "the rage on the next line starts it")
clock = 1012
S.draw_foe()
has(S.chipRow.text, "enraged 7s?", "in the chip row under the foe: the time so far while its length is unknown")
eq(S.tmBars and S.tmBars.enrage and S.tmBars.enrage.shown or false, false, "...no bar yet")
clock = 1035
N.timer_end("enrage")
eq(N.timer_len("enrage"), 30, "the end teaches its length")
eq(S.chipRow.shown, false, "...and the chip row empties")
N.enrage_jeer("the elite guard", "You jeer at the elite guard, and a red rage takes hold. A curse of")
clock = 1045
S.draw_foe()
has(S.chipRow.text, "enraged 20s", "the next one counts down from what was learned")
eq(S.tmBars.enrage.shown, true, "...with a bar along the foe gauge")
eq(S.tmBars.enrage.w, math.floor(S.foeAt[3] * 20 / 30), "...as long as what is left")
eq(S.tmBars.enrage.x == S.foeAt[1] and S.tmBars.enrage.y == S.foeAt[2] + S.foeAt[4] - 4, true, "...at the gauge's foot")
N.tmLen = nil
eq(N.timer_chips():find("enraged 20s", 1, true) ~= nil, true, "...the length kept in the profile")
clock = 1080
N.timer_tick()
eq(N.tm.enrage, nil, "no end line long past its length (the foe died): let go")
eq(N.timer_len("enrage"), 30, "...without learning from it")
S.draw_foe()
eq(S.tmBars.enrage.shown, false, "...and the bar is gone")
N.foeV = nil

-- haste: a chip of its own, beside no foe too, and no bar
clock = 2000
N.timer_start("haste")
S.draw_foe()
has(S.chipRow.text, "background-color:#1f5f8a;", "haste: a blue chip, with no foe")
has(S.chipRow.text, "haste 0s?", "...counting up while its length is unknown")
clock = 2060
N.timer_end("haste")
eq(N.timer_len("haste"), 60, "...the end teaches its length")
eq(N.timer_len("enrage"), 30, "...beside the enrage's")
N.timer_start("haste")
N.timer_start("enrage", "Bob")
N.foeV = { name = "rat", shape = "good", health = 50 }
clock = 2070
S.draw_foe()
has(S.chipRow.text, "enraged 20s&nbsp;</span> <span style='background-color:#1f5f8a; color:#e0f0ff; font-weight:bold;'>&nbsp;haste 50s",
  "both: the enrage first, then haste")
eq(S.tmBars.haste.shown and S.tmBars.haste.w, math.floor(S.foeAt[3] * 50 / 60), "...haste's blue segment, its seconds left on the longest length's scale")
eq(S.tmBars.enrage.w, math.floor(S.foeAt[3] * 20 / 60), "...the enrage's red on the same scale")
eq(S.tmBars.haste.y, S.tmBars.enrage.y, "...in one bar")
has(S.tmBars.haste.css, "#3a9ae0", "...in blue")
local order = {}
for _, b in ipairs(N.timer_bars()) do order[#order + 1] = b.key end
eq(table.concat(order, ","), "haste,enrage", "...the least left drawn last, in front")
N.timer_end("enrage")
S.draw_foe()
eq(S.tmBars.enrage.shown, false, "the enrage over: its segment gone")
eq(S.tmBars.haste.shown and S.tmBars.haste.y, S.foeAt[2] + S.foeAt[4] - 4, "...haste's stays at the foot")
N.timer_start("enrage", "Bob")
eq(S.chipRow.y > S.foeAt[2] + S.foeAt[4] and S.chipRow.x == S.foeAt[1], true, "...the chips at the foot of the foe column")
eq(S.foe.label, "", "...not on the gauge")
local keepAt = S.chipAt
S.chipAt = { keepAt[1], keepAt[2], keepAt[3], 6 }
S.draw_foe()
has(S.foe.label, "enraged ", "no room under the row: the chips on the foe gauge instead")
eq(S.chipRow.shown, false, "...and the row hidden")
S.chipAt = keepAt
N.timer_end("enrage") ; N.timer_end("haste")

-- the Strigoi's curses: chips, segments once learned, gone with the foe
N.foe_show({ name = "guard", shape = "good", health = 80 })
N.timer_start("wither") ; N.timer_start("bane")
S.draw_foe()
has(S.chipRow.text, "wither 0s?", "wither: a chip")
has(S.chipRow.text, "bane 0s?", "bane: a chip")
eq(S.tmBars.wither, nil, "...and no segment while unlearned")
N.tmLen.wither, N.tmLen.bane = 20, 12
S.draw_foe()
eq(S.tmBars.wither.shown and S.tmBars.bane.shown, true, "...learned: a segment each")
has(S.tmBars.bane.css, "#b060d8", "...bane's in purple")
N.foe_show({})
eq(N.tm.wither == nil and N.tm.bane == nil, true, "...both gone with the foe")
N.foe_show({ name = "guard", shape = "good", health = 80 })
N.timer_start("spiritlink")
S.draw_foe()
has(S.chipRow.text, "spirit link 0s?", "the Simyarin's spirit link: a chip")
N.foe_show({})
eq(N.tm.spiritlink, nil, "...gone with the foe")

-- the Simyarin's circle: named by its colour, only up or not, not bound to a foe
N.timer_start("circle", nil, "Black")
S.draw_foe()
has(S.chipRow.text, "&nbsp;black circle&nbsp;", "a circle: a chip named by its colour, no time")
eq(#N.timer_bars() == 0 or N.timer_bars()[1].key ~= "circle", true, "...and no bar")
clock = clock + 60
N.timer_end("circle")
eq(N.timer_len("circle_black"), nil, "...its end teaches nothing")
eq(N.tm.circle, nil, "...and the chip is gone")
N.timer_start("circle", nil, "red")
N.foe_show({ name = "rat", shape = "good", health = 50 })
N.foe_show({})
eq(N.tm.circle ~= nil, true, "it stays when a foe dies")
N.timer_end("circle")

-- an upkeep's end with SP run low teaches nothing (the spirit link)
gmcp.Char = gmcp.Char or {}
local vitBefore = gmcp.Char.Vitals
N.tmLen.spiritlink = nil
gmcp.Char.Vitals = { sp = 4, maxsp = 200 }
N.timer_start("spiritlink")
clock = clock + 20
N.timer_end("spiritlink")
eq(N.timer_len("spiritlink"), nil, "spirit link broken with SP run out: nothing learned")
gmcp.Char.Vitals = { sp = 150, maxsp = 200 }
N.timer_start("spiritlink")
clock = clock + 70
N.timer_end("spiritlink")
eq(N.timer_len("spiritlink"), 70, "...with SP to spare: learned")
gmcp.Char.Vitals = vitBefore

-- the enrage ends with its foe: dead, or another in its place; haste carries on
N.foe_show({ name = "rat", shape = "good", health = 50 })
N.timer_start("enrage", "the rat") ; N.timer_start("haste")
N.foe_show({ name = "rat", shape = "poor", health = 20 })
eq(N.tm.enrage ~= nil, true, "the same foe hurt: the enrage goes on")
local lenBefore = N.timer_len("enrage")
clock = clock + 5
N.foe_show({})
eq(N.tm.enrage, nil, "the foe dead: the enrage is gone")
eq(N.tm.haste ~= nil, true, "...haste is not")
eq(N.timer_len("enrage"), lenBefore, "...and nothing learned from it")
N.foe_show({ name = "rat", shape = "good", health = 50 })
N.timer_start("enrage", "the rat")
N.foe_show({ name = "orc", shape = "good", health = 90 })
eq(N.tm.enrage, nil, "another foe in focus: the enrage is gone")
N.foe_show({})
N.timer_start("enrage", "the orc")
N.foe_show({ name = "orc", shape = "good", health = 90 })
eq(N.tm.enrage and N.tm.enrage.foe, "orc", "jeered before the fight showed: the first foe is its own")
N.timer_end("enrage") ; N.timer_end("haste")
N.foeV = nil
os.remove(getMudletHomeDir() .. "/nanny_timers.txt")
getEpoch = oldEpoch

-- Alchemy: the concoctions held in the middle column
N.gd, N.guildName = { concoction_slots = { max = 42, held = 3 }, concoctions = { nigredo = 1, albedo = 2, rubedo = 0 } }, "Alchemy"
local ah = S.guild_html()
has(ah, "concoctions 3/42</span> albedo &#215;2 &#183; nigredo &#215;1", "Alchemy: concoctions held, by name")
eq(ah:find("rubedo", 1, true), nil, "...none of a kind: left out")

-- stat words as signs on the game's scale, on the card colours
local cards = S.stat_cards({ str = "crippled", dex = "normal", con = "hindered", int = "empowered" })
has(cards, "bgcolor='#4a1c1c' style='color:#f0a8a0; padding: 0 3px; white-space:nowrap;'><b>STR</b> &#8722;5<", "STR crippled: -5 on red")
has(cards, "<b>DEX</b> 0<", "DEX normal: 0")
has(cards, "<b>CON</b> &#8722;1<", "CON hindered: -1")
has(cards, "bgcolor='#1e3a1e' style='color:#a8e0a0; padding: 0 3px; white-space:nowrap;'><b>INT</b> +4<", "INT empowered: +4 on green")

-- the harvest's stat from its line, with no bonus in the data
gmcp.Guild.Strigoi = { str = "crippled" }
N.gd = {}
N.on_event(nil, "gmcp.Guild.Strigoi")
N.sbuffs.on.harvest = nil
N.harvest_line("fills you", "The magical essence of the dead fills you, granting their power!")
N.harvest_line("empowers you", "The essence of the dead empowers you!")
N.on_event(nil, "gmcp.Guild.Strigoi")
has(S.guild_html(), "<b>harvest</b> Int Con &#183;", "the harvest names the stats its lines raised")
N.harvest_line("fades")

print(string.format("test_strip: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
