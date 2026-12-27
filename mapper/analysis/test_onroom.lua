-- onRoom: does a newly seen room get FULLY registered?
-- Written for the elro.cell_index collision (two modules, eqw's won), which threw inside
-- onRoom's new-room branch; Mudlet abandons a trigger on error, so the room got no
-- coordinates, no exits and no dirty bookkeeping.
-- ⚠ The parent is placed AWAY FROM THE ORIGIN: at (0,0) a broken and a correct child both
-- read as (0,0)+delta and the test proves nothing.
-- Run: luajit analysis/test_onroom.lua      (from the client dir)
dofile("analysis/engine_load.lua")

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-54s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local realcecho = cecho
cecho = function() end
elro.flush_dirty = function() end
elro.flush = function() end
elro.bg_busy = function() return false end
elro.stubMode = "edges"      -- an unexplored way is then an exit to look for

-- ---- the two cell helpers core owns, called directly ----------------------
-- If another module redefines elro.cell_index these die rather than mislead.
reset_map()
local aid = addAreaName("cells")
addRoom(7) ; setRoomArea(7, aid) ; setRoomCoordinates(7, 3, 4, 0)
elro.cs_reset()
eq(elro.cell_at(aid, 3, 4), 7, "cell_at finds the room at its cell")
eq(elro.cell_at(aid, 9, 9), nil, "cell_at is nil on an empty cell")
elro.cell_put(aid, 9, 9, 7)
eq(elro.cell_at(aid, 9, 9), 7, "cell_put then cell_at round-trips")
elro.cell_drop(aid)
eq(elro.cell_at(aid, 3, 4), 7, "cell_drop rebuilds from the map, not from nothing")
elro.cell_drop()
eq(type(elro._cellIx), "table", "cell_drop() leaves a table, never nil")

-- ---- a new room arriving next to a parent that is NOT at the origin -------
reset_map()
local a2 = addAreaName("gurk")
addRoom(1) ; setRoomArea(1, a2)
setRoomUserData(1, "sarea", "gurk")
setRoomCoordinates(1, 10, 10, 0)
elro.cs_reset()
elro.dirty = {}

elro.onRoom(2, 1, "east", "the gate", "gurk", "east,west", "")

eq(roomExists(2), true, "the new room was created")
local x, y = getRoomCoordinates(2)
eq(x .. "," .. y, "11,10", "...placed one step EAST of its parent, not dumped at 0,0")
eq(getRoomExits(1)["east"], 2, "...the forward exit was written")
eq(getRoomExits(2)["west"], 1, "...and the advertised reverse exit too")
eq(getRoomUserData(2, "sarea"), "gurk", "...the server area was recorded")
eq(next(elro.dirty) ~= nil, true, "...and the area was marked dirty")

-- a second step keeps walking outward rather than collapsing to the origin
elro.onRoom(3, 2, "east", "the road", "gurk", "east,west", "")
local x3, y3 = getRoomCoordinates(3)
eq(x3 .. "," .. y3, "12,10", "a second new room steps on from the first")

-- ---- the anchor is a room we had to RESURRECT --------------------------------
-- After a scoped mapwipe the server still reports `from=<a room we deleted>`. onRoom
-- recreates it, and addRoom leaves it at Mudlet's default (0,0). Stepping off that would
-- put the new room at (1,0) -- a real-looking coordinate derived from a meaningless one,
-- which then anchors the NEXT room, walking the whole re-exploration back to the origin.
reset_map()
local a3 = addAreaName("gurk")
addRoom(50) ; setRoomArea(50, a3) ; setRoomCoordinates(50, 40, 40, 0)  -- an unrelated room
elro.cs_reset() ; elro.dirty = {}
elro.onRoom(61, 60, "east", "the gate", "gurk", "east,west", "")   -- 60 does not exist
eq(roomExists(60), true, "a missing fromId is still recreated (the edge is real)")
local rx, ry = getRoomCoordinates(61)
eq(rx .. "," .. ry ~= "1,0", true, "the new room is NOT stepped off the (0,0) phantom")
eq(getRoomExits(60)["east"], 61, "...the edge is still recorded")
eq(next(elro.dirty) ~= nil, true, "...and a relayout is queued to place them properly")

-- ---- the anchor has no coordinates at all ------------------------------------
-- getRoomCoordinates returning nil used to reach `fx + del[1]`, and an error inside onRoom
-- makes Mudlet abandon the trigger -- the half-registered room the cell_index collision
-- produced. It must fall through, not throw.
reset_map()
local a4 = addAreaName("gurk")
addRoom(70) ; setRoomArea(70, a4) ; setRoomCoordinates(70, 5, 5, 0)
elro.cs_reset() ; elro.dirty = {}
local realGRC = getRoomCoordinates
getRoomCoordinates = function(id) if id == 70 then return nil end return realGRC(id) end
local ok = pcall(elro.onRoom, 71, 70, "east", "the gate", "gurk", "east,west", "")
getRoomCoordinates = realGRC
eq(ok, true, "a coordinate-less anchor does not throw out of onRoom")
eq(roomExists(71), true, "...the room is still created")
eq(getRoomExits(70)["east"], 71, "...and its exit still written -- not half registered")

-- ---- colour in the room name ---------------------------------------------
-- NannyMUD shorts carry ANSI. Only the ESC is a control character, so a filter that
-- drops it alone leaves "a lounge <ESC>[38;40;0m" as the visible name "a lounge [...]".
local E = string.char(27)
eq(elro.strip_ansi("a lounge" .. E .. "[38;40;0m"), "a lounge", "a colour tail is stripped")
eq(elro.strip_ansi(E .. "[1;32mgreen" .. E .. "[0m"), "green", "colour at both ends")
eq(elro.strip_ansi("bracket [north] kept"), "bracket [north] kept",
   "a real bracket is NOT stripped")
reset_map()
local a5 = addAreaName("gurk")
addRoom(80) ; setRoomArea(80, a5) ; setRoomCoordinates(80, 1, 1, 0)
elro.cs_reset() ; elro.dirty = {}
elro.onRoom(81, 80, "east", "a lounge" .. E .. "[38;40;0m", "gurk", "east,west", "")
eq(getRoomName(81), "a lounge", "onRoom stores the name without the escape")

-- ---- a room DELETED IN THE GUI, then walked into again -----------------------
-- The symptom is ONE-WAY EDGES: nothing hooks a GUI deletion, so the neighbour's
-- c-space record still names the deleted id and the "already have this edge"
-- test skips the write.
reset_map()
local a6 = addAreaName("gurk")
addRoom(90) ; setRoomArea(90, a6) ; setRoomCoordinates(90, 5, 5, 0)
elro.cs_reset() ; elro.dirty = {}
elro.onRoom(91, 90, "east", "the gate", "gurk", "east,west", "")
eq(getRoomExits(90)["east"], 91, "the edge is there to begin with")
elro.cs_room(90)                          -- materialize the NEIGHBOUR, as walking does
-- TWO CALLS: the stub's deleteRoom is a bare table removal, while Mudlet also
-- drops every exit INTO the room. Without the second the test is vacuous.
deleteRoom(91) ; setExit(90, -1, "east")
eq(getRoomExits(90)["east"], nil, "Mudlet took the neighbour's exit with it")
eq(elro.cs[90] ~= nil, true, "...but the neighbour's stale record survives")
elro.onRoom(91, 90, "east", "the gate", "gurk", "east,west", "")
eq(roomExists(91), true, "walking in again recreates the room")
eq(getRoomExits(90)["east"], 91, "...and the edge INTO it is written, not skipped")
eq(getRoomExits(91)["west"], 90, "...with the advertised reverse edge as well")

-- ---- a loop closed by WALKING between two placed rooms -----------------------
-- The closing edge is the one walked, so it is the edge the urgency check must judge; as
-- `skip` it used to be the one edge never looked at. Asserted through markDirty's argument.
local function closure(x4, y4)
  reset_map()
  local a = addAreaName("gurk")
  for id, c in pairs({ [1] = { 10, 10 }, [2] = { 11, 10 }, [3] = { 11, 11 }, [4] = { x4, y4 } }) do
    addRoom(id) ; setRoomArea(id, a) ; setRoomCoordinates(id, c[1], c[2], 0)
    setRoomUserData(id, "sarea", "gurk")
  end
  setExit(1, 2, "east") ; setExit(2, 1, "west") ; setExit(2, 3, "north") ; setExit(3, 2, "south")
  setExit(3, 4, "west") ; setExit(4, 3, "east")
  elro.cs_reset() ; elro.dirty = {}
  local urgent
  local realMD, realAF = elro.markDirty, elro.autoflush
  elro.markDirty = function(_, u) urgent = u and true or false end
  elro.autoflush = true
  elro.onRoom(1, 4, "south", "the start", "gurk", "east,north", "")
  elro.markDirty, elro.autoflush = realMD, realAF
  return urgent
end
eq(closure(10, 11), false, "a walked closure that is truthful is NOT urgent")
eq(closure(12, 11), true, "a walked closure that lies makes the relayout urgent")

-- ---- a new room with NO edge (login, teleport) --------------------------------
-- It gets no guess and stays at addRoom's (0,0), where a laid-out area has a room.
reset_map()
local a7 = addAreaName("gurk")
addRoom(1) ; setRoomArea(1, a7) ; setRoomCoordinates(1, 0, 0, 0) ; setRoomUserData(1, "sarea", "gurk")
elro.cs_reset() ; elro.dirty = {}
do
  local urgent
  local realMD, realAF = elro.markDirty, elro.autoflush
  elro.markDirty = function(_, u) urgent = u and true or false end
  elro.autoflush = true
  elro.onRoom(2, 0, "none", "somewhere else", "gurk", "east", "")
  elro.markDirty, elro.autoflush = realMD, realAF
  eq(urgent, true, "a new room that arrived with no edge makes the relayout urgent")
end

-- ---- a walked closure that is truthful but longer than one cell -------------
eq(closure(10, 12), true, "a walked closure two cells long makes the relayout urgent (stretched)")

-- ---- walking INTO a room whose stub points back -------------------------------
-- B still has its north unexplored (an exit to the placeholder). Walking south from
-- A into B must give B the reverse edge and drop the stub, not keep it as an "exit".
reset_map()
local a8 = addAreaName("gurk")
for id, c in pairs({ [1] = { 10, 10 }, [2] = { 10, 9 } }) do
  addRoom(id) ; setRoomArea(id, a8) ; setRoomCoordinates(id, c[1], c[2], 0)
  setRoomUserData(id, "sarea", "gurk")
end
setExit(2, elro.frontier_room(), "north")
elro.cs_reset() ; elro.dirty = {}
elro.current = 1
elro.onRoom(2, 1, "south", "below", "gurk", "north", "")
eq(getRoomExits(1)["south"], 2, "the walked edge is written")
eq(getRoomExits(2)["north"], 1, "the far room's unexplored stub becomes the reverse edge")
eq(getRoomUserData(2, "assumed_north"), "1", "...marked assumed, as reverses are")

-- ---- two facing stubs, walked: an edge, drawn on the step ---------------------
reset_map()
local a11 = addAreaName("gurk")
for id, c in pairs({ [1] = { 10, 10 }, [2] = { 11, 10 } }) do
  addRoom(id) ; setRoomArea(id, a11) ; setRoomCoordinates(id, c[1], c[2], 0)
  setRoomUserData(id, "sarea", "gurk")
end
setExit(1, elro.frontier_room(), "east") ; setExit(2, elro.frontier_room(), "west")
elro.cs_reset() ; elro.dirty = {}
elro.current = 1
do
  local repaints = 0
  local realUM = updateMap
  updateMap = function() repaints = repaints + 1 end
  elro.onRoom(2, 1, "east", "next door", "gurk", "west", "")
  eq(getRoomExits(1)["east"], 2, "facing stubs walked: the forward edge")
  eq(getRoomExits(2)["west"], 1, "...and the reverse, replacing the far stub")
  eq(repaints > 0, true, "...repainted on the step, not at the next relayout")
  -- ...and also while a background relayout is running, which is most of the time
  -- while exploring
  local realBB = elro.bg_busy
  elro.bg_busy = function() return true end
  setExit(1, elro.frontier_room(), "north") ; setExit(2, elro.frontier_room(), "north")
  addRoom(3) ; setRoomArea(3, a11) ; setRoomCoordinates(3, 10, 11, 0) ; setRoomUserData(3, "sarea", "gurk")
  setExit(3, elro.frontier_room(), "south")
  elro.cs_reset()
  repaints = 0
  elro.current = 1
  elro.onRoom(3, 1, "north", "up the path", "gurk", "south", "")
  eq(getRoomExits(3)["south"], 1, "a background relayout running: the edge is still written")
  eq(repaints > 0, true, "...and still repainted on the step")
  elro.bg_busy = realBB
  -- walking back promotes the assumed reverse to observed: a change, so it may repaint
  elro.current = 2
  elro.onRoom(1, 2, "west", "back", "gurk", "east", "")
  repaints = 0
  elro.current = 1
  elro.onRoom(2, 1, "east", "next door", "gurk", "west", "")
  eq(repaints, 0, "walking an observed edge again changes nothing and does not repaint")
  updateMap = realUM
end
elro.current = nil

-- ---- a step across canvases draws the blue stubs at once ----------------------
-- area_min 1: a one-room area keeps its own canvas instead of folding into world
local realAM, realAML = elro.area_min, elro.areamin_loaded
elro.area_min, elro.areamin_loaded = 1, true
-- Both rooms already placed, each on its own canvas (5 pinned there, as mapsteal
-- does): a NEW room in a new area is absorbed by the canvas it was entered from.
reset_map()
local a9 = addAreaName("gurk")
local a10 = addAreaName("zork")
addRoom(1) ; setRoomArea(1, a9) ; setRoomCoordinates(1, 10, 10, 0) ; setRoomUserData(1, "sarea", "gurk")
addRoom(5) ; setRoomArea(5, a10) ; setRoomCoordinates(5, 0, 0, 0) ; setRoomUserData(5, "sarea", "zork")
setRoomUserData(5, "adopt", "zork")
elro.cs_reset() ; elro.dirty = {}
elro.current = 1
do
  local drawn = {}
  local realACL = addCustomLine
  addCustomLine = function(r, _, d) drawn[r .. ":" .. d] = true end
  elro.onRoom(5, 1, "east", "over the border", "zork", "west", "")
  addCustomLine = realACL
  eq(getRoomArea(5) ~= getRoomArea(1), true, "the new room is on another canvas")
  eq(drawn["1:east"], true, "the room left gets its blue stub on the step, not at a relayout")
  eq(drawn["5:west"], true, "...and so does the room entered")
end
elro.current = nil
elro.area_min, elro.areamin_loaded = realAM, realAML

-- ---- the terrain colour definitions are set on the first map line of a session ----
-- An older profile's map brings its own env colours when it loads, after startup set ours.
reset_map()
local a12 = addAreaName("gurk")
addRoom(1) ; setRoomArea(1, a12) ; setRoomCoordinates(1, 10, 10, 0) ; setRoomUserData(1, "sarea", "gurk")
elro.cs_reset() ; elro.dirty = {}
do
  local defs = 0
  local realSCE = setCustomEnvColor
  setCustomEnvColor = function() defs = defs + 1 end
  elro._envSession = nil
  elro.current = 1
  elro.onRoom(2, 1, "east", "the gate", "gurk", "west", "forest")
  eq(defs > 0, true, "the first map line of a session sets the terrain colours")
  defs = 0
  elro.current = 2
  elro.onRoom(3, 2, "east", "the road", "gurk", "west", "road")
  eq(defs, 0, "...and later lines do not set them again")
  setCustomEnvColor = realSCE
end
elro.current = nil

-- ---- declared exits (GMCP): linked once both rooms are on the map ----------------
reset_map()
local a13 = addAreaName("mistral")
addRoom(20) ; setRoomArea(20, a13) ; setRoomCoordinates(20, 5, 5, 0) ; setRoomUserData(20, "sarea", "mistral")
elro.cs_reset() ; elro.dirty = {} ; elro.declWait = {} ; elro.smap = {}
-- 21 declares north to 22, not seen yet, and east to 20, which is on the map
elro.onRoom(21, 0, "none", "a meadow", "mistral", "north,east,west", "", nil, nil,
            { north = 22, east = 20 })
eq(getRoomExits(21)["east"], 20, "a declared exit to a room on the map is linked at once")
eq(getRoomUserData(21, "assumed_east"), "", "...and counts as observed")
eq(getRoomExits(21)["north"], elro.FRONTIER_ROOM, "a declared exit to a room not seen yet stays a stub")
eq(elro.declWait[22] and elro.declWait[22]["21:north"], true, "...it waits for that room")
-- 22 arrives by teleport: the waiting declaration links it, though nobody walked it
elro.onRoom(22, 0, "none", "a hill", "mistral", "south", "", nil, nil, {})
eq(getRoomExits(21)["north"], 22, "the room it waited for arrives: the exit is linked")
eq(elro.declWait[22], nil, "...and no longer waits")
eq(elro.dirty[a13], true, "...and the area is marked for a relayout")
-- an observed edge to another room is not overwritten by a declaration
setExit(20, 21, "west")
elro.onRoom(20, 0, "none", "the meadows", "mistral", "west", "", nil, nil, { west = 22 })
eq(getRoomExits(20)["west"], 21, "an observed edge wins over a declaration")
-- a named exit becomes a special exit, recorded without a message
elro.onRoom(22, 0, "none", "a hill", "mistral", "south,church", "", nil, nil, { church = 20 })
eq(elro.smap["22:20"], "church", "a declared named exit is recorded as a special exit")

-- a room mapped without declarations (before GMCP) gets the reverse as an assumed edge
reset_map()
local a15 = addAreaName("mistral")
addRoom(30) ; setRoomArea(30, a15) ; setRoomCoordinates(30, 5, 5, 0) ; setRoomUserData(30, "sarea", "mistral")
setRoomUserData(30, "xcomp", "north,south")
addRoom(32) ; setRoomArea(32, a15) ; setRoomCoordinates(32, 9, 9, 0) ; setRoomUserData(32, "sarea", "mistral")
elro.cs_reset() ; elro.dirty = {} ; elro.declWait = {} ; elro.smap = {}
elro.onRoom(31, 0, "none", "a meadow", "mistral", "south,east", "", nil, nil,
            { south = 30, east = 32 })
eq(getRoomExits(30)["north"], 31, "the other room advertises the reverse: it is added")
eq(getRoomUserData(30, "assumed_north"), "1", "...as an assumed edge")
eq(getRoomExits(32)["west"], nil, "a room with no known exit list gets no reverse")
elro.onRoom(30, 0, "none", "a meadow", "mistral", "north,south", "", nil, nil, { north = 33 })
eq(getRoomExits(30)["north"], 31, "its own declaration to an unseen room keeps the edge until that room exists")
elro.onRoom(33, 0, "none", "a ridge", "mistral", "", "", nil, nil, {})
eq(getRoomExits(30)["north"], 33, "...then replaces the assumed reverse")
eq(getRoomUserData(30, "assumed_north"), "", "...as observed")

-- through the GMCP path: 0 and the room itself are not declarations
reset_map()
local a14 = addAreaName("mistral")
addRoom(20) ; setRoomArea(20, a14) ; setRoomCoordinates(20, 5, 5, 0) ; setRoomUserData(20, "sarea", "mistral")
elro.cs_reset() ; elro.dirty = {} ; elro.declWait = {} ; elro.smap = {}
elro.current = nil
gmcp = { Room = { Info = { num = 23, from = 0, cmd = "", name = "the meadows", area = "mistral",
  exits = { south = 0, west = 23, east = 20 }, terrain = { "grass" } } } }
elro.gmcp_room()
eq(getRoomExits(23)["east"], 20, "gmcp: a declared id on the map is linked")
eq(getRoomExits(23)["west"], elro.FRONTIER_ROOM, "gmcp: a room declaring itself is ignored, a stub")
eq(elro.declWait[0], nil, "gmcp: 0 is no destination, nothing waits for it")
gmcp = nil
elro.current = nil

-- ---- the backdrop follows new rooms, without waiting for a relayout ----------
reset_map()
local a15 = addAreaName("mistral")
addRoom(20) ; setRoomArea(20, a15) ; setRoomCoordinates(20, 5, 5, 0) ; setRoomUserData(20, "sarea", "mistral")
elro.cs_reset() ; elro.dirty = {} ; elro.smap = {}
local had = { T = elro.transitions, R = elro.regions, F = elro.floors, timer = tempTimer, here = elro.here }
local shown, waits, fire = 0, {}, nil
elro.transitions = { native = function() return true end, laid = {}, drop = function() end, layout = function() end }
elro.regions = { on = function() return true end, laid = {}, show = function() shown = shown + 1 end }
elro.floors = { on = function() return false end, laid = {}, show = function() end }
elro.markDirty = function() end
elro.here = function() return elro.current end
elro.drawCost, elro.drawnAt, elro.growTimer = {}, {}, nil
tempTimer = function(s, fn)
  if debug.getinfo(2, "f").func ~= elro.canvas_grew then return had.timer(s, fn) end
  waits[#waits + 1] = s ; fire = fn ; return #waits
end
elro.onRoom(21, 20, "east", "the meadows", "mistral", "east,west", "")
elro.onRoom(22, 21, "east", "the meadows", "mistral", "east,west", "")
eq(#waits, 1, "two quick steps share one redraw")
eq(waits[1] <= 0.1, true, "...which comes at once")
fire()
eq(shown, 1, "...and draws the backdrop")
elro.onRoom(21, 22, "west", "the meadows", "mistral", "east,west", "")
fire() ; waits = {}   -- walked back, the exit is confirmed: a change
elro.onRoom(22, 21, "east", "the meadows", "mistral", "east,west", "")
elro.onRoom(21, 22, "west", "the meadows", "mistral", "east,west", "")
eq(#waits, 0, "a walk over known rooms redraws nothing")
elro.drawCost[a15], elro.drawnAt[a15] = 0.1, os.clock()
elro.onRoom(23, 22, "east", "the meadows", "mistral", "east,west", "")
eq(waits[1] and waits[1] > 0.8, true, "a dearer map is redrawn less often")
fire()
elro.drawCost[a15] = 2
elro.onRoom(24, 23, "east", "the meadows", "mistral", "east,west", "")
eq(#waits, 1, "a map slow to draw waits for the relayout")
-- a map coming on screen: every layer in one round, and only if something is out of date
do
  local n = 0
  for _ in pairs(getAreaRooms(a15)) do n = n + 1 end
  local log = {}
  local function layer(name, fn)
    local L = { laid = {}, on = function() return true end, native = function() return true end }
    L[fn] = function(aid) L.laid[aid] = n ; log[#log + 1] = name end
    return L
  end
  local T, R, F = layer("boxes", "layout"), layer("borders", "show"), layer("patches", "show")
  T.drop, T.recheck = function() end, function() log[#log + 1] = "check" end
  elro.transitions, elro.regions, elro.floors = T, R, F
  elro.canvas_show(a15)
  eq(table.concat(log, " "), "borders patches boxes", "first shown: each layer once, the boxes last")
  log = {} ; elro.canvas_show(a15)
  eq(table.concat(log, " "), "check", "shown again: nothing drawn")
  log = {} ; F.laid[a15] = nil ; elro.canvas_show(a15)
  eq(table.concat(log, " "), "borders patches boxes", "one layer out of date: one round")
end
elro.transitions, elro.regions, elro.floors, tempTimer, elro.here = had.T, had.R, had.F, had.timer, had.here

cecho = realcecho
print(string.format("test_onroom: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
