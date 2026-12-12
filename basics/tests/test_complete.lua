-- Tab words for the room: the real nannybasics.lua, banner.lua and complete.lua against fakes.
--   luajit basics/tests/test_complete.lua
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
os.remove(getMudletHomeDir() .. "/nanny_complete.txt")
os.remove(getMudletHomeDir() .. "/nanny_complete_rooms.txt")

local function widget(o)
  local w = { o = o }
  setmetatable(w, { __index = function() return function() end end })
  function w:echo(s) self.text = s end
  function w:move(x, y) self.x, self.y = x, y end
  function w:resize(a, b) self.w, self.h = a, b end
  function w:show() self.shown = true end
  function w:hide() self.shown = false end
  return w
end
Geyser = setmetatable({ Container = { new = function(_, o) return widget(o) end },
  Label = { new = function(_, o) return widget(o) end },
  Gauge = { new = function(_, o) local g = widget(o) ; g.front, g.back, g.text = widget(), widget(), widget() ; return g end } },
  { __index = function() return any end })

-- the command line's suggestions and blacklist, and the triggers and handlers made
local sugg, black, handlers, lineFn, promptFn = {}, {}, {}, nil, nil
-- and the order they were added in, as an ordering Mudlet offers them to Tab
local suggOrder = {}
function addCmdLineSuggestion(w) sugg[w] = true ; suggOrder[#suggOrder + 1] = w end
function removeCmdLineSuggestion(w)
  sugg[w] = nil
  for i = #suggOrder, 1, -1 do if suggOrder[i] == w then table.remove(suggOrder, i) end end
end
function addCmdLineBlacklist(w) black[w] = true end
function registerAnonymousEventHandler(ev, f) handlers[ev] = f ; return ev end
function killAnonymousEventHandler() end
local nextId = 0
function tempRegexTrigger(p, f) nextId = nextId + 1 ; if p == "^" then lineFn = f end ; return nextId end
function tempPromptTrigger(f) promptFn = f ; return "prompt" end
function killTrigger(id) if id ~= "prompt" then lineFn = nil end end

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics
dofile(HERE .. "banner.lua")

-- the mapper: room 7 has a hidden way and two monsters seen
elro = { mobs = { rows = function(id) return id == 7 and { { "A very large boar", 3 }, { "Bubba the guard", 1 } } or {} end } }
function roomExists(id) return id == 7 or id == 8 end
function getRoomArea() return 1 end
function getRoomName(id) return "room " .. id end
function getSpecialExitsSwap(id) return id == 7 and { ["climb mountain"] = 8 } or {} end
dofile(HERE .. "complete.lua")
local C = N.complete

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function game(...) for _, l in ipairs({ ... }) do line = l ; if lineFn then lineFn() end end end
local function prompt() if promptFn then promptFn() end end
local function arrive(num, exits)
  gmcp.Room = { Info = { num = num, exits = exits } }
  handlers["gmcp.Room.Info"]()
end

eq(C.on, true, "on from the start")
eq(black.there and black.obvious, true, "common words are blacklisted for Tab")

arrive(7, { north = 8, enter = 8 })
eq(sugg["climb mountain"], true, "a hidden exit from the map, whole")
eq(sugg.mountain, true, "...and its last word")
eq(sugg.enter, true, "a listed special exit")
eq(sugg.north, nil, "compass exits are not offered")
eq(sugg.boar, true, "a monster seen here")
eq(sugg.bubba and sugg.guard, true, "...each word of its name")
eq(sugg.very, nil, "...not the filler")

game("A dusty clearing.", "An old <weapon>signpost</weapon> leans over the lever's rusty base.",
  "There are two obvious exits: north and enter.")
prompt()
eq(sugg.signpost, true, "the description's words, tags cut")
eq(sugg.lever, true, "...a possessive loses its 's")
eq(sugg.rusty and sugg.dusty and sugg.clearing, true, "...and the rest")
eq(sugg.obvious, nil, "...not the common ones")
eq(sugg.there, nil, "...nor 'there'")

handlers.sysDataSendRequest(nil, "exa signpost")
game("The signpost points towards Gnarlwood and a hidden ravine beyond the ridge.")
prompt()
eq(sugg.gnarlwood and sugg.ravine and sugg.ridge, true, "what exa answered is offered")
eq(C.kept[7][1], "signpost", "...the thing looked at is kept first")
eq(C.kept[7][#C.kept[7]], "ridge", "...the answer's words after it, newest last")

handlers.sysDataSendRequest(nil, "north")
eq(lineFn, nil, "walking reads nothing")

arrive(8, {})
eq(sugg.signpost, nil, "leaving the room takes its words away")
eq(sugg["climb mountain"], nil, "...and its exits")
game("A windy ledge.")
prompt()
eq(sugg.windy and sugg.ledge, true, "the new room's words")

-- kept across a reload of the words from disk
C.load()
arrive(7, {})
eq(sugg.gnarlwood, true, "back in the room, what looking found is there before you look")
prompt()
eq(sugg.gnarlwood, true, "...and stays after its text")

-- short answers keep their words but not the thing looked at
handlers.sysDataSendRequest(nil, "search bush")
game("You find nothing special.")
prompt()
eq(sugg.bush, nil, "a short answer does not make the thing real")

C.cmd("forget")
eq(sugg.gnarlwood, nil, "'forget' clears this room's")
eq(C.kept[7], nil, "...from memory too")

C.cmd("off")
eq(next(sugg), nil, "'off' takes every word away")
arrive(7, {})
eq(next(sugg), nil, "...and none come back while off")
C.cmd("on")
eq(sugg.boar, true, "'on' brings them back")

-- the hidden exit with several commands, to a room the map has no name for
getRoomName = function(id) return id == 8 and "" or "room " .. id end
function getSpecialExitsSwap(id) return id == 7 and { ["open gate;;go gate"] = 8 } or {} end
arrive(7, {})
eq(sugg["open gate"] and sugg["go gate"], true, "each command of a hidden exit")

-- the hint: what the room offers for the word being typed
local hint = "unset"
local real_set = C.set_hint
C.set_hint = function(w) hint = w and table.concat(w, ",") or false ; real_set(w) end
local typed = ""
function getCmdLine() return typed end
function getSpecialExitsSwap(id) return id == 7 and { ["climb mountain"] = 8 } or {} end
arrive(7, {})
game("A clearing with a cliff.")
prompt()
typed = "c" ; C.peek()
eq(hint, false, "one letter typed: no hint yet")
typed = "cl" ; C.peek()
eq(hint, "climb mountain,clearing,cliff", "the room's words that start with what is typed, exits first")
typed = "climb m" ; C.peek()
eq(hint, "mountain", "only the last word is completed, as Tab does")
typed = "mountain" ; C.peek()
eq(hint, false, "a word typed whole has nothing to add")
typed = "say hi " ; C.peek()
eq(hint, false, "after a space, nothing")
typed = "BO" ; C.peek()
eq(hint, "boar", "case is ignored")
hint = "unset" ; C.peek()
eq(hint, "unset", "the same line is not looked at twice")
C.keep(7, { "inscription" })
typed = "exa " ; C.peek()
eq(hint, "inscription,boar,bubba,guard,clearing,cliff", "after exa, the room's things: found, monsters, description")
typed = "look at " ; C.peek()
eq(hint ~= false and hint:find("mountain", 1, true), nil, "...not the exits")
typed = "exa cl" ; C.peek()
eq(hint, "climb mountain,clearing,cliff", "a letter narrows them as before")
typed = "exa cl" ; C.peek()
eq(C.hint.shown, true, "the hint box shows")
eq(C.hint.y + C.hint.h <= 1143 and C.hint.y + C.hint.h > 1100, true, "...at the bottom of the text, above the input")
eq(C.hint.x + C.hint.w <= 2560 and C.hint.x > 1280, true, "...at its right")
eq(C.hint.text:find("climb mountain", 1, true) ~= nil, true, "...with the words")
local many = {}
for i = 1, 40 do many[i] = "thingamajig" .. i end
C.set_hint(many)
eq(C.hint.text:find("+", 1, true) ~= nil and C.hint.text:find("thingamajig40", 1, true) == nil, true,
  "more words than fit: the rest counted, not drawn")
eq(C.hint.w <= 2560 * 0.6, true, "...in at most 60% of the text's width")
typed = "say " ; C.peek()
eq(hint, false, "other verbs list nothing")
eq(C.hint.shown, false, "...and the box hides")
arrive(8, {})
C.peek()
eq(hint, false, "a new room looks again")
C.cmd("off")
typed = "bo" ; C.peek()
eq(hint, false, "off: no hint")
C.cmd("on")

-- an exit of two commands: whole, joined by the player's separator, not each alone
function roomExists(id) return id == 7 or id == 8 or id == 9 end
function getSpecialExitsSwap(id) return id == 9 and { ["move rocks;;sqgp"] = 8 } or {} end
function getCommandSeparator() return ";" end
arrive(9, { north = 8 })
eq(sugg["move rocks;sqgp"], true, "two commands, joined by the separator")
eq(sugg["move rocks"], nil, "...not the first alone")
eq(sugg.rocks, true, "...its later words still")
function getCommandSeparator() return "" end
C.refresh()
eq(sugg["move rocks"], true, "no separator: each command alone")
eq(sugg.sqgp, true, "...both of them")

-- a route to a room the map names: offered as that room, and typing it walks the route
local aliases = {}
tempAlias = function(rx, fn) aliases[#aliases + 1] = { rx = rx, fn = fn } return #aliases end
killAlias = function() end
getRoomName = function(id) return id == 8 and "The Top of the Stairs." or "room " .. id end
function getCommandSeparator() return ";" end
arrive(9, { north = 8 })
eq(sugg["top of the stairs"], true, "a route is offered as the room it leads to, without its article")
eq(sugg["move rocks;sqgp"], nil, "...not as its commands")
eq(aliases[#aliases] and aliases[#aliases].rx, "(?i)^(?:the |an? )?top of the stairs$",
   "...and an alias walks it, typed with its article or without")
local walked = {}
send = function(c) walked[#walked + 1] = c end
aliases[#aliases].fn()
eq(table.concat(walked, "|"), "move rocks|sqgp", "...sending each command")
getRoomName = function(id) return id == 8 and "" or "room " .. id end

-- Tab's order: the hint's, special exits first
local cmdLine = ""
function getCmdLine() return cmdLine end
function getCommandSeparator() return ";" end
local function tabWords(part)
  local out = {}
  for _, w in ipairs(suggOrder) do if w:sub(1, #part) == part and #w > #part then out[#out + 1] = w end end
  return out
end
-- the case seen live: 'mo' with a special exit "move rocks;sqgp" and a monster "mobat" in the room
C.on = true
elro.mobs.rows = function(id) return id == 9 and { { "A mobat", 1 } } or {} end
mudlet = { supports = { orderedCmdLineSuggestions = true } }
C.offered = nil
arrive(9, {})
cmdLine = "mo" ; C.peek()
eq(C.matches("mo")[1], "move rocks;sqgp", "the hint shows the special exit first")
eq(table.concat(tabWords("mo"), ","), table.concat(C.matches("mo"), ","), "ordered Mudlet: Tab offers the hint's words in its order")
mudlet = { supports = {} }
C.offered = nil
cmdLine = "mob" ; C.peek()
cmdLine = "mo" ; C.peek()
eq(table.concat(suggOrder, ","), "move rocks;sqgp", "stock Mudlet: while a word is typed, only the hint's first match is offered")
cmdLine = "" ; C.peek()
eq(sugg.mobat and sugg["move rocks;sqgp"], true, "...and every word again once nothing is typed")
mudlet = nil

os.remove(getMudletHomeDir() .. "/nanny_complete.txt")
os.remove(getMudletHomeDir() .. "/nanny_complete_rooms.txt")
print(string.format("%d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
