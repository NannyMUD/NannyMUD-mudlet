-- Offline checks for lua/floors.lua: which rooms make a floor, how far up or down it is, and its patches
local rooms, exits, area, special, drawn = {}, {}, {}, {}, {}
function getRoomCoordinates(id) local r = rooms[id] return r[1], r[2], r[3] or 0 end
function getRoomExits(id) return exits[id] or {} end
function getRoomArea() return 1 end
function getAreaRooms() local t = {} for id in pairs(rooms) do t[#t + 1] = id end return t end
function roomExists(id) return rooms[id] ~= nil end
elro = {
  real_area = function(id) return area[id] or "a" end,
  special_list = function(id) return special[id] or {} end,
  cmd_vert = function(cmd) return cmd:match("(%a+)$") end,
  mapdraw = { native = function() return true end, sweep = function() end,
    remove = function(_, id) drawn[id] = nil end, add = function(_, id, d) drawn[id] = d end },
}
elro.kv_load, elro.kv_save = function() return {} end, function() end
dofile("lua/regions.lua")
dofile("lua/floors.lua")
local F = elro.floors

local fails = 0
local function check(name, ok, detail)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. name .. (detail and (" " .. detail) or ""))
end
local function world(r, e, a, s) rooms, exits, area, special = r, e, a or {}, s or {} end
local function levels()
  local out, ids = {}, {}
  for id in pairs(rooms) do ids[#ids + 1] = id end
  for _, f in ipairs(F.find(ids)) do for _, id in ipairs(f.rooms) do out[id] = f.level end end
  return out
end
local function same(got, want)
  for i, v in ipairs(want) do if got[i] ~= v then return false, "room " .. i .. " is " .. tostring(got[i]) end end
  return true
end

-- 1-2-3 the street, 4-5 over 3, 6 over 5, 7 under 1
local r = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 2 }, { 4, 2 }, { 5, 4 }, { -1, -2 } }
local e = { { east = 2, down = 7 }, { east = 3, west = 1 }, { up = 4 }, { east = 5, down = 3 }, { up = 6 }, {}, {} }
world(r, e)
check("levels from the largest floor, one-way exits included", same(levels(), { 0, 0, 0, 1, 1, 2, -1 }))
world(r, e, { [6] = "b" })
check("another area counts by itself", same(levels(), { 0, 0, 0, 1, 1, 0, -1 }))
world(r, { { east = 2 }, { east = 3 }, {}, { east = 5 }, {}, {}, {} }, nil,
  { [3] = { { to = 4, cmd = "climb up" } }, [1] = { { to = 7, cmd = "enter hole" } } })
check("a typed way up counts, another typed way is level", same(levels(), { 0, 0, 0, 1, 1, 0, 0 }))
-- 1-2 the street, 3 another area's, 4-5 the street again with a mirror to 6 under 1
world({ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 3, 0 }, { 4, 0 }, { 0, -2 } },
  { { east = 2, down = 6 }, { east = 3 }, { east = 4 }, { east = 5 }, {}, {} },
  { [3] = "b" }, { [5] = { { to = 6, cmd = "enter mirror" } } })
check("a level walk through another area keeps the level", same(levels(), { 0, 0, 0, 0, 0, -1 }))
-- 1-3 the street, 4-5 over it, 6 a tower's top with a way straight down
local high = { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 3 }, { 1, 3 }, { 1, 6 } }
local function tower(top, way)
  world(high, { { east = 2, up = 4 }, { east = 3 }, {}, { east = 5, down = 1 }, { up = 6 }, top }, nil, way)
  return levels()
end
check("a typed way to the street does not lower a tower's top",
  same(tower({ down = 5 }, { [6] = { { to = 3, cmd = "jump" } } }), { 0, 0, 0, 1, 1, 2 }))
check("nor does a hole down to it, where stairs go both ways",
  same(tower({ down = 5 }, { [6] = { { to = 3, cmd = "slide down" } } }), { 0, 0, 0, 1, 1, 2 }))
