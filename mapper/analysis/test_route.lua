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

print(string.format("test_route: %d check(s), %d failure(s)", checks, fails))
os.exit(fails == 0 and 0 or 1)
