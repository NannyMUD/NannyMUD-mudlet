-- maprecordroute: the known way through rooms the map does not show, recorded as one edge
-- from where it started to the room its last step lands in; and maprecordundo.
--   cd .../mapper && luajit analysis/test_route.lua
dofile("analysis/engine_load.lua")

local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fails = fails + 1
    print("FAIL " .. what .. "  got " .. tostring(got) .. " want " .. tostring(want))
  end
end

local SPECIAL = {}
function getSpecialExits(id) return SPECIAL[id] or {} end
function addSpecialExit(a, b, cmd) SPECIAL[a] = SPECIAL[a] or {} ; SPECIAL[a][cmd] = b end
function removeSpecialExit(id, cmd) if SPECIAL[id] then SPECIAL[id][cmd] = nil end end
local SENT = {}
function send(c) SENT[#SENT + 1] = c end
local TIMERS = {}
function tempTimer(_, fn) TIMERS[#TIMERS + 1] = fn ; return #TIMERS end
local function settle() local id = elro.rec and elro.rec.settle ; if id then TIMERS[id]() end end
function killTimer() end
cecho = function() end
elro.smap = {} ; elro.save_smap = function() end
elro.flush_dirty = function() return 0 end ; elro.flush = elro.flush_dirty

local function out(id, dir) elro.nmp_room({ id = id, from = 0, dir = dir, name = "Out " .. id,
  area = "maze", exits = "north,south" }) end

-- 1. the route is sent as given and recorded from where it started to where it came out
elro.onRoom(1, 0, "none", "Entrance", "maze", "north", "outdoors")
elro.route_start("n, e ,climb tree,s")
eq(table.concat(SENT, "|"), "n|e|climb tree|s", "the steps are sent as given, trimmed")
out(5, "s")
eq(elro.rec ~= nil, true, "nothing is recorded until the moves go quiet")
settle()
eq(elro.smap["1:5"], "n;;e;;climb tree;;s", "recorded as one edge 1 -> 5")
eq(elro.has_special(1, 5), true, "...and as a special exit Mudlet can route over")
eq(elro.smap["5:1"], nil, "one way only")
eq(elro.rec, nil, "the recorder is disarmed")

-- 2. maprecordundo takes it back
elro.rec_undo()
eq(elro.smap["1:5"], nil, "undo removes the edge")
eq(elro.has_special(1, 5), false, "...and the special exit")
elro.rec_undo()
eq(elro.smap["1:5"], nil, "a second undo has nothing to take back")

-- 3. undo puts back the recording it replaced
elro.smap["1:5"] = "old" ; addSpecialExit(1, 5, "old")
elro.current = 1
elro.route_start("n,e")
out(5, "e")
settle()
eq(elro.smap["1:5"], "n;;e", "a new route replaces the old recording")
elro.rec_undo()
eq(elro.smap["1:5"], "old", "undo puts the old recording back")
eq(SPECIAL[1] and SPECIAL[1]["old"], 5, "...and its special exit")
eq(SPECIAL[1] and SPECIAL[1]["n;;e"], nil, "...without the new one")

-- 4. fences: a first step into a mapped room, a way back to the start, too many steps
elro.current = 1 ; elro.smap = {}
elro.route_start("climb rope")
elro.nmp_room({ id = 2, from = 1, dir = "climb rope", name = "Mapped", area = "maze", exits = "down" })
eq(elro.rec, nil, "a first step into a mapped room abandons the route")
eq(elro.lastRec ~= nil and elro.lastRec.to == 2, false, "...and nothing is offered for undo")
elro.current = 1
elro.route_start("n,s")
out(1, "s")
settle()
eq(elro.rec, nil, "coming back to the start abandons the route")
eq(elro.smap["1:1"], nil, "...and records nothing")

-- 5. a route whose early steps land in mapped rooms by a hidden way: it ends on the LAST room
elro.current = 1 ; elro.smap = {}
elro.route_start("climb up,jump,n")
out(864, "X")
out(867, "X")
elro.nmp_room({ id = 866, from = 867, dir = "n", name = "Cloud south", area = "maze", exits = "north" })
settle()
eq(elro.smap["1:866"], "climb up;;jump;;n", "recorded to the room the last step landed in")
eq(elro.smap["1:864"], nil, "...not to the first room the route passed")
eq(elro.rec, nil, "the recorder is disarmed")
elro.current = 1
SENT = {}
elro.route_start(string.rep("n,", elro.routeMax + 1))
eq(#SENT, 0, "a route longer than routeMax is refused before anything is sent")
eq(elro.rec, nil, "...and nothing is armed")

-- 6. maprecordmove: a hidden move (from 0, a move_object) records; one back to the start does not
elro.current = 1 ; elro.smap = {}
elro.rec_start("pull lever")
out(9650, "X")
eq(elro.smap["1:9650"], "pull lever", "a hidden move from the armed room is recorded")
elro.current = 1
elro.rec_start("pull lever")
out(1, "X")
eq(elro.rec, nil, "a hidden move back into the armed room abandons the recording")
eq(elro.smap["1:1"], nil, "...and records nothing")

-- 7. maphidden: a hidden move after commands is noted, not drawn; keep records it
elro.current = 1 ; elro.smap = {} ; elro.hidden = {} ; elro.hidSent = {}
elro.sent_push("climb up")
out(864, "X")
eq(#elro.hidden, 1, "a hidden move after a command is noted")
eq(elro.smap["1:864"], nil, "...and not drawn")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, "|"), "climb up", "...with the command sent")
eq(#elro.hidden_from(1), 1, "...offered where it starts")
eq(elro.hidden_to(864) == elro.hidden[1], true, "...and where it came out")
elro.sent_push("down")
elro.nmp_room({ id = 1, from = 864, dir = "down", name = "Entrance", area = "maze", exits = "north" })
eq(#elro.hidden, 1, "an ordinary move is not noted")
out(9650, "X")
eq(#elro.hidden, 1, "a move with no command sent (a summons) is not noted")
elro.current = 1
elro.rec_start("pull lever")
out(9651, "X")
eq(#elro.hidden, 1, "a move being recorded is not noted twice")
elro.cmd_hidden("keep 1")
eq(elro.smap["1:864"], "climb up", "keep records it as an exit")
eq(#elro.hidden, 0, "...and takes it off the list")
elro.rec_undo()
eq(elro.smap["1:864"], nil, "maprecordundo takes a kept way back")

-- 7b. a stretch through rooms off the map is one hidden way; looking around is left out
elro.current = 1 ; elro.hidden = {} ; elro.hidSent = {}
elro.sent_push("enter mirror")
elro.nmp_room({ id = -1, from = 1, dir = "enter mirror", name = "Hall", area = "", exits = "east,west" })
for _ = 1, 6 do
  elro.sent_push("west") ; elro.sent_push("look")
  elro.nmp_room({ id = -1, from = -1, dir = "west", name = "Hall", area = "", exits = "east,west" })
end
elro.sent_push("enter mirror")
out(4956, "enter mirror")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","),
   "enter mirror,west,west,west,west,west,west,enter mirror", "the whole stretch, without the looks")
elro.hidden = {}
elro.current = 1
for _ = 1, elro.hidMaxCmds + 1 do elro.sent_push("n") end
out(4957, "X")
eq(#elro.hidden, 0, "on the map, more commands than hidMaxCmds are not noted")

-- 7c. a command answered (its prompt back) with no room shown did not move you: left out
elro.hidden = {} ; elro.hidSent = {} ; elro.sentQ = {}
elro.current = 1
for _, c in ipairs({ "wither", "bane", "enrage" }) do elro.sent_push(c) ; elro.on_prompt() end
elro.sent_push("climb up")
out(4958, "X")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","), "climb up", "fight commands are left out")
-- a move the game sends no Room.Info for still prints the room's exits line: kept
elro.hidden = {} ; elro.sentQ = {}
elro.current = 1
elro.sent_push("climb down") ; elro.hid_moved() ; elro.on_prompt()
elro.sent_push("s")
out(4959, "s")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","), "climb down,s", "a step that showed a room is kept")

-- 7c2. someone spoken to sends you off after the prompt
elro.hidden = {} ; elro.hidSent = {} ; elro.sentQ = {}
elro.current = 1
elro.sent_push("say help") ; elro.on_prompt()
out(4961, "X")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","), "say help", "what was said is the way")
eq(elro.hidden[1] and elro.hidden[1].from, 1, "...from the room it was said in")
elro.hidden = {} ; elro.current = 1
elro.sent_push("say hello") ; elro.on_prompt()
elro.sent_push("climb up")
out(4962, "X")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","), "climb up", "talk is left out when a command explains the move")
elro.hidden = {} ; elro.current = 1
elro.sent_push("'hello") ; elro.on_prompt()
elro.sent_push("north")
elro.nmp_room({ id = 4963, from = 1, dir = "north", name = "Hall", area = "maze", exits = "south" })
elro.sentQ = {} ; elro.hidSent = {}
out(4964, "X")
eq(#elro.hidden, 0, "what was said in another room is no way")
elro.current = 1
elro.sent_push("say hello") ; elro.on_prompt()
elro.hidSaid.at = elro.hidSaid.at - elro.hidSaidMs - 1
out(4965, "X")
eq(#elro.hidden, 0, "nor is what was said long ago")
elro.current = 1
elro.sent_push("say help") ; elro.on_prompt()
elro.nmp_room({ id = -1, from = -1, dir = "X", name = "Cave", area = "", exits = "north" })
elro.sent_push("north")
out(4966, "north")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, ","), "say help,north", "also when it leads off the map first")

