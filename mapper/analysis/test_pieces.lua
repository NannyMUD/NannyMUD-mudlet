-- split_pieces: an area whose rooms are not joined gets a canvas per piece, and rooms keep
-- their own area name.
-- Run: luajit analysis/test_pieces.lua      (from the client dir)
dofile("analysis/engine_load.lua")

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-66s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function canvas(id) return elro.areaName(getRoomArea(id)) end

elro.areamin_loaded = true
elro.hints_loaded = true ; elro.hintArea, elro.hintIgnore = {}, {}
elro.auto_on = function() return false end       -- test_automerge.lua has those

-- rooms: { id, area, name }, edges: { a, b, dir }
local function build(rooms, edges, smap)
  reset_map()
  elro.cs_reset()
  elro.smap = smap or {} ; elro.smap_index_dirty()
  elro.merge, elro.mergeAt, elro.dirty = {}, {}, {}
  local world = addAreaName("world")
  for _, r in ipairs(rooms) do
    addRoom(r[1]) ; setRoomArea(r[1], world) ; setRoomUserData(r[1], "sarea", r[2])
    setRoomName(r[1], r[3] or ("room " .. r[1]))
  end
  for _, e in ipairs(edges) do setExit(e[1], e[2], e[3]) ; setExit(e[2], e[1], elro.reverse[e[3]]) end
  elro.cs_reset()
  elro.recompute_areas()
end
local function join(a, b, d)
  setExit(a, b, d) ; setExit(b, a, elro.reverse[d]) ; elro.cs_reset() ; elro.recompute_areas()
end

-- world: 1 2 3 joined, 10 11 a ravine on its own, 20 a ship
local ROOMS = { { 1, "world" }, { 2, "world" }, { 3, "world" },
                { 10, "world", "a deep ravine" }, { 11, "world", "a ledge" }, { 20, "world", "a ship" } }
local EDGES = { { 1, 2, "east" }, { 2, 3, "east" }, { 10, 11, "east" } }

build(ROOMS, EDGES)
eq(canvas(1), "world", "the largest piece keeps the area's name")
eq(canvas(10), "world: a deep ravine", "another piece is named by its lowest room")
eq(canvas(11), canvas(10), "...and holds all of its rooms")
eq(canvas(20), "world: a ship", "a room nothing leads to or from is a piece too")
eq(getRoomUserData(10, "sarea"), "world", "a split room keeps its own area name")
eq(elro.real_area(10), "world", "...which real_area reads")

elro.dirty = {}
elro.recompute_areas()
eq(next(elro.dirty), nil, "a second pass moves nothing")

print("growing and joining")
addRoom(5) ; setRoomArea(5, getRoomArea(10)) ; setRoomUserData(5, "sarea", "world") ; setRoomName(5, "a cave")
join(5, 10, "north")
eq(canvas(5), "world: a deep ravine", "growing by a lower room does not rename the piece")
join(3, 10, "south")
eq(canvas(10), "world", "a way to the main piece puts it back")
eq(getAreaTable()["world: a deep ravine"], nil, "...and its canvas is gone")

build(ROOMS, EDGES, { ["3:20"] = "enter ship" })
eq(canvas(20), "world", "a recorded named way joins pieces")

print("two pieces of the same room name")
build({ { 1, "world" }, { 2, "world" }, { 8, "world", "a tent" }, { 9, "world", "a tent" } }, { { 1, 2, "east" } })
eq(canvas(8), "world: a tent", "the first has the plain name")
eq(canvas(9), "world: a tent 9", "the second adds its room number")

print("walking")
build(ROOMS, EDGES)
elro.onRoom(11, 10, "east", "a ledge", "world", "west", "outdoors")
eq(canvas(11), "world: a deep ravine", "re-entering a split room leaves it on its canvas")
elro.onRoom(12, 11, "east", "a brook", "world", "west", "outdoors")
eq(canvas(12), "world: a deep ravine", "a new room lands on the canvas it was walked to from")
eq(getRoomUserData(12, "via"), "world", "...and `via` is the area, not the canvas")

print("small pieces")
-- 90 is a dock of 'vik' out in the world, away from the rest of vik
build({ { 1, "world" }, { 2, "world" }, { 3, "world" }, { 80, "vik" }, { 81, "vik" }, { 82, "vik" }, { 90, "vik", "the docks" } },
      { { 1, 2, "east" }, { 2, 3, "east" }, { 80, 81, "east" }, { 81, 82, "east" }, { 3, 90, "east" } })
