-- Areas that lead to each other drawn on one canvas by themselves (automerge.lua).
-- Run: luajit analysis/test_automerge.lua      (from the client dir)
dofile("analysis/engine_load.lua")

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-66s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local auto_on = elro.auto_on
local MAPUD, said = {}, ""
_G.setMapUserData = function(k, v) MAPUD[k] = v end
_G.getMapUserData = function(k) return MAPUD[k] or "" end
cecho = function(s) said = said .. s end
elro.flush_dirty = function() elro.recompute_areas() return 0 end
elro.flush = elro.flush_dirty

local function canvas(id) return elro.areaName(getRoomArea(id)) end
local function forget()
  elro.merge, elro.mergeAt, elro.canvasName = nil, nil, nil
  elro.autoHost, elro.autoLive, elro.autoChoice = nil, nil, nil
  elro.hints_loaded = nil
end

local nextId, first, last
local function area(name, n)
  local world = getAreaTable()["world"] or addAreaName("world")
  first[name] = first[name] or nextId
  for i = 1, n do
    addRoom(nextId) ; setRoomArea(nextId, world) ; setRoomUserData(nextId, "sarea", name)
    setRoomName(nextId, name .. " " .. i)
    if last[name] then setExit(last[name], nextId, "east") ; setExit(nextId, last[name], "west") end
    last[name] = nextId ; nextId = nextId + 1
  end
end
-- a way from the last room of a to the first of b
local function way(a, b) setExit(last[a], first[b], "north") ; setExit(first[b], last[a], "south") end
local function redo() elro.cs_reset() ; elro.recompute_areas() end
local function start(max)
  reset_map() ; elro.cs_reset() ; MAPUD = {} ; forget()
  elro.smap = {} ; elro.smap_index_dirty() ; elro.dirty = {}
  elro.areamin_loaded, elro.area_min, elro.autoMergeMax = true, 1, max
  nextId, first, last = 1, {}, {}
end
local function on(name) return canvas(first[name]) end

print("loose slices of a hub")
-- world - morg - cave - rand - tunnel - earl - world, where cave and tunnel are world too
local function chain(morg, cave)
  start(20)
  area("world", 9) ; area("morg", morg or 6) ; area("cave", cave or 3) ; area("rand", 8) ; area("tunnel", 2) ; area("earl", 4)
  for _, a in ipairs({ "cave", "tunnel" }) do
    for id = first[a], last[a] do setRoomUserData(id, "sarea", "world") end
  end
  way("world", "morg") ; way("morg", "cave") ; way("cave", "rand") ; way("rand", "tunnel") ; way("tunnel", "earl") ; way("earl", "world")
  redo()
end
chain()
eq(on("cave"), "morg", "a slice is drawn with the neighbour that makes the smaller map")
eq(canvas(last.cave), "morg", "...whole")
eq(elro.real_area(first.cave), "world", "...and keeps its own area name")
eq(on("tunnel"), "earl", "the next slice goes to its own smaller neighbour")
eq(on("rand"), "rand", "a slice does not join its neighbours to each other")
eq(on("world"), "world", "the hub's main map takes no part")
elro.dirty = {} ; redo()
eq(next(elro.dirty), nil, "a second pass moves nothing")
elro.onRoom(first.cave, last.morg, "north", "cave 1", "world", "south,east", "outdoors")
eq(on("cave"), "morg", "walking into it leaves it there")
elro.onRoom(900, last.cave, "south", "a nook", "world", "north", "outdoors")
eq(canvas(900), "morg", "a room found next to it lands beside it")
chain()
area("morg", 4) ; redo()
eq(on("morg") == on("cave") and on("cave"), "morg", "it stays when another neighbour's map becomes the smaller")
elro.cmd_automerge("off")
eq(on("cave"), "world: cave 1", "off, it has a map of its own")
elro.cmd_automerge("on")
eq(on("cave") ~= "world: cave 1", true, "...and on again it has not")
chain(2, 9)
eq(on("cave"), "world: cave 1", "a slice larger than its neighbours keeps its own map")
chain(12, 9)
eq(on("cave"), "world: cave 1", "...and so does one that would pass the limit")
chain()
setExit(last.cave, -1, "north") ; setExit(first.cave, -1, "south") ; redo()
eq(on("cave"), "world: cave 1", "ways in one direction only do not count")
chain()
elro.current = first.morg
said = "" ; elro.unmerge_room(first.cave)
eq(said:find("'world'", 1, true) ~= nil and on("cave"), "morg", "there is no area to take out of the map, and it says so")

print("the rule")
start(20)
area("world", 5) ; area("wood", 3) ; area("keep", 8) ; area("mine", 6) ; area("far", 4) ; area("near", 4)
way("wood", "keep") ; way("keep", "mine") ; way("far", "world") ; way("world", "near")
redo()
eq(on("wood"), "keep", "a small area is drawn with the one it leads to")
eq(on("mine"), "keep", "...and so is the next, while there is room")
eq(on("keep"), "keep", "the largest keeps its map")
eq(on("world"), "world", "a hub joins nothing")
eq(on("near") ~= on("far"), true, "a way over a hub does not join")
eq(getRoomUserData(first.wood, "sarea"), "wood", "a room keeps its own area name")
elro.dirty = {}
elro.recompute_areas()
eq(next(elro.dirty), nil, "a second pass moves nothing")
elro.onRoom(first.wood, 0, "none", "wood 1", "wood", "east", "outdoors")
eq(on("wood"), "keep", "walking in does not move a room")

