-- Sounds for chat and the party alerts: what plays, when, and the party pane's marks.
--   luajit basics/tests/test_alerts.lua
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

local played, lines, timers, popped = {}, {}, {}, nil
function playSoundFile(t) played[#played + 1] = type(t) == "table" and t.name or t end
function ttsSpeak(s) played[#played + 1] = "speak:" .. s end
function cecho(s) lines[#lines + 1] = s end
function tempTimer(secs, fn) timers[#timers + 1] = fn ; return #timers end
function killTimer(id) timers[id] = false end


local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
N.SRC = HERE .. "nannybasics.lua"
dofile(HERE .. "alerts.lua")
local A = N.alerts
MudletBorders.popup = function(items) popped = items end
A.cfg = {} ; for k, v in pairs(A.DEFAULT) do A.cfg[k] = type(v) == "table" and {} or v end
for k, v in pairs(A.DEFAULT) do if type(v) == "table" then for kk, vv in pairs(v) do A.cfg[k][kk] = vv end end end
N.st = { name = "Testa" }

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function reset() played, lines = {}, {} ; A.last = {} end
local function last() return played[#played] end

-- choices and stepping
local ch = A.choices()
eq(ch[1], "none", "none comes first")
eq(ch[2], "ping", "then the bundled sounds")
eq(A.step("none", -1), ch[#ch], "stepping back from none wraps")
eq(A.step("ping", 1), "chime", "stepping on")
eq(A.label("my:door.ogg"), "door", "an own file by its name")
eq(A.label("speak"), "speak it", "speak's label")
eq(A.path("ping") ~= nil and A.path("ping"):match("sounds/ping%.wav$") ~= nil, true, "a bundled sound beside the source")

-- chat: off by default
reset()
eq(A.chat("tell", "@Bob", "Bob", "Bob tells you: hi", false), false, "sounds off: nothing")
A.cfg.on = true
eq(A.chat("tell", "@Bob", "Bob", "Bob tells you: hi", false), true, "a tell sounds")
eq(tostring(last()):match("chime%.wav$") ~= nil, true, "with the tells' sound")
eq(A.chat("tell", "@Bob", "Bob", "Bob tells you: again", false), false, "not twice within the gap")
clock = clock + 3
eq(A.chat("tell", "@Bob", "Testa", "You tell Bob: hi", false), false, "your own tell does not")
eq(A.chat("tell", "@Bob", "Bob", "Bob tells you: hi", true), false, "an echo does not")
eq(A.chat("tell", "@Bob", "Bob", "Bob tells you: hi", false, true), false, "a hidden one does not")
eq(A.chat("combat", "combat", "Bob", "hi", false), false, "a channel without a sound does not")
A.set_chat_sound("combat", "speak")
eq(A.chat("combat", "combat", "Bob", "hi", false), true, "one with a sound does")
eq(last(), "speak:combat, Bob", "speak says the channel and who")
A.set_chat_sound("combat", "none")
eq(A.cfg.channels.combat, nil, "none takes the channel's sound away")

-- a tab's right-click
eq(#A.tab_items("All"), 0, "All has no sound")
local it = A.tab_items("@Bob")[1]
eq(it[1]:find("chime", 1, true) ~= nil, true, "a conversation shows the tells' sound")
A.cfg.on = false
it = A.tab_items("combat")[1] ; it[2]()
eq(popped ~= nil and popped[1][1]:find("none", 1, true) ~= nil, true, "the pick menu lists the sounds")
popped[3][2]()   -- chime
eq(A.cfg.channels.combat, "chime", "picking sets the channel's sound")
eq(A.cfg.on, true, "and turns sounds on")

-- party: low health
reset() ; clock = clock + 10
N.partyRows = {}
local function party(...)
  local ms = {}
  for i, m in ipairs({ ... }) do ms[i] = m end
  A.party(ms)
end
party({ name = "Testa", hppct = 5, here = 1 }, { name = "Bob", hppct = 80, here = 1 })
eq(#lines, 0, "yourself and a healthy member: nothing")
party({ name = "Bob", hppct = 25, here = 1 })
eq(#lines, 1, "low: a line")
eq(lines[1]:find("Bob is low on health (25%)", 1, true) ~= nil, true, "naming them and the share")
eq(tostring(last()):match("alarm%.wav$") ~= nil, true, "with the low sound")
party({ name = "Bob", hppct = 20, here = 1 })
party({ name = "Bob", hppct = 40, here = 1 })
party({ name = "Bob", hppct = 25, here = 1 })
eq(#lines, 1, "not again until well above the mark")
party({ name = "Bob", hppct = 50, here = 1 })
party({ name = "Bob", hppct = 10, here = 1 })
eq(#lines, 2, "again after climbing above it")
eq(A.row_css(A.st.Bob):find("176,48,48", 1, true) ~= nil, true, "the row is marked red while low")
A.cfg.low.mark = false
eq(A.row_css(A.st.Bob):find("176,48,48", 1, true), nil, "not with the mark off")
A.cfg.low.mark = true
party({ name = "Bob", hpct = nil, hp = 90, maxhp = 100, here = 1 })
eq(A.st.Bob.low, nil, "hp and maxhp work too")

-- party: left behind
reset() ; timers = {}
party({ name = "Bob", hppct = 90, here = 0 })
eq(#timers, 1, "away: a timer, no warning yet")
eq(#lines, 0, "nothing at once")
party({ name = "Bob", hppct = 90, here = 1 })
eq(timers[1], false, "back in time: the timer stops")
party({ name = "Bob", hppct = 90, here = 0 })
timers[#timers]()
eq(#lines, 1, "still away after the wait: a line")
eq(lines[1]:find("Bob is no longer with you.", 1, true) ~= nil, true, "saying so")
eq(A.row_css(A.st.Bob):find("190,130,30", 1, true) ~= nil, true, "the row is marked amber")
party({ name = "Bob", hppct = 90, here = 1 })
eq(A.st.Bob.away, nil, "back: unmarked")
reset() ; timers = {}
party({ name = "Bob", hppct = 90, here = 0, never = 1 })
eq(#timers, 0, "one who never follows is never behind")
party({ name = "Carl", hppct = 90, here = 0 })
eq(#timers, 0, "first seen away: marked, no warning")
eq(A.st.Carl.away, true, "but marked")

-- party: a hit leaves a ghost on the HP bar, which drains after its hold
reset() ; timers = {} ; A.fx = {} ; A.ghostTimer = nil
local shown = {}
local function row(i)
  local r = { hp = { text = widget() } }
  N.partyRows[i] = r
  return r
end
local rowBob = row(1)
Geyser.Label.new = function(_, cons)
  local l = widget()
  l.show = function() shown[cons.name] = true end
  l.hide = function() shown[cons.name] = false end
  return l
end
party({ name = "Bob", hppct = 80, here = 1 })
eq(A.fx.Bob.top, nil, "first seen: no ghost")
party({ name = "Bob", hppct = 50, here = 1 })
eq(A.fx.Bob.top, 0.8, "a loss: the ghost reaches the old level")
eq(shown.NPartyGhost1, true, "and is shown on the member's row")
eq(rowBob.ghost ~= nil, true, "a label made for it")
eq(#timers, 1, "a timer drains it")
A.ghosts_tick()
eq(A.fx.Bob.top, 0.8, "held at first")
clock = clock + 1
for _ = 1, 20 do A.ghosts_tick() end
eq(A.fx.Bob.top, nil, "then drained away")
eq(shown.NPartyGhost1, false, "and hidden")
eq(A.ghostTimer, nil, "the timer stops")
party({ name = "Bob", hppct = 30, here = 1 })
party({ name = "Bob", hppct = 60, here = 1 })
eq(A.fx.Bob.top, nil, "healed past the ghost: gone")
party({ name = "Bob", hppct = 40, here = 1 })
A.cfg.ghosts = false ; A.ghosts_draw()
eq(shown.NPartyGhost1, false, "turned off: hidden")
A.cfg.ghosts = true
party({ name = "Carl", hppct = 90, here = 1 })
eq(A.fx.Bob, nil, "a member who left is forgotten")
party()
eq(next(A.st), nil, "out of the party: forgotten")

-- the settings window: it draws, and its links change what they show
local shown, links = {}, {}
local function con()
  return { cecho = function(_, s) shown[#shown + 1] = s end,
    cechoLink = function(_, s, fn) shown[#shown + 1] = s ; links[#links + 1] = { s, fn } end,
    clear = function() shown, links = {}, {} end }
end
Geyser.UserWindow = { new = function() return widget() end }
Geyser.MiniConsole = { new = function() return con() end }
dofile(HERE .. "settings.lua")
local S = N.settings
N.tabs = { All = {}, combat = {}, ["@Bob"] = {} }
local function text() return table.concat(shown) end
local function click(pat, nth)
  local k = 0
  for _, l in ipairs(links) do
    if l[1]:find(pat, 1, true) then k = k + 1 ; if k == (nth or 1) then l[2]() ; return true end end
  end
  return false
end
N.verbs.settings("")
eq(text():find("SOUNDS", 1, true) ~= nil, true, "the window draws its sounds")
eq(text():find("PARTY ALERTS", 1, true) ~= nil, true, "and the party alerts")
eq(text():find("combat", 1, true) ~= nil, true, "a channel with a tab is listed")
eq(text():find("@Bob", 1, true), nil, "a conversation is not")
eq(text():find("SOUNDS", 1, true) < text():find("PARTY", 1, true), true, "sounds first")
N.verbs.settings("party")
eq(text():find("PARTY", 1, true) < text():find("SOUNDS", 1, true), true, "'party' puts the party first")
local was = A.cfg.on
click("Play sounds")
eq(A.cfg.on, not was, "clicking a check turns it over")
local vol = A.cfg.volume
click("[+]", 3)   -- the party's two numbers come first, then the volume
eq(A.cfg.volume, math.min(100, vol + 10), "[+] raises the volume")
local pct0 = A.cfg.low.pct
click("[−]", 1)
eq(A.cfg.low.pct, pct0 - 5, "[−] lowers the low mark")
local snd = A.cfg.away.sound
click("›", 2)
eq(A.cfg.away.sound, A.step(snd, 1), "› steps the behind sound on")

-- NannySounds' choices, only while it is installed
eq(text():find("GAME SOUNDS", 1, true), nil, "no NannySounds: no game sounds section")
local saved, restarted = 0, 0
NannySounds = { cfg = { on = true, volume = 15, others = 45, combat = true, events = true, souls = true,
                        voices = true, reverb = true, ambience = true, ambvol = 40 },
                save_cfg = function() saved = saved + 1 end, amb_restart = function() restarted = restarted + 1 end,
                amb_update = function() end }
S.redraw()
eq(text():find("GAME SOUNDS", 1, true) ~= nil, true, "NannySounds installed: its section shows")
click("Voices")
eq(NannySounds.cfg.voices, false, "a check turns a NannySounds choice over")
eq(saved, 1, "and keeps it")
local nplus = 0
for _, l in ipairs(links) do if l[1]:find("[+]", 1, true) then nplus = nplus + 1 end end
click("[+]", nplus)   -- the last number is the ambience's
eq(NannySounds.cfg.ambvol, 45, "[+] raises the ambience")
eq(restarted, 1, "and the beds start again at the new level")
NannySounds = nil

print(string.format("%d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