eq(canvas(90), "world", "a piece below area_min is drawn where its way leads")
eq(elro.real_area(90), "vik", "...and keeps its own name")
elro.onRoom(90, 3, "east", "the docks", "vik", "west,east", "outdoors")
eq(canvas(90), "world", "...and walking into it leaves it there")
elro.onRoom(91, 90, "east", "a boardwalk", "vik", "west", "outdoors")
eq(canvas(91), "world", "a room found next to it lands beside it")
elro.recompute_areas()
eq(canvas(90), "vik: the docks", "grown to area_min it gets a canvas of its own")
eq(canvas(91), "vik: the docks", "...with both rooms")
eq(getRoomUserData(90, "host"), "", "...and is no longer hosted")

print("merging")
local ISLE = { { 1, "world" }, { 2, "world" }, { 3, "world" }, { 30, "ann", "a beach" }, { 31, "ann" },
               { 40, "bob", "a hill" }, { 41, "bob" }, { 50, "cid", "a bay" }, { 51, "cid" } }
local IEDGES = { { 1, 2, "east" }, { 2, 3, "east" }, { 30, 31, "east" }, { 40, 41, "east" }, { 50, 51, "east" },
                 { 31, 40, "east" } }
build(ISLE, IEDGES)
elro.current = 30
elro.cmd_merge("bob") ; elro.cmd_merge("cid")
elro.recompute_areas()
eq(canvas(40), "ann", "a merged area is drawn on the host's canvas")
eq(canvas(50), "ann", "...also when nothing joins it there")
eq(elro.real_area(40), "bob", "...and keeps its own name")
elro.cmd_unmerge("cid") ; elro.recompute_areas()
eq(canvas(50), "cid", "unmerging gives it back its own")

build({ { 1, "world" }, { 2, "world" }, { 3, "world" }, { 10, "world", "an isle" }, { 40, "bob" }, { 41, "bob" },
        { 60, "cid" }, { 61, "cid" }, { 62, "cid" } },
      { { 1, 2, "east" }, { 2, 3, "east" }, { 40, 41, "east" }, { 60, 61, "east" }, { 61, 62, "east" } })
elro.current = 10
elro.cmd_merge("bob") ; elro.recompute_areas()
eq(elro.merge.bob, "world", "a merge on a split piece names the area")
eq(canvas(40), "world: an isle", "...and draws there, not on the main piece")
elro.steal_rooms("60")
elro.recompute_areas()
eq(getRoomUserData(60, "adopt"), "world", "a steal on a split piece names the area")
eq(canvas(60), "world: an isle", "...and draws there")
eq(canvas(61), "cid", "...the room it left behind stays")

