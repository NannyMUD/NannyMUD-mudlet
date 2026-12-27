-- The game's colours in xml mode: classes painted in the player's colours, learned from
-- 'colour list'; a hit painted in its damage tier's colour when its sound follows.
--   luajit basics/tests/test_xmlcolours.lua
local HERE = (arg and arg[0] or ""):match("^(.-)tests[/\\][^/\\]*$") or "basics/"

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

-- a fake console: lines of { text, colour per character }
local buf, cur, sel = {}, 0, nil
local function push(s) buf[#buf + 1] = { t = s, c = {} } ; cur = #buf - 1 ; line = s end
getLineNumber = function() return cur end
moveCursor = function(x, y) cur = y ; buf[y + 1].x = x return true end
selectSection = function(a, n) sel = { cur, a, n } return true end
deselect = function() sel = nil end
resetFormat = function() end
setBold = function() end
setFgColor = function(r, g, b)
  local L = buf[sel[1] + 1]
  for i = sel[2] + 1, sel[2] + sel[3] do L.c[i] = r .. "," .. g .. "," .. b end
end
setBgColor = function() end
-- the colours of the text after the replaced part move with it, as in Mudlet
replace = function(s)
  local L = buf[sel[1] + 1]
  local n = #L.t
  L.t = L.t:sub(1, sel[2]) .. s .. L.t:sub(sel[2] + sel[3] + 1)
  local c, shift = {}, #s - sel[3]
  for i = 1, n do
    if i <= sel[2] then c[i] = L.c[i]
    elseif i > sel[2] + sel[3] then c[i + shift] = L.c[i] end
  end
  L.c = c
end
-- the colour at the selection's start; text no one coloured is the console's plain grey
getFgColor = function()
  local v = buf[sel[1] + 1].c[sel[2] + 1] or "192,192,192"
  local r, g, b = v:match("(%d+),(%d+),(%d+)")
  return tonumber(r), tonumber(g), tonumber(b)
end
insertText = function(s)
  local L = buf[cur + 1]
  L.t = L.t:sub(1, L.x) .. s .. L.t:sub(L.x + 1)
end
deleteLine = function() table.remove(buf, cur + 1) end
color_table = { tomato = { 255, 99, 71 } }

NannyXml, NannyBasics = nil, {}
dofile(HERE .. "xmlcore.lua")
dofile(HERE .. "xmlcolours.lua")
local C = NannyBasics.colours

-- colours: learned from 'colour list', both modes; until then the defaults
C.set = {}
eq(C.of("monster")[1], "boldmagenta", "no colours learned: the default scheme")
eq(C.of("danger")[1], "red", "...with what the game itself colours")
eq(C.opt("hits"), true, "...and hits by tier")
eq(C.learn_line("Class: 'monster' ('monster') boldgreen"), true, "a 'colour list' line is read")
eq(C.learn_line("Class: 'say' ('<say>say</say>') yellow, background blue"), true, "...in xml mode too, with a background")
eq(C.of("monster")[1], "boldgreen", "the player's own colour")
eq(C.of("say")[2], "blue", "...and background")
eq(C.of("exit"), nil, "once learned, a class the player has not set stays plain")
eq(C.of("danger")[1], "red", "...except one the game colours itself when unset: [dangerous] red")
local c = C.rgb("boldgreen")
eq(c and c[4] == nil and c[2] == 255, true, "boldgreen: the bright green, not a bold font")
eq(C.rgb("default"), nil, "'default' leaves the colour alone")

-- colours of the player's own, over the game's
local saidLast
cecho = function(s) saidLast = s end
eq(C.rgb("tomato")[2], 99, "a Mudlet colour name")
eq(C.rgb("#ffb040")[3], 64, "a hex colour")
eq(C.rgb("nosuchcolour"), nil, "an unknown name is no colour")
C.cmd("colour monster tomato")
eq(C.of("monster")[1], "tomato", "the client colour wins over the game's")
C.cmd("colour say - on #102030")
eq(C.of("say")[1], "yellow", "'-' keeps the game's text colour...")
eq(C.of("say")[2], "#102030", "...under a background of the player's")
C.cmd("colour exit #00ff00")
eq(C.of("exit")[1], "#00ff00", "a class the game has no colour for takes the client's")
C.cmd("colour monster nosuchcolour")
eq(C.of("monster")[1], "tomato", "a bad colour changes nothing")
eq(saidLast:find("not a colour", 1, true) ~= nil, true, "...and says so")
C.cmd("colour monster reset")
eq(C.of("monster")[1], "boldgreen", "reset: the game's colour again")
C.opts.own = nil

-- a class is painted once its tags are cut
push("A <monster>troll</monster> is here.") ; NannyXml.strip()
eq(buf[1].t, "A troll is here.", "the tags are cut")
eq(buf[1].c[3] ~= nil and buf[1].c[1] == nil, true, "the monster's name is painted, the rest not")
-- a trigger of the player's coloured the text before us (a highlight): theirs wins
buf = {}
push("<monster>A wolf.</monster>")
for i = 10, 16 do buf[1].c[i] = "1,2,3" end
NannyXml.strip()
eq(buf[1].t, "A wolf.", "the tags are cut")
eq(buf[1].c[1], "1,2,3", "text a trigger coloured keeps that colour")
buf = {}

-- hits by tier: off by default, so the player's own attack colour stands
C.set, C.opts = { attack = { "red" } }, {}
push("<attack>You hit the troll.</attack>") ; NannyXml.strip()
push('<sound class="combat/default/hit_7*"/>') ; NannyXml.strip()
eq(buf[#buf].t, "You hit the troll.", "hits off by default: no tier")
buf = {}
cecho = function() end
local msp
send = function(s) msp = s end
C.cmd("hits on")
eq(C.opt("hits"), true, "nanny xml hits on")
eq(msp, "toggle msp on", "...turns the game's sounds on: the tier comes from them")
send = nil
-- on: the sound after the hit paints it, the text left as it was
push("<attack>You hit the troll.</attack>") ; NannyXml.strip()
push('<sound class="combat/default/hit_7*" kind="sound"/>') ; NannyXml.strip()
eq(buf[1].t, "You hit the troll.", "numbers off by default: the text as it was")
eq(buf[1].c[1], "255,99,71", "...in tier 7's colour")
buf = {}
C.cmd("numbers on")
eq(C.opt("numbers"), true, "nanny xml numbers on")
-- numbers on: the tier in front too
push("<attack>You hit the troll very hard.</attack>") ; NannyXml.strip()
push('<sound class="combat/default/hit_7*" kind="sound"/>') ; NannyXml.strip()
eq(#buf, 1, "the sound's own line goes")
eq(buf[1].t, "7: You hit the troll very hard.", "the hit gets its tier in front")
eq(buf[1].c[10], "255,99,71", "...and tier 7's colour")
color_table.tan = { 210, 180, 140 }
push("<attack>You miss.</attack>") ; NannyXml.strip()
push('<sound class="combat/default/miss*"/>') ; NannyXml.strip()
eq(buf[2].t, "0: You miss.", "a miss: tier 0")
eq(buf[2].c[5], "210,180,140", "...the foot of the scale")
-- a hit on you: its tier from a scale of its own; 'hits mine' leaves it alone
color_table.medium_slate_blue = { 123, 104, 238 }
buf = {}
push("<attacked>The troll hits you hard.</attacked>") ; NannyXml.strip()
push('<sound class="combat/default/hit_6*"/>') ; NannyXml.strip()
eq(buf[1].t, "6: The troll hits you hard.", "a hit on you gets its tier")
eq(buf[1].c[10], "123,104,238", "...in the cool scale's tier 6, not the warm one")
-- two attacks before their two sounds: each sound paints its own, in order
buf = {}
push("<attacked>The troll missed you.</attacked>") ; NannyXml.strip()
push("<attacked>The troll hits you.</attacked>") ; NannyXml.strip()
push('<sound class="combat/default/miss*"/>') ; NannyXml.strip()
push('<sound class="combat/default/hit_2*"/>') ; NannyXml.strip()
eq(buf[1].t, "0: The troll missed you.", "the first sound paints the first attack")
eq(buf[2].t, "2: The troll hits you.", "...the second the second")
eq(buf[1].c[5], "119,136,153", "a miss on you: the foot of the cool scale")
-- a sound before its hit waits for it
buf = {}
push('<sound class="combat/default/miss*"/>') ; NannyXml.strip()
push("<attacked>The whelp missed you.</attacked>") ; NannyXml.strip()
eq(buf[1].t, "0: The whelp missed you.", "a sound that came first paints the next hit")
eq(buf[1].c[5], "119,136,153", "...in its tier's colour")
-- a hit over two lines: the second line takes the colour the first got
buf = {}
push("<attack>You hit the whelp so hard that it")
NannyXml.strip()
push("staggers back.</attack>") ; NannyXml.strip()
push('<sound class="combat/default/hit_7*"/>') ; NannyXml.strip()
eq(buf[2].c[3], "255,99,71", "both lines of one hit are painted")
C.cmd("hits mine")
eq(C.opt("hits"), "mine", "nanny xml hits mine")
buf = {}
push("<attacked>The troll hits you hard.</attacked>") ; NannyXml.strip()
push('<sound class="combat/default/hit_6*"/>') ; NannyXml.strip()
eq(buf[1].t, "The troll hits you hard.", "hits mine: a hit on you is left alone")
C.cmd("hits on")

-- the game's switch: 'toggle xml on', and off by going back to the game's colours
local sent = {}
send = function(s) sent[#sent + 1] = s end
tempTimer = function() end
NannyXml.state = nil
C.cmd("on")
eq(sent[1], "toggle xml on", "nanny xml on: the game is asked")
NannyXml.answer("xml mode turned on.")
eq(NannyXml.state, true, "...and now it is on")
eq(sent[2], "colour list", "xml coming on reads the player's colours")
eq(C.quiet, true, "...quietly")
C.learn_line("Class: 'tell' ('<tell>tell</tell>') boldcyan")
C.quiet_end()
eq(C.of("tell")[1] == "boldcyan" and C.of("attack") == nil, true, "a fresh list replaces the old one")
C.ask_colours() ; C.quiet_end()
eq(C.of("monster")[1], "boldmagenta", "an empty list: the defaults")
C.cmd("defaults off")
eq(C.of("monster"), nil, "'nanny xml defaults off': nothing is painted")
C.cmd("defaults on")
C.set = { say = { "yellow" } }
eq(C.of("say")[1] .. " " .. C.of("monster")[1], "yellow boldmagenta", "defaults on: they fill in what the player's list leaves out")
C.set = {}
eq(#sent, 3, "...no more toggles sent")
C.cmd("on")
eq(#sent, 3, "already on: nothing sent")
C.cmd("off")
eq(sent[4], "toggle ansi on", "nanny xml off: back to the game's colours, not to plain text")
NannyXml.answer("Ansi mode turned on.")
eq(NannyXml.state, false, "...and xml mode is known to be off")
-- a player who wants plain text says so once
NannyXml.state = true
C.cmd("off plain")
eq(sent[#sent], "toggle xml off", "nanny xml off plain: plain text, no colours")
NannyXml.answer("xml mode turned off.")
NannyXml.state = true
C.cmd("off")
eq(sent[#sent], "toggle xml off", "...and remembered for the next 'nanny xml off'")
NannyXml.state = true
C.cmd("off ansi")
eq(sent[#sent], "toggle ansi on", "'off ansi' goes back to the game's colours")

-- a new player: xml mode is turned on once, from inside a room, unless the game has colours of theirs
local timers = {}
tempTimer = function(_, f) timers[#timers + 1] = f end
local function run() local t = timers ; timers = {} for _, f in ipairs(t) do f() end end
local function fresh(level, inside)
  C.set, C.opts, C.inside, C.asking, C.quiet, C.welcome = {}, {}, inside, false, false, nil
  NannyXml.state = nil
  timers, sent, saidLast = {}, {}, nil
  cecho = function(s) saidLast = s end
  gmcp = { Char = { Status = { name = "Newbie", level = level } } }
  C.newcomer()
  local t = timers[1]
  timers = {}
  if t then t() end
end
fresh(1, nil)
eq(sent[1], "colour list", "installed in the middle of the game: the level is enough")
fresh(1, false)
eq(#sent, 0, "a new player at the login: nothing is sent")
C.in_room()
eq(#timers, 1, "...until a room is shown, before any move")
fresh(9, true)
eq(#sent, 0, "past the newbie levels: nothing is sent")
fresh(1, true)
eq(sent[1], "colour list", "a new player: the game is asked for their colours first")
C.quiet_end()
eq(sent[2], "toggle xml on", "...none set: xml mode is asked for")
eq(saidLast, nil, "...nothing is said until it is on")
NannyXml.answer("xml mode turned on.")
run()
eq(saidLast ~= nil and saidLast:find("nanny xml off", 1, true) ~= nil, true, "...then one message with the way back")
C.quiet_end()
eq(C.of("monster")[1], "boldmagenta", "...in the default colours")
eq(C.opt("hits"), true, "...hits by tier too")
local before = #sent
NannyXml.state = false
C.newcomer() ; run()
eq(#sent, before, "turned off again: never turned on by itself twice")
fresh(1, true)
C.learn_line("Class: 'say' ('say') yellow")
C.quiet_end()
eq(#sent, 1, "colours set in the game: the mode is left alone")
eq(C.of("monster"), nil, "...and only theirs are used")
fresh(1, true)
run()                                       -- no answer in time
eq(#sent, 1, "no answer: nothing is changed")
eq(C.opts.asked, nil, "...and the next login tries again")
fresh(1, true) ; C.quiet_end()
C.cmd("off")
eq(C.opts.asked, true, "a choice of the player's own is remembered")

print(string.format("test_xmlcolours: %d check(s), %d failure(s)", checks, fail))
os.exit(fail > 0 and 1 or 0)
