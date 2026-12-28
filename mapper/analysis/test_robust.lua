-- What must hold when things overlap or fail: a map open at load, a map whose layout fails, a
-- command during a relayout, a walk asked for off the map or during another, another map loaded.
-- Run: luajit analysis/test_robust.lua      (from the client dir)
local handlers = {}
registerAnonymousEventHandler = function(ev, fn) handlers[ev] = fn ; return ev end
killAnonymousEventHandler = function() end
dofile("analysis/engine_load.lua")
elro.auto_on = function() return false end       -- three separate maps are wanted here

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-60s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local Q, nt = {}, 0
function tempTimer(s, f) nt = nt + 1 ; Q[#Q + 1] = { id = nt, s = s, f = f } return nt end
function killTimer(id) for i, t in ipairs(Q) do if t.id == id then table.remove(Q, i) return end end end
local function pump(secs)
  for _ = 1, 5000 do
    local at
    for i, t in ipairs(Q) do if t.s <= (secs or 1) then at = i break end end
    if not at then return end
    table.remove(Q, at).f()
  end
end
local said = {}
cecho = function(s) said[#said + 1] = s end
echo = cecho
local function heard(text) for _, s in ipairs(said) do if s:find(text, 1, true) then return true end end return false end
local ud = {}
getMapUserData = function(k) return ud[k] or "" end
setMapUserData = function(k, v) ud[k] = v return true end

-- three corridors of six rooms: alpha 1-6, beta 11-16, gamma 21-26, joined end to end
local function build()
  reset_map() ; elro.cs_reset() ; elro.dirty, elro._bg, Q, said, ud = {}, nil, {}, {}, {}
  elro.map_replaced()
  elro.area_min, elro.current, elro.offmap, elro.walkQueue = 1, 1, nil, nil
  elro.stubMode, elro.stubshow_loaded = "edges", true
  for n, a in ipairs({ "alpha", "beta", "gamma" }) do
    local aid = elro.areaId(a)
    for i = 1, 6 do
      local id = n * 10 - 10 + i
      addRoom(id) ; setRoomArea(id, aid) ; setRoomCoordinates(id, i, 0, 0)
      setRoomUserData(id, "sarea", a) ; setRoomUserData(id, "via", a) ; setRoomUserData(id, "xcomp", "east,west")
      if i > 1 then setExit(id - 1, id, "east") ; setExit(id, id - 1, "west") end
    end
  end
  setExit(6, 11, "north") ; setExit(11, 6, "south") ; setExit(16, 21, "north") ; setExit(21, 16, "south")
  elro.cs_reset()
end

-- 1. another command while a relayout runs is done after it
local real, laid, during = elro.layout_one, {}, nil
elro.layout_one = function(aid, o)
  laid[#laid + 1] = elro.areaName(aid)
  if during then during(aid) end
  return real(aid, o)
end
build() ; elro.bgLayout, elro.autoflush = true, true
elro.dirty[elro.areaId("alpha")] = true
during = function() during = nil ; elro.current = 11 ; elro.relayout_this() end
elro.flush_dirty() ; pump()
eq(table.concat(laid, " "), "alpha beta", "a relayout asked for during another runs after it")
eq(next(elro.dirty), nil, "...and nothing is left waiting")

-- 2. a map that fails keeps only itself from being drawn
build() ; laid = {} ; elro.current = nil
for _, a in ipairs({ "alpha", "beta", "gamma" }) do elro.dirty[elro.areaId(a)] = true end
during = function(aid) if elro.areaName(aid) == "beta" then error("boom") end end
elro.flush_dirty() ; pump()
eq(table.concat(laid, " "), "alpha beta gamma", "the maps after a failing one are laid out")
eq(heard("boom"), true, "...and the failure is said")
eq(next(elro.dirty), nil, "...and it does not come first in every later run")
during = nil ; elro.layout_one = real ; elro.bgLayout = false

-- 3. walks: not from the last mapped room while off the map, and after one still running
function getPath(a, b)
  local prev, q, h = { [a] = true }, { a }, 1
  while h <= #q do
    local u = q[h] ; h = h + 1
    for d, v in pairs(getRoomExits(u) or {}) do if not prev[v] then prev[v] = { u, d } ; q[#q + 1] = v end end
  end
  if not prev[b] or a == b then return false end
  speedWalkDir, speedWalkPath = {}, {}
  while b ~= a do
    table.insert(speedWalkDir, 1, prev[b][2]) ; table.insert(speedWalkPath, 1, tostring(b))
    b = prev[b][1]
  end
  return true
end
local sent = {}
send = function(c) sent[#sent + 1] = c end
build() ; setRoomUserData(13, "terr", "heal")
elro.current, elro.offmap = 6, 6
elro.goto_area("beta") ; elro.map_near("heal") ; elro.gotoRoom(11)
eq(#sent, 0, "off the map no walk is sent")
local function then_walk(f)
  elro.offmap, elro.current, elro.walkQueue, sent = nil, 1, nil, {}
  elro.gotoRoom(13)
  local n = #sent
  f()
  return table.concat(sent, ",", n + 1)
end
eq(then_walk(function() elro.goto_area("gamma") end), "east,east,east,north", "an area, from the end of the walk before")
eq(then_walk(function() getPath(1, 14) doSpeedWalk() end), "east", "a double-click, likewise")
setRoomUserData(15, "terr", "shop")
eq(then_walk(function() elro.map_near("shop") end), "east,east", "a terrain, likewise")

-- 4. the way to something deleted is unexplored again
build()
elro.delete_edge(1, 2)
eq(getRoomExits(1).east, elro.FRONTIER_ROOM, "a deleted exit shows as unexplored")
elro.delete_room(4)
eq(getRoomExits(3).east, elro.FRONTIER_ROOM, "...and so does the way to a deleted room")
elro.map_wipe("gamma confirm")
eq(getRoomExits(16).north, nil, "an exit the room does not advertise leaves nothing behind")

-- 5. 'mapterrain off' holds after a restart
build() ; setRoomUserData(1, "terr", "forest")
elro.cmd_terrain("off")
elro.terrainOn = true                     -- a new session's default
elro.terrain_boot()
eq(elro.terrainOn, false, "the setting is read before the rooms are painted")
eq(getRoomEnv(1) or 0, 0, "...so none is coloured")
elro.terrainOn = true

-- 6. an exit marked off the map, whose area opened and was entered another way
build() ; elro.autoflush = false
elro.off_record(6, "north")
eq(getRoomExits(6).north, 11, "a real edge wins over the mark")
elro.off_record(5, "north")
eq(getRoomExits(5).north, elro.OFF_ROOM, "the mark")
elro.onRoom(50, 0, "none", "x", "delta", "south")
elro.onRoom(5, 50, "south", "y", "alpha", "north,east,west")
eq(getRoomExits(5).north, 50, "walked out through it, the mark gives way")
eq(getRoomUserData(5, "xoff"), "", "...and is forgotten")

-- 7. another map in Mudlet: nothing of the old one is written into it
build() ; elro.load_smap() ; elro.smap["1:21"] = "enter gate" ; elro.save_smap()
elro.merge = { alpha = "beta" }
ud = {}                                   -- the other map's data
handlers.sysMapLoaded()
elro.record_edge(2, 22, { "climb" })
eq(ud["elro.smap"], "2:22\tclimb", "only what was recorded on this map is saved in it")
eq(elro.merge, nil, "the old map's merges are gone")
build() ; elro.merge = { alpha = "beta" }
elro.map_wipe("confirm")
eq(elro.merge, nil, "...and after a wipe")

-- 8. an area drawn on another's map is found by its own name
build()
for i = 11, 16 do setRoomArea(i, elro.areaId("alpha")) end
setRoomUserData(12, "note", "a lamp") ; setRoomUserData(2, "note", "a lamp")
elro.cs_reset() ; said = {} ; elro.search_rooms("beta")
eq(heard("6 room(s) matching 'beta'"), true, "mapsearch")
said = {} ; elro.cmd_notes("in beta lamp")
eq(heard("1 room(s) with notes or monsters seen in beta"), true, "mapnotes in")
local two = elro.areaId("two words")
addRoom(60) ; setRoomArea(60, two) ; setRoomUserData(60, "sarea", "two words") ; setRoomUserData(60, "note", "a lamp")
elro.cs_reset() ; said = {} ; elro.cmd_notes("in two words lamp")
eq(heard("1 room(s) with notes or monsters seen in two words"), true, "an area of two words")

-- 9. stealing rooms lays out the maps they move between, not all of them
build() ; elro.current = 1 ; laid = {}
elro.layout_one = function(aid) laid[#laid + 1] = elro.areaName(aid) end
elro.steal_rooms("11")
table.sort(laid) ; eq(table.concat(laid, " "), "alpha beta", "mapsteal")
laid = {} ; elro.unsteal_rooms("11")
table.sort(laid) ; eq(table.concat(laid, " "), "alpha beta", "mapunsteal")
elro.layout_one = real

-- 10. another map loaded: its drawings start afresh and its own settings count
build() ; ud = { ["elro.borders"] = "off", ["elro.landmarkWords"] = "off", ["elro.descs"] = "off" }
elro.map_replaced()
eq(elro.regions.on(), false, "borders as in the map") ; eq(elro.starter.words_on(), false, "landmark names too")
elro.transitions.laid[1], elro.regions.laid[1], elro.floors.laid[1] = 6, 6, 6
elro.mapdraw.items[1] = { t1 = true } ; elro.starter.labels = { { 1, 0, "Church" } }
ud = {} ; handlers.sysMapLoaded()
eq(elro.transitions.laid[1] or elro.regions.laid[1] or elro.floors.laid[1], nil, "no map counts as drawn")
eq(next(elro.mapdraw.items), nil, "...nor any drawing as there") ; eq(#elro.starter.labels, 0, "...nor any landmark name")
eq(elro.regions.on(), true, "borders as in the other map") ; eq(elro.descs.on(), true, "...and descriptions")

-- 11. a full wipe keeps the player's settings, not what belonged to the map
build() ; ud = { ["elro.borders"] = "on", ["elro.flags"] = "off", ["elro.terrainOn"] = "off", ["elro.smap"] = "1:2\tclimb" }
function deleteMap() reset_map() ud = {} end
elro.map_wipe("confirm")
eq(ud["elro.borders"], "on", "borders kept") ; eq(ud["elro.flags"], "off", "area boxes") ; eq(ud["elro.terrainOn"], "off", "terrain colours")
eq(ud["elro.smap"], nil, "typed exits gone") ; eq(ud["elro.stubMode"], "edges", "the stub mode written")

-- 12. a label with a number a landmark name or a flag had is the player's
local labels = { [0] = "my own", [1] = "Church", [2] = elro.flags.MARK .. "alpha", [3] = "mine too" }
getMapLabels = function() return labels end
deleteMapLabel = function(_, id) labels[id] = nil end
elro.starter.labels = { { 1, 0, "Church" }, { 1, 1, "Church" } } ; elro.starter.clear()
eq(labels[0], "my own", "the player's label stays") ; eq(labels[1], nil, "the landmark's goes")
elro.flags.at = { [5] = { north = { 1, 2 }, south = { 1, 3 } } } ; elro.flags.clear({ [5] = true })
eq(labels[2], nil, "a flag goes") ; eq(labels[3], "mine too", "...the player's label stays")

-- 13. mapmerge takes an area there is, in any case
build() ; elro.current = 11 ; said = {}
elro.cmd_merge("nosuch")
eq(next(elro.merge), nil, "nothing merged") ; eq(heard("no area named 'nosuch'"), true, "...and it says so")
elro.cmd_merge("Alpha") ; eq(elro.merge.alpha, "beta", "Alpha is alpha")
elro.merge, elro.canvasName = {}, { alpha = "Home" }
elro.cmd_merge("Home") ; eq(elro.merge.alpha, "beta", "the player's own name for it")

-- 14. the engine loads into a fresh state with a map already open
build() ; setRoomUserData(1, "terr", "forest") ; setRoomUserData(1, "xspec", "enter") ; setRoomChar(1, "E")
elro = nil
local ok, err = pcall(function() for _, m in ipairs(dofile("lua/modules.lua")) do dofile("lua/" .. m) end end)
eq(ok, true, "loads: " .. tostring(err))
pump(0)
eq(getRoomEnv(1), elro.terrain.forest.env, "...and the rooms are painted once it has")
-- a round of drawing in slices: one asked for meanwhile follows it, moved rooms start it over, and one
-- given up leaves its map out of date
do
  local had = { elro.transitions, elro.regions, elro.floors, elro.draw_tick, elro.here, elro.DRAW_SLICE, elro.mapdraw.native }
  build()
  local log, laid = {}, {}
  local function layer(name)
    return { laid = {}, on = function() return true end, native = function() return true end, drop = function() end }
  end
  local T, R, F = layer(), layer(), layer()
  T.check = {}
  local a = getRoomArea(1)
  R.show = function(aid) log[#log + 1] = "start" for _ = 1, 3 do elro.draw_tick() log[#log + 1] = "." end R.laid[aid] = 6 end
  F.show = function(aid) F.laid[aid] = 6 end
  T.layout = function(aid) log[#log + 1] = "end" T.laid[aid] = 6 end
  elro.transitions, elro.regions, elro.floors = T, R, F
  elro.mapdraw.native = function() return false end
  elro.here = function() return 1 end
  elro.DRAW_SLICE = -1
  elro.canvas_show(a)
  eq(table.concat(log, " "), "start", "a round pauses")
  elro.canvas_show(a)
  pump()
  eq(table.concat(log, " "), "start . . . end", "...is not started twice, and finishes")
  log = {} ; elro.canvas_moved(a) ; elro.canvas_moved(a) ; pump()
  eq(table.concat(log, " "), "start start . . . end", "moved rooms start it over")
  log = {} ; elro.canvas_moved(a) ; elro.drawCost[a] = 0 ; elro.canvas_grew(a)
  local grow = table.remove(Q) ; grow.f() ; pump()
  eq(table.concat(log, " "), "start . . . end start . . . end", "a new room meanwhile: another follows")
  log = {} ; elro.canvas_moved(a) ; elro.draw_stop() ; pump()
  eq(table.concat(log, " "), "start", "given up, it does no more")
  eq(T.laid[a], nil, "...and its map is drawn when next shown")
  -- stepping through a layout moves the rooms: nothing is drawn round them until it ends
  local gone = {}
  for name, L in pairs({ boxes = T, borders = R, patches = F }) do L.drop = function(aid) gone[name] = aid end end
  log = {} ; elro.canvas_moved(a) ; elro.canvas_bare(a) ; pump()
  eq(table.concat(log, " "), "start", "a bare map: the round under way is given up")
  eq(gone.boxes == a and gone.borders == a and gone.patches == a, true, "...and all layers are taken off")
  log = {} ; elro.canvas_show(a) ; elro.canvas_moved(a) ; pump()
  eq(#log, 0, "...nothing is drawn on it")
  elro.undrawn = nil ; elro.canvas_show(a) ; pump()
  eq(table.concat(log, " "), "start . . . end", "...and all of it once it is over")
  -- a full redraw: a layer that is off is taken away at once, the others drawn in a round and only there
  local typed = elro.typed_lines
  local function inside(name) if next(elro.drawing) then log[#log + 1] = name else log[#log + 1] = name .. " OUTSIDE" end end
  local show = R.show
  R.show = function(aid) inside("borders") return show(aid) end
  T.layout = function(aid) inside("boxes") T.laid[aid] = 6 end
  elro.typed_lines = function(aid) inside("typed") elro.typedLaid[aid] = 6 end
  F.on = function() return false end
  F.clear_all = function() log[#log + 1] = "patches off" end
  log = {} ; elro.canvas_moved(a) ; elro.redraw_round() ; pump()
  eq(table.concat(log, " "), "borders start patches off borders start . . . boxes typed", "a full redraw is one round")
  elro.typed_lines = typed
  elro.transitions, elro.regions, elro.floors, elro.draw_tick, elro.here, elro.DRAW_SLICE, elro.mapdraw.native = unpack(had)
end


print(string.format("test_robust: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
