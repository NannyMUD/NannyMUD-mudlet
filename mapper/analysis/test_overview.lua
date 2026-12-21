-- mapoverview: areas land beside their doors, a loose piece of the root anchors nothing, an area reached
-- only by a special exit goes beside it, and the picture is written.
-- Run: luajit analysis/test_overview.lua      (from the client dir)
dofile("analysis/engine_load.lua")

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local special = {}
getSpecialExitsSwap = function(id) return special[id] or {} end

reset_map()
local world = addAreaName("world")
local leo = addAreaName("leo")
local che = addAreaName("che")
local port = addAreaName("port")
local lost = addAreaName("lost")
local function room(id, aid, x, y)
  addRoom(id) ; setRoomArea(id, aid) ; setRoomCoordinates(id, x, y, 0)
end
local function both(a, b, d, back) setExit(a, b, d) ; setExit(b, a, back) end

-- the road: 1 2 3 going east; a loose world room far away
room(1, world, 0, 0) ; room(2, world, 1, 0) ; room(3, world, 2, 0)
both(1, 2, "east", "west") ; both(2, 3, "east", "west")
room(9, world, 500, 500)
-- leo north of road room 2, in its own coordinates around (10, 10)
room(11, leo, 10, 10) ; room(12, leo, 10, 11)
both(2, 11, "north", "south") ; both(11, 12, "north", "south")
-- che east of leo's top room
room(21, che, -5, -5)
both(12, 21, "east", "west")
-- port only through a special exit from road room 3, and cove south of port
room(31, port, 0, 0) ; room(32, port, 0, 1)
special[3] = { ["board ship"] = 31 }
local cove = addAreaName("cove")
room(51, cove, 7, 7)
both(31, 51, "south", "north")
-- lost only off the loose world room, by a compass exit
room(41, lost, 0, 0)
both(9, 41, "north", "south")

-- the game's stand-in for unmapped places, which leo and che both lead into
room(99, world, 1, 1) ; setRoomName(99, "Off the map")
setExit(12, 99, "west") ; setExit(21, 99, "north")
-- drech in three pieces: one west of road room 1, one east of cove, one only climbed to from the first
local drech = addAreaName("drech")
room(61, drech, 0, 0) ; room(62, drech, -1, 0) ; both(61, 62, "west", "east")
both(1, 61, "west", "east")
room(63, drech, 5, 5)
both(51, 63, "east", "west")
room(64, drech, 9, 9)
special[62] = { climb = 64 }
-- a world room north of road room 3, and a tall area north of road room 1 that the row between must fit
room(5, world, 2, 1) ; both(3, 5, "north", "south")
local tall = addAreaName("tall")
for i = 0, 5 do room(70 + i, tall, 0, i) end
for i = 0, 4 do both(70 + i, 71 + i, "north", "south") end
both(1, 70, "north", "south")

-- tower: in through a portal from road room 1, out by a one-way exit north onto road room 3
local tower = addAreaName("tower")
room(81, tower, 0, 0) ; room(82, tower, 0, 1) ; both(81, 82, "north", "south")
special[1] = { ["enter portal"] = 81 }
setExit(82, 3, "north")

-- vast: forty cells wide, south of road room 2
local vast = addAreaName("vast")
for i = 0, 40 do room(100 + i, vast, i, 0) end
for i = 0, 39 do both(100 + i, 101 + i, "east", "west") end
both(2, 100, "south", "north")

local w = assert(elro.overview.build())
local function at(r) local o = w.off[w.areaOf[r]] ; return w.pos[r][1] + o[1], w.pos[r][2] + o[2] end
local gv = w.group[vast]
eq(gv ~= nil and gv > 0 and w.groups[gv].dock, 2, "vast, too big for its door, is drawn in a panel reached from road room 2")
local mark
local rx, ry = at(2)
for _, s in ipairs(w.stubs) do if s.aid == vast then mark = s end end
eq(mark and mark.group, 0, "and marked on the mainland")
eq(mark and mark.y < ry and math.abs(mark.x - rx) <= 2, true, "the mark sits south of its door")
local gt = w.group[tower]
eq(gt ~= nil and gt > 0 and w.groups[gt].cmd, "enter portal", "a one-way exit out does not pull tower onto the mainland")
local boxes = {}
for aid, list in pairs(w.areaRooms) do
  if w.off[aid] and not w.hubs[aid] and #list > 0 then
    local b = {}
    for _, r in ipairs(list) do
      local x, y = at(r)
      b[1], b[2] = math.min(b[1] or x, x), math.min(b[2] or y, y)
      b[3], b[4] = math.max(b[3] or x, x), math.max(b[4] or y, y)
    end
    boxes[#boxes + 1] = b
  end
end
local interleave = false
for i = 1, #boxes do
  for j = i + 1, #boxes do
    local a, b = boxes[i], boxes[j]
    if a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4] then interleave = true end
  end
