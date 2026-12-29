-- 'nanny peek': two profiles, each with its own globals, one showing the other's latest lines.
--   luajit basics/tests/test_peek.lua
local HERE = (arg and arg[0] or ""):match("^(.*[/\\])tests[/\\]") or "./"
local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then fails = fails + 1 ; print("FAIL " .. what .. "  got " .. tostring(got) .. " want " .. tostring(want)) end
end

local clock, profiles, files = 1000, {}, {}
local function profile(name)
  local e = setmetatable({}, { __index = _G })
  e._G = e
  local p = { name = name, env = e, buf = {}, handlers = {}, timers = {}, shown = {}, title = nil, copied = 0 }
  profiles[#profiles + 1] = p
  local cur, id = 0, 0
  e.NannyBasics = { place = { channels = "c2" }, SIDE_W = 0.4 }
  e.gmcp = { Char = { Vitals = { hp = 100, maxhp = 200, sp = 50, maxsp = 60 } } }
  function e.getEpoch() return clock end
  function e.getProfileName() return name end
  function e.getMudletHomeDir() return name end
  function e.calcFontSize() return 6, 13 end
  function e.cecho() end
  function e.getFont() return "Main Mono" end
  function e.getLastLineNumber() return #p.buf - 1 end
  function e.moveCursor(_, _, n) cur = n end
  function e.moveCursorEnd() cur = #p.buf - 1 end
  function e.deselect() end
  function e.getLines(from, to)
    local r = {}
    for i = from, math.min(to, #p.buf) - 1 do r[#r + 1] = p.buf[i + 1] end
    return r
  end
  function e.getCurrentLine() return p.buf[cur + 1] end
  function e.copy2decho() p.copied = p.copied + 1 ; return (p.tag or "*") .. p.buf[cur + 1] end
  function e.registerAnonymousEventHandler(ev, f) p.handlers[ev] = f ; return ev end
  function e.killAnonymousEventHandler(ev) p.handlers[ev] = nil end
  function e.tempTimer(s, f) id = id + 1 ; p.timers[id] = { every = s, at = clock + s, f = f } ; return id end
  function e.killTimer(i) p.timers[i] = nil end
  function e.raiseGlobalEvent(ev, ...)
    local a = { ... }
    for _, o in ipairs(profiles) do
      if o ~= p and o.handlers[ev] then a[#a + 1] = name ; o.handlers[ev](ev, unpack(a)) ; a[#a] = nil end
    end
  end
  local box = { show = function() end, hide = function() end, move = function() end, resize = function() end }
  e.NannyXml = { stack = {}, on_line = function(_, f) p.xml = f end }
  function e.expandAlias(s) p.did[#p.did + 1] = s end
  function e.send(s) p.did[#p.did + 1] = "send:" .. s end
  p.cmd = {}
  function e.clearCmdLine(l) p.cmd[l or "main"] = "" end
  function e.getCmdLine(l) return p.cmd[l or "main"] end
  e.mudlet = { key = { Return = 13 }, keymodifier = { Alt = 8, Shift = 4 } }
  function e.tempKey(mods, code, f) p.key = { mods = mods, code = code, f = f } return 1 end
  function e.killKey() p.key = nil end
  p.did = {}
  local widget = setmetatable({}, { __index = function() return function() end end })
  local line = setmetatable({ setAction = function(_, f) p.type = f end }, { __index = function() return function() end end })
  e.Geyser = { Label = { new = function() return widget end }, CommandLine = { new = function() return line end },
    Container = { new = function() return box end }, MiniConsole = { new = function()
    return { clear = function() p.shown = {} end,
             setFont = function(_, f) p.font = f end, setFontSize = function(_, s) p.size = s end,
             decho = function(_, s) for l in s:gmatch("[^\n]+") do p.shown[#p.shown + 1] = l end end } end } }
  local slot, closed
  e.MudletBorders = {
    slot = function(_, s) slot = s ; if closed then s.on_hide() else s.cb(0, 0, 300, 200) end end,
    open = function() if closed then closed = false ; slot.cb(0, 0, 300, 200) end end,
    close = function() closed = true ; slot.on_hide() end,
    set_title = function(_, s) p.title = s end }
  e.io = { open = function(path, m)
    if m == "w" then return { write = function(_, ...) files[path] = table.concat({ ... }) end, close = function() end } end
    if not files[path] then return nil end
    local nextLine = files[path]:gmatch("([^\n]*)\n")
    return { read = function() return nextLine() end, close = function() end }
  end }
  function p.load()
    local f = assert(loadfile(HERE .. "peek.lua"))
    setfenv(f, e)
    f()
    p.P = e.NannyBasics.peek
  end
  p.load()
  p.P.less = false          -- the first part sees everything
  return p
end

local function run(s)
  local to = clock + s
  while true do
    local best
    for _, p in ipairs(profiles) do
      for _, t in pairs(p.timers) do if t.at <= to + 1e-9 and (not best or t.at < best.at) then best = t end end
    end
    if not best then break end
    clock = best.at
    best.at = best.at + best.every
    best.f()
  end
  clock = to
end

local a, b = profile("NannyMud Hero"), profile("NannyMud Helper")
for i = 1, 100 do b.buf[i] = "old " .. i end
b.buf[101] = ""
run(20)
eq(b.copied, 0, "nobody looks: nothing is copied")
eq(next(b.timers), nil, "...and no timer runs")

a.P.cmd("")
run(2)
eq(#a.shown, 29, "opened: the latest lines")
eq(a.shown[29], "*old 100", "...up to the last, with its colours")
eq(a.title, "Helper   hp 100/200  sp 50/60", "the title names the profile and its health")
eq(#b.shown, 0, "nothing the other way")

b.buf[101] = "You hit the rat."
b.buf[102] = ""
run(1)
eq(a.shown[30], "*You hit the rat.", "a new line")
b.buf[102] = "> "
run(2)
eq(#a.shown, 30, "a bare prompt is left out")
b.buf[102] = "> link rat"
b.buf[103] = "You link."
b.buf[104] = ""
run(1)
eq(a.shown[31], "*> link rat", "the command typed at the prompt")
eq(a.shown[32], "*You link.", "...and its answer")
b.buf[104] = "half a li"
run(0.3)
b.buf[104] = "half a line"
run(1)
eq(a.shown[33], "*half a line", "a line still growing is sent once, whole")
eq(#a.shown, 33, "...and only once")

b.env.gmcp.Char.Vitals.sp = 10
run(1)
eq(a.title, "Helper   hp 100/200  sp 10/60", "its health follows, with no new line")

for i = 1, 500 do b.buf[#b.buf + 1] = "spam " .. i end
b.copied = 0
run(3)
eq(a.shown[#a.shown], "*spam 500", "a flood: the end of it")
eq(b.copied <= 31, true, "...without copying all of it")

local m = #a.shown
for _, l in ipairs({ "You are in a large open grassy place just south of the village church, which",
    "dominates the scene. The main village lies over to the east and Ingis lane",
    "leads off south. To the west, there is a humpback bridge crossing a wide",
    "river, and beyond that, untamed wilderness.", "It is late morning; the sun hangs high in the sky.",
    "  There are four obvious exits: east, west, north and south.",
    "Hero aggressively triple hammer punched Sylvan warrior. Back, arm, abdomen!", "[Party] Experience points divided.",
    "The big brown bear with the scar over its left eye misses you by a wide margin.", "You hit it.", "" }) do
  b.buf[#b.buf + 1] = l
end
run(2)
eq(#a.shown, m + 7, "a paragraph the game wrapped is one line again")
eq(a.shown[m + 1]:match("wilderness%.$") and "whole", "whole", "...to its end")
eq(a.shown[#a.shown], "*You hit it.", "two messages stay two")
eq(a.shown[m + 5], "*[Party] Experience points divided.", "...whatever the second begins with")

local keep = {}
for i = 401, #b.buf do keep[#keep + 1] = b.buf[i] end
b.buf = keep
local n = #a.shown
run(1)
eq(#a.shown, n, "old lines dropped from the buffer: nothing twice")
b.buf[#b.buf + 1] = "after"
b.buf[#b.buf + 1] = ""
run(1)
eq(a.shown[#a.shown], "*after", "...and it goes on")
eq(#a.shown, n + 1, "...with just the new one")

a.type("link rat")
eq(b.did[1], "link rat", "typed in the pane: done over there, aliases and all")
eq(#a.did, 0, "...and not here")
a.type("")
eq(b.did[2], "send:", "an empty line goes too, for the pager")

local c = profile("NannyMud Third")
c.buf = { "third" , "" }
run(10)
eq(a.title:match("^%S+"), "Helper", "a third profile does not mix in")
a.P.cmd("third")
run(2)
eq(a.shown[1], "*third", "named: that one is shown")
eq(#a.shown, 1, "...alone")
run(20)
eq(next(b.timers), nil, "the one no longer looked at has stopped")

a.type("look")
eq(#b.did, 2, "it goes to the profile shown")
eq(c.did[1], "look", "...and to no other")
a.P.cmd("off")
run(20)
eq(next(a.timers) or next(c.timers), nil, "hidden: nothing runs anywhere")
eq(files["NannyMud Hero/nanny_peek.txt"], "third\n10\nall\n", "the choice is kept")
a.P.cmd("nosuch")
run(2)
eq(a.title, "Peek: no profile 'nosuch' with NannyBasics open", "nobody by that name")
a.type("look")
eq(#b.did + #c.did, 3, "...nothing is sent anywhere")

a.P.cmd("helper")
run(2)
eq(a.shown[#a.shown], "*after", "back to the first")
eq(a.font, "Main Mono", "the main window's font")
a.P.cmd("size 13")
run(2)
eq(a.size, 13, "a size of its own")
eq(a.shown[#a.shown], "*after", "...with its lines printed again")
a.P.size, a.size = 8, nil
a.load()
eq(a.size, 13, "...kept")
run(2)
eq(a.shown[#a.shown], "*after", "after a reload it goes on")
b.P.cmd("hero")
a.buf = { "Hero's line", "" }
run(2)
eq(b.shown[1], "*Hero's line", "both ways at once")


-- ---- only what is new ----
a.P.cmd("off") ; b.P.cmd("off") ; c.handlers = {}
run(30)
a.env.NannyBasics.st, b.env.NannyBasics.st = { name = "Hero" }, { name = "Helper" }
a.buf, b.buf = { "" }, { "" }
local function both(mine, theirs)      -- the same moment in both windows; what the pane adds
  a.P.freeUntil = 0
  a.shown = {}
  a.buf[#a.buf] = mine ; a.buf[#a.buf + 1] = ""
  b.buf[#b.buf] = theirs ; b.buf[#b.buf + 1] = ""
  run(3)
  return table.concat(a.shown, "|")
end
a.P.cmd("less") ; a.P.cmd("helper") ; run(2)
eq(both("The rat died.", "The rat died."), "", "the same line is left out")
eq(both("The sylvan warrior missed you.", "The sylvan warrior missed Hero."), "", "...and nearly the same")
eq(both("You killed the sylvan warrior.", "Hero killed the sylvan warrior."), "", "...and what I did")
eq(both("Helper starts to mumble and after awhile she creates a Ward.", "You start to mumble and after awhile you create a Ward."), "", "...and what I saw it do")
b.handlers.sysDataSendRequest()
eq(both("Helper starts to mumble and after awhile she creates a Ward.", "You start to mumble and after awhile you create a Ward."), "*You start to mumble and after awhile you create a Ward.", "...but not when it was its own command")
b.handlers.sysDataSendRequest()
eq(both("Your mind is too exhausted.", "> Your mind is too exhausted."), "*> Your mind is too exhausted.", "...nor when it failed")
b.handlers.sysDataSendRequest()
eq(both("The rat missed you.", "The rat missed Hero."), "", "...the fight around it stays out")
run(4)
local function attack(s, carried, open)
  b.env.NannyXml.stack = open and { "attacked" } or {}
  b.xml({ text = s, spans = { { 0, #s, "attacked", 1 } }, carried = { attacked = carried } })
end
for i = 1, 2 do
  attack("The rat scratches you.")
  eq(both("The rat scratches Helper.", "The rat scratches you."), "*The rat scratches you.", "a hit on it always shows, time " .. i)
end
attack("The rat bites you hard.")
eq(both("The rat bites Helper hard.", "7: The rat bites you hard."), "*7: The rat bites you hard.", "...with its tier in front")
attack("The rat missed you.")
eq(both("The rat missed Helper.", "The rat missed you."), "", "...a miss does not")
attack("Class: 'attacked' ('attacked') boldgreen")
eq(b.P.hurt["Class: 'attacked' ('attacked') boldgreen"], nil, "...nor the game's list of colours")
run(20)
eq(both("The rat scratches Helper.", "The rat scratches you."), "", "...nor the same words without an attack")
attack("The hollow sentry of the northern road", false, true) ; attack("missed you.", true)
eq(next(b.P.hurt), nil, "...nor a miss told over two lines")
attack("The hollow sentry of the northern road", false, true) ; attack("scratches you.", true)
eq(b.P.hurt["The hollow sentry of the northern road"] ~= nil and b.P.hurt["scratches you."] ~= nil, true, "a hit over two lines: both")
b.P.hurt = {}
run(4)
eq(both("Helper missed the rat.", "You missed the rat."), "", "...and its own blows later on")
eq(both("You leave south.", "Someone leaves south."), "", "in the dark: someone is not news")
eq(both("The orc parries your blow.", "Someone parries Someone's blow."), "", "...nor is a fight it cannot see")
eq(both("You swing.", "Someone tells you: over here"), "*Someone tells you: over here", "...but a tell is")
eq(both("Hall.", "A dark room."), "*A dark room.", "the first dark room shows")
eq(both("Cellar.", "A dark room."), "", "...the next ones do not")
eq(both("You swing.", "Suddenly, Hero's face seems very peaceful. Then she attacks Orc."), "", "about me, without starting with my name")
eq(both("Hall.", "A wasp called Buzz."), "", "a pet standing in the room")
eq(both("Hall.", "A wasp called Buzz stings you."), "*A wasp called Buzz stings you.", "...but not what one does to it")
b.tag = "<128,128,0:0,0,0>"
for i = 1, 2 do
  b.handlers.sysDataSendRequest("sysDataSendRequest", "mward on hero")
  eq(both("Ok.", "> mward on hero"), "<128,128,0:0,0,0>> mward on hero", "its own command shows, my name in it or not, time " .. i)
end
b.tag = nil
eq(both("Ok.", "> mward on hero"), "", "...but only when it was one")
b.handlers.sysDataSendRequest("sysDataSendRequest", "sesame")
run(1)
eq(table.concat(b.P.echoes), "", "a command that is not shown there is not passed on")
-- a walk: prompts are taken out of my window again, and it shows more than a few rooms at once
a.shown = {}
a.buf[#a.buf] = "Tall reeds sway along the muddy bank of a brook." ; a.buf[#a.buf + 1] = "> " ; a.buf[#a.buf + 1] = "> "
run(0.6)
a.buf[#a.buf] = nil ; a.buf[#a.buf] = ""
run(0.6)
b.buf[#b.buf] = "Tall reeds sway along the muddy bank of a brook." ; b.buf[#b.buf + 1] = ""
run(3)
eq(#a.shown, 0, "a prompt taken away does not make it forget what I read")
a.buf[#a.buf] = "An old mill stands here with broken wings." ; a.buf[#a.buf + 1] = ""
run(1)
for i = 1, 350 do a.buf[#a.buf] = "Step " .. i .. " of the long road." ; a.buf[#a.buf + 1] = "" end
b.buf[#b.buf] = "An old mill stands here with broken wings." ; b.buf[#b.buf + 1] = ""
run(3)
eq(#a.shown, 0, "...nor do many rooms at once")
run(20)
for i = 1, 60 do table.remove(a.buf, 1) end
a.buf[#a.buf] = "Moss covers the fallen northern tower." ; a.buf[#a.buf + 1] = "" ; run(0.6)
for i = 1, 200 do table.remove(a.buf, 1) end
b.buf[#b.buf] = "Moss covers the fallen northern tower." ; b.buf[#b.buf + 1] = ""
run(3)
eq(#a.shown, 0, "...nor old lines thrown away")
eq(both("Ok.", "Hero puts elven pants and a leather armour in a backpack."), "", "my own doing in other words")
eq(both("** HP: 300/345   SP: 1/339", "** HP: 345/345   SP: 339/339"), "", "the health the title shows")
eq(both("You swing.", "Your mind is too exhausted."), "*Your mind is too exhausted.", "news of its own shows")
eq(both("You swing.", "Hero tells you: heal me please"), "*Hero tells you: heal me please", "...a tell from me too")
eq(both("You swing.", "Bob tells you: hello there"), "*Bob tells you: hello there", "...and one from another")
eq(both("The rat scratches you.", "Your Spirit Link to the rat has been broken."), "*Your Spirit Link to the rat has been broken.", "...and a broken link")
eq(both("You are in a large open grassy place, which dominates", "You are in a large open grassy place, which"), "", "wrapped at another word: still the same")
run(20)
a.shown = {}
b.buf[#b.buf] = "The rat died." ; b.buf[#b.buf + 1] = ""
run(3)
eq(#a.shown, 1, "the same words long after mine are news")
a.buf[#a.buf] = "A small outpost." ; a.buf[#a.buf + 1] = "" ; run(1)
a.shown = {}
a.type("look")
b.buf[#b.buf] = "A small outpost." ; b.buf[#b.buf + 1] = ""
run(1)
eq(a.shown[1], "*A small outpost.", "the answer to what I typed there shows in full")
a.P.cmd("all") ; run(2)
a.shown = {}
eq(both("The rat died.", "The rat died."), "*The rat died.", "'all' shows everything")
-- Alt+Shift+Enter on the main line
eq(a.key and a.key.mods .. " " .. a.key.code, "12 13", "bound to Alt+Shift+Enter")
b.did, a.cmd = {}, { main = "link rat", NannyPeekInput = "wave" }
a.key.f()
eq(table.concat(b.did, ","), "link rat", "the main line's text is done by the other")
eq(a.cmd.main .. "/" .. a.cmd.NannyPeekInput, "/", "...and is gone from the line")
a.cmd = { main = " ", NannyPeekInput = "wave" }
a.key.f()
eq(table.concat(b.did, ","), "link rat,wave", "the main line empty: the pane's own text")
a.cmd = { main = "", NannyPeekInput = "" }
a.key.f()
eq(#b.did, 2, "nothing typed: nothing sent")
local from = a.P.from
a.P.from, a.cmd = nil, { main = "link rat" }
a.key.f()
eq(#b.did .. a.cmd.main, "2link rat", "nobody answers: the text stays")
a.P.from = from
a.P.cmd("off")
a.key.f()
eq(#b.did .. a.cmd.main, "2link rat", "the pane hidden: the text stays")
run(20)
eq(next(a.timers), nil, "hidden: nothing runs")

print(string.format("%d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