elro.hidden = {} ; elro.hidSent = {} ; elro.sentQ = {}
elro.current = 1 ; elro.hidLive = false
elro.sent_push("say help") ; elro.on_prompt()
out(4967, "X")
eq(#elro.hidden, 1, "also as the first room after a connection")
elro.current = 1 ; elro.hidLive = false
elro.sent_push("password") ; out(4968, "X")
eq(#elro.hidden, 1, "a login is still no way")
eq(elro.hidWhy[1]:find("first room", 1, true) ~= nil, true, "and it says why")
eq(elro.hidWhy[1]:find("password", 1, true), nil, "without the command")

-- the game names the room left, but no command
local function late(id, dir) elro.nmp_room({ id = id, from = 1, dir = dir, name = "Late " .. id, area = "maze", exits = "north" }) end
elro.hidden = {} ; elro.current = 1
elro.sent_push("say help") ; elro.on_prompt()
late(4969, "none")
eq(#elro.hidden, 1, "sent off late, with the room left named")
eq(elro.hidden[1] and elro.hidden[1].cmds[1], "say help", "...by what was said")
elro.hidden = {} ; elro.current = 1
elro.sent_push("say hello") ; elro.on_prompt()
elro.sent_push("north") ; late(4970, "north") ; elro.sentQ = {}
eq(#elro.hidden, 0, "a step after talk is a step")
elro.current = 1
late(4971, "none")
eq(#elro.hidden, 0, "with nothing said nothing is noted")
eq(elro.hidWhy[1]:find("names the room left", 1, true) ~= nil, true, "...and it says why")
-- so can a thing touched or drunk
local function noted() return elro.hidden[1] and table.concat(elro.hidden[1].cmds, ",") end
elro.current = 1
elro.sent_push("touch diamond") ; elro.on_prompt()
late(4980, "none")
eq(noted(), "touch diamond", "what was done is the way, long after its prompt")
eq(elro.comes_late(1, 4980, "touch diamond"), true, "...and known to come late")
eq(elro.comes_late(1, 4980, "north"), false, "...but a step never does")
eq(elro.comes_late(1, 4981, "touch diamond"), false, "...nor the same command to another room")
elro.hidden = {} ; elro.current = 1
elro.sent_push("drink drop") ; late(4982, "none") ; elro.sentQ = {}
eq(noted(), "drink drop", "also when its prompt has not come yet")
elro.hidden = {} ; elro.current = 1
elro.sent_push("say help") ; elro.on_prompt() ; elro.sent_push("touch lamp") ; elro.on_prompt()
late(4983, "none")
eq(noted(), "say help", "talk goes before other doings")
elro.hidden = {} ; elro.current = 1
elro.sent_push("touch lamp") ; elro.on_prompt()
elro.hidDid.at = elro.hidDid.at - elro.hidSaidMs - 1
late(4984, "none")
eq(#elro.hidden, 0, "what was done long ago is no way")
elro.current = 1
elro.sent_push("look lamp") ; elro.on_prompt() ; elro.sent_push("north") ; elro.on_prompt()
late(4985, "none")
eq(#elro.hidden, 0, "nor is looking, nor a step that led nowhere")
elro.current = 1 ; elro.hidLive = false
elro.sent_push("password") ; elro.on_prompt()
late(4986, "none")
eq(#elro.hidden, 0, "nor what was typed at the login")
do
  local f = elro.follow
  elro.follow = setmetatable({ leader = function() return "Bob" end, taken = function() return false end }, { __index = f })
  elro.current = 1
  elro.sent_push("touch lamp") ; elro.on_prompt()
  late(4987, "none")
  eq(#elro.hidden, 0, "nor what a follower did")
  elro.follow = f
end
local lead = elro.follow
elro.follow = setmetatable({ taken = function() return true end }, { __index = lead })
elro.current = 1
elro.sent_push("say come") ; elro.on_prompt()
late(4972, "none")
eq(#elro.hidden, 0, "a follower taken along after talk is no way")
elro.follow = lead

-- sent into the dark, which the game does not report: the next step names the room
local function dark(second)
  elro.hidden = {} ; elro.hidSent = {} ; elro.sentQ = {} ; elro.current = 1
  elro.sent_push("say help") ; elro.on_prompt()
  elro.sent_push("out")
  if second then elro.hidSent = {} end
  elro.nmp_room({ id = 4970, from = 4969, dir = "out", name = "Yard", area = "maze", exits = "north" })
  elro.sentQ = {}
  local h = elro.hidden[1]
  return h and h.from .. ">" .. h.to .. ":" .. table.concat(h.cmds, ",")
end
eq(dark(), "1>4969:say help", "a dark room is where the talk led")
eq(dark(true), "1>4969:say help", "...also when the step after it was answered")

-- 7d. a noted way the map links later (recorded another way) is no longer offered
elro.hidden = {} ; elro.sentQ = {}
elro.current = 1
elro.sent_push("pull chain")
out(4960, "X")
eq(#elro.hidden_from(1), 1, "noted")
elro.record_edge(1, 4960, { "pull chain" })
eq(#elro.hidden_from(1), 0, "...gone once the map has the way")
eq(elro.hidden_to(4960), nil, "...also where it came out")

-- 8. block: the room and the commands, wherever they lead; kept with the map
local UD = {}
setMapUserData = function(k, v) UD[k] = v end
getMapUserData = function(k) return UD[k] end
elro.hidBlock = nil ; elro.hidden = {}
elro.current = 1
elro.sent_push("climb rainbow")
out(500, "X")
eq(#elro.hidden, 1, "the rainbow is noted")
elro.cmd_hidden("block 1")
eq(#elro.hidden, 0, "block takes it off the list")
eq(UD["elro.hidblock"], "1\tclimb rainbow", "...and keeps the block with the map")
elro.current = 1
elro.sent_push("climb rainbow")
out(501, "X")
eq(#elro.hidden, 0, "the same commands from the same room are not noted, wherever they lead")
elro.current = 2
elro.sent_push("climb rainbow")
out(502, "X")
eq(#elro.hidden, 1, "...from another room they are")
-- a blocked way the game reports with its room (an ordinary special exit) is not drawn either
elro.current = 1
elro.nmp_room({ id = 503, from = 1, dir = "climb rainbow", name = "Bridge", area = "maze", exits = "down" })
eq(elro.smap["1:503"], nil, "a blocked command is not recorded as a special exit")
elro.hidBlock = nil
eq(elro.hid_blocks()["1\tclimb rainbow"], true, "the block is read back from the map")
elro.cmd_hidden("unblock 1")
eq(UD["elro.hidblock"], "", "unblock takes it off")

-- 9. a silent exit: 21 -crawl hole-> 31 shows a room but sends no Room.Info; 20-21 and 30-31
-- are joined east and west, as walked first
elro.hidBlock = nil ; UD = {} ; elro.offmap = nil ; elro.rec = nil ; elro.lastRec = nil
local function fresh() elro.smap = {} ; SPECIAL = {} ; elro.hidden = {} ; elro.hidSent = {} ; elro.sentQ = {} ; elro.silentWay = nil end
local EX = { [20] = "west", [21] = "east", [30] = "east", [31] = "west" }
local function info(id, from, dir) elro.nmp_room({ id = id, from = from, dir = dir, name = "R" .. id, area = "quarry", exits = EX[id] }) end
local function walk(cmd, id, from) elro.sent_push(cmd) ; info(id, from, cmd) ; elro.on_prompt() end
local function silent(cmd) elro.sent_push(cmd) ; elro.hid_moved() ; elro.on_prompt() end
fresh()
info(20, 0, "none") ; walk("west", 21, 20)
info(30, 0, "none") ; walk("east", 31, 30)
info(20, 0, "none") ; walk("west", 21, 20)
fresh()
silent("crawl hole")
eq(elro.current, 21, "an unknown silent exit: the map waits for the next step")
walk("west", 30, 31)
eq(#elro.hidden, 1, "one way noted")
eq(elro.hidden[1] and elro.hidden[1].to, 31, "...to the room the hole leads to")
eq(elro.hidden[1] and table.concat(elro.hidden[1].cmds, "|"), "crawl hole", "...without the step after it")
elro.cmd_hidden("keep 1")
eq(elro.smap["21:31"], "crawl hole", "kept")

-- the map follows a silent exit it knows, and the next step is an ordinary one
elro.current = 21
silent("crawl hole")
eq(elro.current, 31, "the map follows a known silent exit")
walk("west", 30, 31)
eq(elro.current, 30, "...and the step after it")
eq(#elro.hidden, 0, "...with nothing noted")
elro.current = 21
elro.sent_push("crawl hole") ; elro.on_prompt()
eq(elro.current, 21, "no room shown: the crawl failed, the map stays")
elro.hidSent = {}
silent("open box")
eq(elro.current, 21, "another command that shows an exits line moves nobody")

-- a burst whose Room.Info overtakes the text of the crawl before it
fresh() ; elro.record_edge(21, 31, { "crawl hole" }) ; elro.record_edge(30, 20, { "crawl hole" })
elro.current = 21
elro.sent_push("crawl hole") ; elro.sent_push("west")
info(30, 31, "west")
elro.hid_moved() ; elro.on_prompt() ; elro.hid_moved() ; elro.on_prompt()
eq(elro.current, 30, "the overtaken crawl does not move the player again")
eq(#elro.hidden, 0, "...and nothing is noted")
-- ...and one whose crawl comes last
elro.current = 20
elro.sent_push("west") ; elro.sent_push("crawl hole")
info(21, 20, "west")
elro.hid_moved() ; elro.on_prompt() ; elro.hid_moved() ; elro.on_prompt()
eq(elro.current, 31, "a crawl at the end of a burst is followed")

-- a speedwalk through it, and one that ends there
elro.current = 21 ; SENT = {}
elro.walk_steps({ "x", "west" }, { "31", "30" })
eq(table.concat(SENT, "|"), "crawl hole|west", "the walk sends the crawl")
elro.sent_push("crawl hole") ; elro.sent_push("west")
info(30, 31, "west")
eq(elro.walkQueue, nil, "the walk has arrived, the silent step counted")
elro.sentQ = {} ; elro.hidSent = {} ; elro.current = 21
elro.walk_steps({ "x" }, { "31" })
silent("crawl hole")
eq(elro.walkQueue, nil, "a walk that ends behind the hole arrives")

-- ways kept with one more step are replaced when walked again, and undo puts them back
fresh() ; elro.current = 21
elro.record_edge(21, 30, { "crawl hole", "west" }) ; elro.record_edge(21, 5, { "crawl hole", "jump" })
silent("crawl hole")
walk("west", 30, 31)
eq(elro.smap["21:31"], "crawl hole", "the short way is recorded")
eq(elro.smap["21:30"], nil, "...the one with a step more is gone")
eq(elro.has_special(21, 30), false, "...from Mudlet too")
eq(elro.smap["21:5"], "crawl hole;;jump", "...another way through the hole stays")
elro.rec_undo()
eq(elro.smap["21:31"], nil, "undo takes the short way back")
eq(elro.smap["21:30"], "crawl hole;;west", "...and puts the long one back")
eq(elro.has_special(21, 30), true, "...in Mudlet too")

-- the room behind the hole is not on the map: noted as before, and not drawn
fresh() ; elro.current = 21
silent("crawl hole")
info(30, 77, "west")
eq(elro.hidden[1] and elro.hidden[1].to, 30, "an unknown room between: the way to the first known one")
eq(roomExists(77), false, "...and the unknown one is not put on the map")

-- blocked before, together with the step after it
fresh() ; elro.current = 21 ; elro.hid_block(21, { "crawl hole", "west" })
silent("crawl hole") ; walk("west", 30, 31)
eq(#elro.hidden, 0, "a way blocked with one more step stays blocked")
elro.hidBlock = {}

-- maprecordmove through a silent exit records where it leads
fresh() ; elro.current = 21
elro.rec_start("crawl hole") ; silent("crawl hole") ; walk("west", 30, 31)
eq(elro.smap["21:31"], "crawl hole", "maprecordmove records the room behind the hole")
eq(elro.smap["21:30"], nil, "...not the one after it")

print(string.format("test_route: %d check(s), %d failure(s)", checks, fails))
os.exit(fails == 0 and 0 or 1)