end
eq(interleave, false, "no two areas' boxes overlap")
eq(w.areaOf[61], drech, "drech's first piece keeps the area")
eq(w.areaOf[64], drech, "a piece with no way out goes with the piece that climbs to it")
local d2 = w.areaOf[63]
eq(d2 ~= drech and w.names[d2], "drech 2", "drech's piece off cove is a piece of its own")
eq(w.group[d2], w.group[port], "and lies in port's group")
eq(w.group[drech], 0, "while its first piece is on the mainland")
eq(select(2, at(5)) - select(2, at(3)) >= 6 + 3, true, "the world's rows spread to fit the tall area")
eq(w.group[tall], 0, "the tall area is on the mainland")
eq(w.areaOf[99], nil, "the stand-in room is left out")
local touches = false
for _, l in ipairs(w.links) do if l.a == 99 or l.b == 99 then touches = true end end
eq(touches, false, "no link leads to the stand-in room")
local rx, ry = at(2)
eq(select(1, at(3)) - rx, elro.overview.STRETCH, "the road is stretched")
local x, y = at(11)
eq(x == rx and y > ry, true, "leo's door room lies north of road room 2")
eq(w.how[leo], "door", "leo placed by its door")
local tx, ty = at(12)
x, y = at(21)
eq(y == ty and x > tx, true, "che lies east of leo's top room")
eq(w.how[che], "door", "che placed through leo")
eq(w.group[leo], 0, "leo is on the mainland")
local gp = w.group[port]
eq(gp ~= nil and gp > 0, true, "port, reached by boat, starts a group of its own")
eq(gp and w.groups[gp].seed, port, "port's group starts from port")
eq(gp and w.groups[gp].cmd, "board ship", "the group says how it is reached")
eq(w.group[cove], gp, "cove, south of port, is in port's group")
local px, py = at(31)
x, y = at(51)
eq(x == px and y < py, true, "cove hangs south of port")
local _, _, mx1 = 0, 0, -math.huge
for aid, g in pairs(w.group) do
  if g == 0 then for _, r in ipairs(w.areaRooms[aid]) do mx1 = math.max(mx1, (at(r))) end end
end
eq(gp and w.groups[gp].x0 > mx1, true, "port's panel lies beside the mainland, not on it")
local gl = w.group[lost]
eq(gl ~= nil and gl > 0 and w.groups[gl].dock == nil, true, "an area nothing usable leads to gets a panel, unreached")
local cells = {}
local overlap = false
for r in pairs(w.pos) do
  if w.off[w.areaOf[r]] then
    local cx, cy = at(r)
    local k = cx .. "," .. cy
    if cells[k] and cells[k] ~= w.areaOf[r] then overlap = true end
    cells[k] = w.areaOf[r]
  end
end
eq(overlap, false, "no two areas share a cell")

local svg = elro.overview.svg(w)
eq(svg ~= nil and svg:find("<svg", 1, true) ~= nil, true, "an svg is made")
eq(svg:find("board ship", 1, true) ~= nil, true, "the panel title names the way in")
eq(svg:find(">che<", 1, true) ~= nil, true, "areas are named")

-- leo set apart: it and che, which hangs off it, leave the mainland together
local ud = {}
getMapUserData = function(k) return ud[k] or "" end
setMapUserData = function(k, v) ud[k] = v end
eq(select(2, elro.overview.set_apart("le", true)), true, "a unique part of a name sets it apart")
eq(select(2, elro.overview.set_apart("leo", true)), false, "setting it apart again changes nothing")
w = assert(elro.overview.build())
local gleo = w.group[leo]
eq(gleo ~= nil and gleo > 0, true, "leo, set apart, starts a group")
eq(w.group[che], gleo, "che goes with leo")
eq(gleo and w.groups[gleo].dock, 2, "leo's group is reached from road room 2")
eq(select(2, elro.overview.set_apart("leo", false)), true, "join puts it back")
eq(next(elro.overview.apart_ids()), nil, "nothing is set apart")

-- the index: areas as boxes, a named way placing its box like a door
w = assert(elro.overview.build(nil, true))
eq(w.mini[leo] ~= nil and w.mini[world] == nil, true, "in the index an area is a box, the world is not")
eq(w.group[port], 0, "port, reached by boat, sits on the mainland beside its pier")
eq(w.group[vast], 0, "vast is a box like any other")
local gl2 = w.group[lost]
eq(gl2 and gl2 > 0 and w.groups[gl2].title, "not reached", "what nothing reaches is in one panel")
local boxes2, clash = {}, false
for aid, m in pairs(w.mini) do
  if w.off[aid] then
    local o = w.off[aid]
    for _, b in ipairs(boxes2) do
      if o[1] - m[1] <= b[3] and b[1] <= o[1] + m[1] and o[2] - m[2] <= b[4] and b[2] <= o[2] + m[2] then clash = true end
    end
    boxes2[#boxes2 + 1] = { o[1] - m[1], o[2] - m[2], o[1] + m[1], o[2] + m[2] }
  end
end
eq(clash, false, "no two boxes overlap")
local body, geo = elro.overview.svg_parts(w)
eq(body:find(">leo<", 1, true) ~= nil and geo.W > 0, true, "the index is drawn")
local ux, uy = geo.to(w.off[leo][1], w.off[leo][2])
local bx, by = geo.from(ux, uy)
eq(math.abs(bx - w.off[leo][1]) < 1e-6 and math.abs(by - w.off[leo][2]) < 1e-6, true, "drawing units map back to cells")

print(string.format("%d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
