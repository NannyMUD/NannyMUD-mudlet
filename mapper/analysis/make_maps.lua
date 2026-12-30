-- Writes analysis/maps/*.txt: invented areas in the format of 'mapdump', for the tests that lay
-- out a whole map. None is an area of a real game. Run from mapper/:  luajit analysis/make_maps.lua
local STEP = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 },
  northeast = { 1, 1 }, northwest = { -1, 1 }, southeast = { 1, -1 }, southwest = { -1, -1 }, up = { 0, 0, 1 }, down = { 0, 0, -1 } }
local BACK = { north = "south", south = "north", east = "west", west = "east", northeast = "southwest",
  southwest = "northeast", northwest = "southeast", southeast = "northwest", up = "down", down = "up" }

-- random numbers of our own: math.random differs between Lua builds
local seed = 1
local function rnd(n)
  seed = (seed * 16807) % 2147483647
  return seed % n + 1
end

local rooms, order, first
local function new(from, s) rooms, order, first, seed = {}, {}, from, s end
local function room(x, y, z)
  local id = first + #order
  order[#order + 1] = id
  rooms[id] = { x = x, y = y, z = z or 0, exits = {} }
  return id
end
local function join(a, d, b, oneway)
  assert(not rooms[a].exits[d], "exit taken")
  rooms[a].exits[d] = b
  if not oneway then
    assert(not rooms[b].exits[BACK[d]], "exit back taken")
    rooms[b].exits[BACK[d]] = a
  end
end
-- a line of n rooms from `a`; returns the last
local function line(a, d, n)
  for _ = 1, n do
    local r, s = rooms[a], STEP[d]
    local b = room(r.x + s[1], r.y + s[2], r.z + (s[3] or 0))
    join(a, d, b)
    a = b
  end
  return a
end
local function save(name, note)
  local f = assert(io.open("analysis/maps/" .. name .. ".txt", "wb"))
  f:write("-- invented: ", note, "\n")
  for _, id in ipairs(order) do
    local r, ex = rooms[id], {}
    for d, to in pairs(r.exits) do ex[#ex + 1] = d .. "->" .. to end
    table.sort(ex)
    f:write(string.format("  %d (%d,%d,%d) area=%s [%s]\n", id, r.x, r.y, r.z, name, table.concat(ex, ", ")))
  end
  f:close()
  print(string.format("%-10s %3d rooms  %s", name, #order, note))
end

-- streets around a square, houses along them: everything fits the grid
new(1001, 11)
do
  local at = {}
  for y = 0, 6 do for x = 0, 8 do
    if x % 4 == 0 or y % 3 == 0 then at[x .. "," .. y] = room(x, y) end
  end end
  for y = 0, 6 do for x = 0, 8 do
    local a, e, n = at[x .. "," .. y], at[(x + 1) .. "," .. y], at[x .. "," .. (y + 1)]
    if a and e then join(a, "east", e) end
    if a and n then join(a, "north", n) end
  end end
  for _, h in ipairs({ { 2, 0, "south" }, { 6, 0, "south" }, { 0, 2, "west" }, { 8, 4, "east" }, { 3, 6, "north" }, { 5, 6, "north" } }) do
    line(at[h[1] .. "," .. h[2]], h[3], 1 + rnd(3))
  end
end
save("village", "streets, a square and dead ends")

-- a road round a hill whose sides do not add up, with a path across: some exit must stretch
new(2001, 7)
do
  local a = room(0, 0)
  local b = line(a, "east", 6)
  local c = line(b, "north", 4)
  local d = line(c, "west", 3)
  local e = line(d, "south", 2)
  join(e, "southwest", a)
  local mid = line(rooms[a].exits.east, "south", 3)
  line(mid, "southeast", 2)
  local f = line(d, "northwest", 2)
  line(f, "north", 2)
end
save("hill", "a loop whose sides do not add up")

-- a small square with a corner room on each side, and a long way round from each of them back to
-- the stem below: all diagonals can run at 45, but only when both loops are given room
new(8001, 3)
do
  local g = {}
  for y = 0, 2 do for x = 0, 2 do g[x .. y] = room(x, y) end end
  for y = 0, 2 do for x = 0, 2 do
    if x < 2 then join(g[x .. y], "east", g[(x + 1) .. y]) end
    if y < 2 then join(g[x .. y], "north", g[x .. (y + 1)]) end
  end end
  local w, e = room(-1, 1), room(3, 1)
  join(w, "northeast", g["02"]) join(w, "east", g["01"]) join(w, "southeast", g["00"])
  join(e, "northwest", g["22"]) join(e, "west", g["21"]) join(e, "southwest", g["20"])
  local foot = line(g["10"], "south", 5)
  local r = line(line(line(foot, "east", 6), "north", 2), "northeast", 1)
  join(e, "southeast", r)
  local l = line(line(line(foot, "west", 4), "northwest", 1), "north", 1)
  join(w, "southwest", l)
end
save("kite", "two loops that share a stem, all diagonals true")

-- two loops side by side with a small cross of rooms in the second: it needs room, and the moves
-- that make it must not leave the first loop slanted
new(9001, 3)
do
  local a = room(0, 0)
  local top = line(line(a, "west", 1), "northwest", 1)
  local low = line(line(line(line(top, "southwest", 1), "south", 1), "southeast", 1), "east", 1)
  local tip = line(low, "north", 1)
  join(tip, "northeast", a)
  local e = line(low, "east", 1)
  join(e, "northwest", tip)
  local side = line(line(a, "east", 1), "south", 1)
  join(line(e, "east", 1), "north", side)
  local c = line(side, "west", 3)
  line(line(side, "east", 2), "north", 1)
  for _, d in ipairs({ "north", "northeast", "south", "southeast", "west" }) do line(c, d, 1) end
  line(rooms[c].exits.east, "south", 1)
end
save("yard", "a cross of rooms in the second of two loops")

-- a square of twelve rooms joined on the slant too, a road round it and dead ends below: the square
-- stays tight, and the triangle beside it grows with the road
new(9201, 7)
do
  local at = {}
  for y = 0, 3 do for x = 0, 2 do at[x .. y] = room(x, -y) end end
  for y = 0, 3 do
    for x = 0, 2 do
      local a = at[x .. y]
      if x < 2 then join(a, "east", at[(x + 1) .. y]) end
      if y < 3 then
        join(a, "south", at[x .. (y + 1)])
        if x < 2 then join(a, "southeast", at[(x + 1) .. (y + 1)]) end
        if x > 0 then join(a, "southwest", at[(x - 1) .. (y + 1)]) end
      end
    end
  end
  local w = line(at["01"], "west", 2)
  local gate = line(at["21"], "east", 2)
  local far = line(gate, "east", 1)
  local fork = line(at["13"], "south", 1)
  local low = line(fork, "south", 1)
  local sw = line(low, "west", 1)
  join(w, "south", sw)
  local se = line(low, "east", 1)
  join(gate, "south", se)
  join(far, "southwest", se)
  line(far, "northeast", 3)
  line(fork, "west", 1) ; line(fork, "east", 2) ; line(line(fork, "southeast", 1), "east", 1)
  line(at["03"], "south", 1) ; line(at["23"], "south", 1)
  line(at["22"], "east", 1) ; line(at["02"], "west", 1) ; line(at["03"], "west", 1) ; line(at["23"], "east", 1)
end
save("market", "a square with diagonals inside a road, and a triangle beside it")

-- two roads that cross with no room where they meet, joined at their ends
new(3001, 5)
do
  local w = room(0, 0)
  local e = line(w, "east", 5)
  local s = line(rooms[rooms[w].exits.east].exits.east, "south", 2)
  s = line(s, "east", 1)
  local n = line(e, "north", 3)
  n = line(n, "west", 3)
  join(n, "south", s)
  line(w, "west", 2)
  line(n, "north", 2)
end
save("bridge", "a road over another")

-- a wood: a grid with rooms and paths missing, some of the paths diagonal
new(4001, 4242)
do
  local at = {}
  local W, H = 14, 10
  at["0,0"] = room(0, 0)
  local open = { "0,0" }
  while #order < 110 do
    local k = open[rnd(#open)]
    local r = rooms[at[k]]
    local dirs = { "north", "south", "east", "west", "north", "south", "east", "west", "northeast", "southwest" }
    local d = dirs[rnd(#dirs)]
    local x, y = r.x + STEP[d][1], r.y + STEP[d][2]
    if x >= 0 and x < W and y >= 0 and y < H and not r.exits[d] then
      local to = at[x .. "," .. y]
      if not to then
        to = room(x, y)
        at[x .. "," .. y] = to
        open[#open + 1] = x .. "," .. y
      end
      join(at[k], d, to)
    end
  end
end
save("wood", "a large irregular area that fits the grid")

-- four halls of a castle, each a ring, joined through long passages of the wrong length
new(5001, 99)
do
  local function ring(x, y, w, h)
    local a = room(x, y)
    local b = line(a, "east", w)
    local c = line(b, "north", h)
    local d = line(c, "west", w)
    local e = line(d, "south", h - 1)
    join(e, "south", a)
    return a, b, c, d
  end
  local _, b1, c1 = ring(0, 0, 4, 3)
  local a2, _, _, d2 = ring(8, 0, 3, 5)
  local a3, b3 = ring(0, 8, 5, 2)
  local a4 = ring(10, 9, 2, 2)
  join(line(b1, "east", 2), "east", a2)
  join(line(c1, "north", 3), "north", a3)
  join(line(b3, "east", 5), "east", a4)
  join(line(d2, "north", 1), "north", rooms[rooms[b3].exits.east].exits.east)
end
save("castle", "rings joined by passages")

-- a maze: every exit leads somewhere, few lead back
new(6001, 31337)
do
  for i = 0, 15 do room(i % 4, math.floor(i / 4)) end
  local dirs = { "north", "south", "east", "west" }
  for _, a in ipairs(order) do for _, d in ipairs(dirs) do
    if rnd(4) > 1 then join(a, d, order[rnd(#order)], true) end
  end end
  local door = room(-1, 0)
  if rooms[order[1]].exits.west then rooms[order[1]].exits.west = nil end
  join(order[1], "west", door)
  line(door, "west", 3)
end
save("maze", "exits that do not lead back")

-- a tower of five floors and a cellar, the stairs in a different corner of each
new(7001, 3)
do
  local below
  for z = -1, 4 do
    local a = room(0, 0, z)
    local b = line(a, "east", 2)
    local c = line(b, "north", 2)
    local d = line(c, "west", 2)
    join(d, "south", line(a, "north", 1))
    if below then join(below, "up", ({ a, b, c, d })[(z + 1) % 4 + 1]) end
    below = ({ c, d, a, b })[(z + 1) % 4 + 1]
  end
  line(order[1], "west", 4)
end
save("tower", "floors joined by stairs")