print("the limit, smallest first")
start(10)
area("a1", 6) ; area("b1", 5) ; area("c1", 3)
way("a1", "b1") ; way("b1", "c1")
redo()
eq(on("c1"), "b1", "the pair that makes the smallest map joins")
eq(on("a1"), "a1", "what would pass the limit stays out")

print("staying put")
area("c1", 3)
redo()
eq(on("c1"), "b1", "a map a little over the limit stays")
forget() ; redo()
eq(on("c1"), "b1", "...also after the map is loaded again")
area("c1", 6)
redo()
eq(on("c1"), "c1", "one far over it is divided")

print("ways in one direction")
start(20)
area("a1", 6) ; area("b1", 5)
setExit(last.a1, first.b1, "north")
redo()
eq(on("b1"), "b1", "a way in one direction does not join")
elro.smap[last.b1 .. ":" .. first.a1] = "climb wall" ; elro.smap_index_dirty()
redo()
eq(on("b1"), "a1", "with a recorded way back it does")
elro.smap = {} ; elro.smap_index_dirty()
redo()
eq(on("b1"), "b1", "...until the way back is gone")

print("own merges")
start(10)
area("a1", 8) ; area("b1", 7) ; area("c1", 2)
way("a1", "b1") ; way("b1", "c1")
elro.load_merge() ; elro.merge = { b1 = "a1" } ; elro.save_merge()
redo()
eq(on("b1"), "a1", "a merge of the player's stays above the limit")
eq(on("c1"), "c1", "...and nothing more joins it")
elro.cmd_unmerge("b1")
eq(on("b1"), "b1", "undone, it has its own map")
eq(on("c1"), "c1", "...which nothing joins")
elro.cmd_hints("on b1")
eq(on("c1"), "b1", "maphints on lets it join again")

print("mapunmerge all")
start(20)
area("a1", 6) ; area("b1", 5) ; area("c1", 3) ; area("d1", 4)
way("a1", "b1")
elro.load_merge() ; elro.merge = { b1 = "c1", d1 = "a1" } ; elro.save_merge()
redo()
eq(on("b1"), on("c1"), "merged by hand though no way joins them")
said = ""
elro.cmd_unmerge("all")
eq(next(elro.merge), nil, "no merge of the player's is left")
eq(on("b1"), "a1", "the areas then join by the rule")
eq(on("d1"), "d1", "...and only where a way joins them")
eq(said:find("b1 -> c1", 1, true) ~= nil, true, "what was undone is listed")

print("taking one out")
elro.cmd_unmerge("b1")
eq(on("b1"), "b1", "mapunmerge takes a joined area out")
redo()
eq(on("b1"), "b1", "...for good")

print("a map the player named, and switching off")
start(20)
area("a1", 6) ; area("b1", 2) ; way("a1", "b1")
elro.canvasName = { b1 = "home" } ; elro.kv_save("elro.canvasName", elro.canvasName)
redo()
eq(elro.auto_hosts().a1, "b1", "the named one keeps its map")
elro.cmd_automerge("off")
eq(on("a1") ~= on("b1"), true, "off, each has its own")
forget() ; redo()
eq(on("a1") ~= on("b1"), true, "...kept in the map")
elro.cmd_automerge("on")
eq(on("a1"), on("b1"), "and on again")

print("walking into a part that no way joins")
for _, how in ipairs({ "by itself", "by hand" }) do
  start(30)
  area("world", 6) ; area("a1", 8) ; area("b1", 5)
  way("a1", "b1")
  -- two more rooms of b1, reached from the world alone
  local far = nextId ; last.b1 = nil ; area("b1", 2)
  setExit(last.world, far, "south") ; setExit(far, last.world, "north")
  if how == "by hand" then elro.auto_on = function() return false end ; elro.load_merge() ; elro.merge = { b1 = "a1" } ; elro.save_merge() end
  redo()
  eq(on("b1"), "a1", how .. ": the joined part is on the host's map")
  local own = getRoomArea(far)
  eq(own ~= getRoomArea(first.b1) and own ~= getRoomArea(1), true, how .. ": the other part has its own")
  elro.current = last.world
  elro.onRoom(far, last.world, "south", "b1 far", "b1", "north,east", "")
  eq(getRoomArea(far), own, how .. ": ...which walking in keeps")
  elro.onRoom(far + 1, far, "east", "b1 far 2", "b1", "west,east", "")
  eq(getRoomArea(far + 1), own, how .. ": ...and the next step")
  elro.onRoom(far + 2, far + 1, "east", "b1 far 3", "b1", "west", "")
  eq(getRoomArea(far + 2), own, how .. ": ...and a room found there")
  redo()
  eq(getRoomArea(far + 2), own, how .. ": a relayout agrees")
  elro.auto_on = auto_on
end

print(string.format("%d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