-- 1-3 the street, 4 a cave's entrance on it, 5 under 4, 6 under 5 with a gate to the street
world({ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 3 }, { 0, -3 }, { 0, -6 } },
  { { east = 2 }, { east = 3 }, {}, { down = 5 }, { up = 4, down = 6 }, { up = 5 } }, nil,
  { [1] = { { to = 6, cmd = "enter gate" } }, [6] = { { to = 1, cmd = "enter gate" } },
    [3] = { { to = 4, cmd = "enter cave" } }, [4] = { { to = 3, cmd = "out" } } })
check("the doorway tells how deep the cave is, not the gate", same(levels(), { 0, 0, 0, 0, -1, -2 }))
check("a one-way stair up counts before a way with no height",
  same(tower({}, { [6] = { { to = 3, cmd = "jump" } }, [5] = {} }), { 0, 0, 0, 1, 1, 2 }))
world({ { 0, 0 }, { 1, 0 }, { 0, 0, 1 } }, { { east = 2, up = 3 }, {}, {} })
check("a floor on its own map level", same(levels(), { 0, 0, 1 }))

world(r, e)
F.state = true
F.show(1)
local n, tags = 0, {}
for id, d in pairs(drawn) do
  n = n + 1
  for _, s in ipairs(d.shapes) do if s.text then tags[#tags + 1] = s.text end end
end
check("three patches, a tag only on the floor of two rooms", n == 4 and #tags == 1 and tags[1] == "1 up", n .. " drawings, tags " .. table.concat(tags, ","))
local upFill = F.paint(1, { 100, 100, 100 })
local downFill = F.paint(-1, { 100, 100, 100 })
check("in an outlined area up is lighter and down darker", upFill[1] > 100 and downFill[1] < 100)

-- an area's name is taken off and put back after the patches
local order = {}
local add = elro.mapdraw.add
elro.mapdraw.add = function(a, id, d) order[#order + 1] = id add(a, id, d) end
elro.regions.draw("auto:1:a", { 1, 2, 3 }, { label = "a" })
order = {}
F.drop(1)
F.show(1)
check("the area's name is drawn last", order[#order] == "region:auto:1:a:0:name", tostring(order[#order]))
elro.mapdraw.add = add
elro.regions.clear("auto:1:a")
F.state = false
elro.mapdraw.sweep_all = function() end
F.clear_all()
check("off takes them away", next(drawn) == nil)

-- layers: a new label takes the lowest free number, and lies over those with a lower one
local at, byNumber = {}, {}
elro.mapdraw.remove = function(_, id) if at[id] then byNumber[at[id]] = nil at[id] = nil end end
elro.mapdraw.add = function(a, id)
  elro.mapdraw.remove(a, id)
  local n = 0
  while byNumber[n] do n = n + 1 end
  at[id], byNumber[n] = n, id
end
elro.is_hub = function() return false end
world(r, e, { [6] = "b", [7] = "b" })
rooms[8], area[8], exits[7] = { -1, -4 }, "b", { down = 8 }
local function layered()
  local top = { outline = -1, patch = -1 }
  local low = { patch = 1e9, name = 1e9 }
  for id, n in pairs(at) do
    local kind = id:match("^region:floor:") and "patch" or id:match(":name$") and "name" or "outline"
    if top[kind] then top[kind] = math.max(top[kind], n) end
    if low[kind] then low[kind] = math.min(low[kind], n) end
  end
  return top.outline < low.patch and top.patch < low.name and low.name < 1e9,
    top.outline .. " < " .. low.patch .. ".." .. top.patch .. " < " .. low.name
end
elro.regions.state, F.state = true, true
elro.regions.show(1)
F.show(1)
check("outlines, then patches, then names", layered())
elro.regions.clear_all()
elro.regions.laid = {}
elro.regions.show(1)
F.show(1)
check("the same after the borders are redrawn", layered())

-- drawings an earlier session left in the map are gone before the first new one is numbered
local noSweep = elro.mapdraw.sweep
elro.mapdraw.sweep = function(a, pattern)
  local ids = {}
  for id in pairs(at) do if id:match(pattern) then ids[#ids + 1] = id end end
  for _, id in ipairs(ids) do elro.mapdraw.remove(a, id) end
end
for id in pairs(at) do at[id] = nil end
for n in pairs(byNumber) do byNumber[n] = nil end
elro.regions.drawn, elro.regions.names, elro.regions.specs, elro.regions.auto, elro.regions.laid = {}, {}, {}, {}, {}
F.drawn, F.laid = {}, {}
for i = 1, 9 do elro.mapdraw.add(1, "region:floor:1:" .. i .. ":0:1") end
elro.regions.show(1)
F.show(1)
local below = layered()
elro.mapdraw.add(1, "t1")
for id, n in pairs(at) do if id ~= "t1" and n > at.t1 then below = false end end
check("a box lies over everything after a restart", below, at.t1)
elro.mapdraw.sweep = noSweep

-- nine areas in a row along a hub: neighbours differ
rooms, exits, area = {}, {}, {}
local id = 0
for a = 1, 9 do
  for y = 0, 1 do id = id + 1 rooms[id], area[id] = { a, y, 0 }, "area" .. a end
end
for y = 2, 6 do
  for x = 1, 9 do id = id + 1 rooms[id], area[id] = { x, y, 0 }, "zworld" end
end
elro.is_hub = function(a) return a == "zworld" end
elro.regions.laid = {}
elro.regions.show(1)
local col = elro.regions.colors[1]
check("a hub is outlined too", col.zworld ~= nil)
local clash = {}
for a = 1, 9 do
  if col["area" .. a] == col.zworld or col["area" .. a] == col["area" .. (a + 1)] then clash[#clash + 1] = a end
end
check("areas that touch have different colours", #clash == 0, table.concat(clash, ","))

-- an area alone on its map: a backdrop under every room, no name, floors in its shades
elro.regions.clear("auto:1:zworld")
world(r, e)
elro.regions.laid = {}
drawn = {}
elro.mapdraw.remove = function(_, id) drawn[id] = nil end
elro.mapdraw.add = function(_, id, d) drawn[id] = d end
elro.regions.show(1)
F.show(1)
local outlines, names, blue = 0, 0, 0
local own = elro.regions.colors[1] and elro.regions.colors[1].a
for id, d in pairs(drawn) do
  if id:match("^region:auto:") then
    if id:match(":name$") then names = names + 1 else outlines = outlines + 1 end
  elseif own and d.shapes[1].fill then
    for _, lv in ipairs({ 1, -1 }) do
      if d.shapes[1].fill[1] == F.paint(lv)[1] then blue = blue + 1 end
    end
  end
end
check("an area alone on its map has a backdrop and no name", own and outlines == 5 and names == 0, outlines .. " outlines, " .. names .. " names")
check("its floors are shades of its colour", own and blue == 0, tostring(blue))

-- a tower beside its ground floor: no ground colour between the floors
world({ { 0, 0 }, { 1, 0 }, { 3, 1 }, { 5, 2 }, { 7, 3 } },
  { { east = 2 }, { up = 3 }, { up = 4 }, { up = 5 }, {} })
elro.regions.laid = {}
elro.regions.show(1)
local sets, between = elro.regions.floors[1] or {}, false
for _, id in ipairs({ 3, 4, 5 }) do
  local n = 0
  for _ in pairs(sets[id] or {}) do n = n + 1 end
  if n ~= 1 then between = true end
end
local pieces = 0
for id in pairs(drawn) do if id:match("^region:auto:1:a:0:%d+$") then pieces = pieces + 1 end end
check("each floor of a tower is a piece of its own", not between and pieces == 4, pieces)
local a1, a2, a3 = F.paint(1, { 100, 100, 100 }, 11)[4], F.paint(6, { 100, 100, 100 }, 11)[4], F.paint(11, { 100, 100, 100 }, 11)[4]
check("the higher the lighter", a1 < a2 and a2 < a3, a1 .. " " .. a2 .. " " .. a3)
check("one floor up looks the same in any area", F.paint(1, { 100, 100, 100 }, 1)[4] == a1)

-- a ring of rooms holds the tag in its middle, unless the area's name is there
local ring, i = {}, 0
for x = 0, 6 do for y = 0, 4 do if x == 0 or x == 6 or y == 0 or y == 4 then i = i + 1 ring[i] = { x, y } end end end
rooms, exits = ring, {}
local ids = {}
for k = 1, i do ids[k] = k end
local set = elro.regions.cells(ids)
local x, y = elro.regions.label_spot(set, "1 up")
local busy = {}
for bx = 1, 5 do busy[bx .. "," .. y] = true end
local x2, y2 = elro.regions.label_spot(set, "1 up", nil, busy)
check("a tag moves off a name", x and y2 ~= y, tostring(y) .. " then " .. tostring(y2))

-- a room walled in by another area's outline has its name over that, off rooms and lines
local wall, held = {}, {}
for bx = -9, 9 do for by = -9, 9 do wall[bx .. "," .. by] = true end end
for bx = -9, 9 do held[bx .. ",0"], held[bx .. ",1"] = true, true end
local nx, ny = elro.regions.label_spot({ ["0,0"] = { 0, 0, "room" } }, "meadow", wall, held, true)
check("a walled-in name lies over the outline", ny == -1, tostring(ny))

local all = {}
for bx = -9, 15 do for by = -9, 13 do all[bx .. "," .. by] = true end end
check("a tag with no free spot is left out", elro.regions.label_spot(set, "1 up", nil, all) == nil)

-- outlines of other levels: named by the true floor, not by the map level
local levels_shown = true
function getConfig() return levels_shown end
local function strip(first, n, x, y, z)
  for i = 0, n - 1 do
    rooms[first + i] = { x + i, y, z }
    exits[first + i] = i < n - 1 and { east = first + i + 1 } or {}
  end
end
-- the text and tooltips of the outlines seen from a map level
local function seen(z)
  local tag, tips = {}, {}
  for id, d in pairs(drawn) do
    if id:find(":levels:", 1, true) and d.z == z then
      for _, sh in ipairs(d.shapes) do if sh.text then tag[#tag + 1] = sh.text end end
      if not id:find(":tag", 1, true) then tips[#tips + 1] = d.tooltip end
    end
  end
  table.sort(tag) table.sort(tips)
  return table.concat(tag, "|"), table.concat(tips, "|")
end
local function redraw()
  drawn = {}
  local R = elro.regions
  R.forget() F.forget()
  R.state, F.state = true, true
  R.show(1)
end
-- the main floor 1-9 on map level 0, 11-13 two down on it too, 21-24 one down on the level under it
rooms, exits, area, special = {}, {}, {}, {}
strip(1, 9, 0, 0, 0) strip(11, 3, 20, 0, 0) strip(21, 4, 10, 6, -1)
exits[1].down, exits[21].down = 21, 11
redraw()
local tag, tip = seen(0)
check("between two floors of this level: its own tag", tag == "a 1 down" and tip == "a 1 down", tag .. ", " .. tip)
tag = seen(-1)
check("and that level sees the larger floor above it", tag == "a above", tag)
-- only the deep floor is left on the level: what is drawn under it is above
rooms[1], exits[1] = { 0, 0, 5 }, { east = 2, down = 21 }
for i = 2, 9 do rooms[i][3] = 5 end
redraw()
tag, tip = seen(0)
check("drawn under this level, but really above", tag == "a above" and tip == "a above", tag .. ", " .. tip)
-- an ordinary map, and an area with no floor here
rooms, exits, area = {}, {}, {}
strip(1, 5, 0, 0, 0) strip(11, 4, 0, 3, -1) strip(21, 4, 0, 8, 1)
exits[1].down = 11
for i = 21, 24 do area[i] = "b" end
redraw()
tag = seen(0)
check("below and above, as drawn", tag == "a below|b above", tag)
-- the one above is lighter than its area, the one below has the area's own colour
local shade = {}
for id, d in pairs(drawn) do
  if id:find(":levels:", 1, true) and not id:find(":tag", 1, true) and d.z == 0 then shade[d.tooltip] = d.shapes[1].color end
end
local own, up, down = elro.regions.colors[1], shade["b above"], shade["a below"]
check("above is lighter", up[1] > own.b[1] and up[2] > own.b[2] and up[3] > own.b[3], table.concat(up, ","))
check("below keeps the colour", down[1] == own.a[1] and down[2] == own.a[2] and down[3] == own.a[3], table.concat(down, ","))

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