print("islands")
-- world 1-6 with a pier at 6; ship 20; isle: ann 30-32, bob 40-41, world 45
local function isle(extra, smap)
  local rooms = { { 20, "world", "a ship" }, { 30, "ann" }, { 31, "ann" }, { 32, "ann" }, { 40, "bob" }, { 41, "bob" },
                  { 45, "world", "a cove" }, { 46, "world" } }
  for i = 1, 12 do rooms[#rooms + 1] = { i, "world" } end
  local edges = { { 30, 31, "east" }, { 31, 32, "east" }, { 32, 40, "east" }, { 40, 41, "east" }, { 41, 45, "east" }, { 45, 46, "east" } }
  for i = 1, 11 do edges[#edges + 1] = { i, i + 1, "east" } end
  for _, e in ipairs(extra or {}) do edges[#edges + 1] = e end
  build(rooms, edges, smap or { ["6:20"] = "enter ship", ["20:30"] = "out", ["30:20"] = "enter ship", ["20:6"] = "out" })
end
isle()
eq(canvas(30), "ann", "an island is drawn under the area with most rooms there")
eq(canvas(40), "ann", "...its other area with it")
eq(canvas(45), "ann", "...and its world rooms")
eq(canvas(1), "world", "the mainland is left alone")
eq(elro.real_area(45), "world", "an island room keeps its own area name")
elro.onRoom(40, 32, "east", "room 40", "bob", "west,east", "outdoors")
eq(canvas(40), "ann", "walking there leaves the room on the island")
elro.onRoom(42, 41, "north", "a new room", "bob", "south", "outdoors")
eq(canvas(42), "ann", "a new room of a joined area lands on the island")
elro.dirty = {} ; elro.recompute_areas() ; elro.dirty = {} ; elro.recompute_areas()
eq(next(elro.dirty), nil, "a second pass moves nothing")
elro.flush_dirty = function() elro.recompute_areas() return 0 end
elro.current = 40
elro.cmd_name("Isle of Bob")
local shown = function(id) return getAreaTableSwap()[getRoomArea(id)] end
eq(shown(40), "Isle of Bob", "mapname names the canvas")
eq(canvas(40), "ann", "...which the mapper still knows by its area")
eq(elro.area_label(40), "Isle of Bob", "...and labels take the name")
eq(elro.real_area(40), "bob", "...while the room keeps its area")
eq(elro.place_name(40), "Isle of Bob \194\183 bob", "...and the map's title shows both")
eq(elro.place_name(1), "world", "a map with no name of its own shows the room's area")
elro.dirty = {} ; elro.recompute_areas()
eq(next(elro.dirty), nil, "...and no room moves for it")
elro.onRoom(43, 42, "north", "another room", "bob", "south", "outdoors")
eq(shown(43), "Isle of Bob", "a room explored there lands on the named canvas")
eq(getRoomUserData(43, "via"), "ann", "...and stores the area, not the name")
eq(elro.find_area("isle of"), getRoomArea(40), "the name finds the canvas")
elro.cs_reset() ; elro.recompute_areas()
eq(shown(40), "Isle of Bob", "another area outgrowing the host does not lose the name")
elro.current = 1
elro.cmd_name("Home")
eq(shown(1), "world", "the world is not renamed")
elro.current = 40
elro.cmd_name("world")
eq(shown(40), "Isle of Bob", "a name in use is refused")
elro.areaId("Isle of Bob")
eq(shown(40), "ann", "an area of the game's by that name takes it")
elro.cmd_name("The Isle") ; elro.cmd_name("")
eq(shown(40), "ann", "mapname alone takes the name away")
elro.cmd_unmerge("bob")
eq(canvas(40), "bob", "mapunmerge takes an area out of its island")
eq(canvas(45), "ann", "...and leaves the rest")
elro.hintIgnore = {}
isle({ { 46, 12, "south" } })
eq(canvas(40), "bob", "a way by land and it is no island")
isle(nil, { ["6:30"] = "enter cave" })
eq(canvas(40), "bob", "...nor without a boat")
elro.ISLAND_MAX = 5
isle()
eq(canvas(40), "bob", "a larger island keeps a map per area")
elro.ISLAND_MAX = 250

print("the map's menus")
-- ann 30-32 - bob 40-42 - world 1-3
local function towns()
  build({ { 1, "world" }, { 2, "world" }, { 3, "world" }, { 30, "ann" }, { 31, "ann" }, { 32, "ann" },
          { 40, "bob" }, { 41, "bob" }, { 42, "bob" } },
        { { 1, 2, "east" }, { 2, 3, "east" }, { 3, 30, "east" }, { 30, 31, "east" }, { 31, 32, "east" },
          { 32, 40, "east" }, { 40, 41, "east" }, { 41, 42, "east" } })
  elro.hintIgnore = {}
end
towns()
elro.current = 1
eq(elro.can_merge(40, 32), "bob", "a label's area can be drawn on the map it is on")
eq(elro.can_merge(3, 30), nil, "...but not the world")
eq(elro.can_merge(30, 3), nil, "...nor anything on the world")
elro.merge_label(40, 32)
eq(canvas(40), "ann", "the label's menu merges into the map viewed, not the player's")
eq(elro.can_merge(40, 32), nil, "...and has nothing more to offer there")
elro.unmerge_room(31)
eq(canvas(40), "ann", "a room of the map's own area undoes nothing")
elro.unmerge_room(41)
eq(canvas(40), "bob", "a room of the merged area gives that area its map back")
eq(canvas(30), "ann", "...and leaves the other")
eq(elro.merge.bob, nil, "...with the merge gone")
elro.merge_label(40, 32)
eq(canvas(40), "ann", "it can be merged again")
towns()
elro.hintArea = { bob = "ann" } ; elro.recompute_areas()
eq(canvas(40), "ann", "a hinted area")
elro.merge.bob = "ann"
elro.unmerge_room(40)
eq(canvas(40), "bob", "...comes out in one go, the player's own merge on top or not")
elro.hintArea, elro.hintIgnore = {}, {}
isle()
elro.unmerge_room(40)
eq(canvas(40), "bob", "an area comes out of its island")
elro.hintIgnore = {}
isle()
elro.unmerge_room(45)
eq(canvas(45), "ann", "a world room on an island stays")

print("a merge and the merged area's other pieces")
-- bob 40-42 joins ann; bob 50-51 sits out in the world, apart from the rest of bob
build({ { 1, "world" }, { 2, "world" }, { 30, "ann" }, { 31, "ann" }, { 40, "bob" }, { 41, "bob" }, { 42, "bob" },
        { 50, "bob", "a shop" }, { 51, "bob" } },
      { { 1, 2, "east" }, { 2, 30, "east" }, { 30, 31, "east" }, { 31, 40, "east" }, { 40, 41, "east" },
        { 41, 42, "east" }, { 1, 50, "north" }, { 50, 51, "north" } })
elro.hintIgnore = {}
elro.current = 31
elro.HUBS.ann = true
eq(elro.can_merge(40, 31), nil, "nothing is offered onto a hub's map")
elro.HUBS.ann = nil
elro.merge_label(40, 31)
eq(canvas(40), "ann", "the merged area's biggest piece is drawn on the host's map")
eq(canvas(50), "bob", "a piece of it nothing joins to the host keeps the area's own map")
eq(canvas(51), canvas(50), "...whole")
eq(elro.can_merge(50, 31), nil, "...and its door offers no merge that would do nothing")
join(31, 50, "south")
eq(canvas(50), "ann", "a way to the host's map brings it over")
-- bob's big piece 40-43 hangs off the world; a small piece 45-46 is reached from ann by a door
build({ { 1, "world" }, { 2, "world" }, { 30, "ann" }, { 31, "ann" }, { 40, "bob" }, { 41, "bob" }, { 42, "bob" },
        { 43, "bob" }, { 45, "bob", "a tower" }, { 46, "bob" } },
      { { 1, 2, "east" }, { 2, 30, "east" }, { 30, 31, "east" }, { 1, 40, "north" }, { 40, 41, "north" },
        { 41, 42, "north" }, { 42, 43, "north" }, { 45, 46, "east" } })
setExit(31, 45, "north") ; elro.cs_reset() ; elro.recompute_areas()
elro.hintIgnore = {}
eq(canvas(45), "bob: a tower", "a small piece of an area has a map of its own")
eq(elro.can_merge(45, 31), "bob", "...and its door offers to draw it on the map the door is on")
elro.merge_label(45, 31)
eq(canvas(45), "ann", "the merge brings the piece the door leads into")
eq(canvas(46), "ann", "...whole")
eq(canvas(40), "bob", "...and leaves the area's other piece on its own map")

print("finding")
build(ROOMS, EDGES)
eq(elro.find_area("wor"), getAreaTable()["world"], "part of a name finds the area, not 'several match'")
eq(elro.find_area("ravine"), getAreaTable()["world: a deep ravine"], "a piece is found by its room")

print("walking to a merged area")
build({ { 1, "world" }, { 2, "world" }, { 30, "ann" }, { 31, "ann" }, { 40, "bob" }, { 41, "bob" }, { 90, "bob", "an attic" } },
      { { 1, 2, "east" }, { 2, 30, "east" }, { 30, 31, "east" }, { 31, 40, "east" }, { 40, 41, "east" } })
elro.merge_label(40, 31)
eq(canvas(40), "ann", "bob is drawn on ann's map")
local walked, said
local keepPath, keepWalk, keepEcho = getPath, elro.walk_steps, cecho
elro.walk_steps = function(_, path) walked = tonumber(path[#path]) end
cecho = function(s) said = s end
-- the rooms are one row, 90 apart from it
getPath = function(a, b)
  local at = { [1] = 1, [2] = 2, [30] = 3, [31] = 4, [40] = 5, [41] = 6 }
  if not at[a] or not at[b] then return false end
  speedWalkDir, speedWalkPath = {}, {}
  for i = 1, math.abs(at[a] - at[b]) do speedWalkPath[i] = b end
  return true
end
local function go(from, name) walked, said = nil, nil elro.current = from elro.goto_area(name) return walked end
eq(go(1, "bob"), 40, "a merged area is found by its own name")
eq(go(1, "BOB"), 40, "...in any case")
eq(go(41, "bob"), nil, "...and standing in it, nothing walks")
eq(said and said:find("already in 'bob'", 1, true) ~= nil, true, "...and it says so")
eq(go(41, "ann"), 31, "from the merged area, the map's own area is a walk away")
eq(go(1, "ann"), 30, "...and from elsewhere its own rooms are the target")
eq(go(1, "nowhere"), nil, "an unknown name walks nowhere")

-- bob is merged whole: walking into it leaves no empty map called "bob" behind
build({ { 1, "world" }, { 2, "world" }, { 30, "ann" }, { 31, "ann" }, { 40, "bob" }, { 41, "bob" } },
      { { 1, 2, "east" }, { 2, 30, "east" }, { 30, 31, "east" }, { 31, 40, "east" }, { 40, 41, "east" } })
elro.merge_label(40, 31)
eq(getAreaTable()["bob"], nil, "merged whole: no map of its own")
elro.onRoom(40, 31, "east", "room 40", "bob", "west,east", "outdoors")
eq(canvas(40), "ann", "walking in: still drawn on ann's map")
eq(getAreaTable()["bob"], nil, "...and no empty one is made")
addAreaName("bob") ; elro.cs_reset()
eq(go(1, "bob"), 40, "an empty one from before does not hide the rooms")
getPath, elro.walk_steps, cecho = keepPath, keepWalk, keepEcho

print(string.format("test_pieces: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
