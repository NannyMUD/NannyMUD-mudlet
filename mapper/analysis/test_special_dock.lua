-- special_assemble: two groups joined by a recorded typed exit are docked beside each other
-- when the smaller fits, and left alone when it does not.
-- Run: luajit analysis/test_special_dock.lua      (from the client dir)
dofile("analysis/engine_load.lua")

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-58s got %s want %s", what, tostring(got), tostring(want)))
  end
end

-- a 3x3 block of rooms 1..9 (the big group) and a 2-room hut 20,21 (the small one)
local adj = {}
local function link(a, b) adj[a] = adj[a] or {} ; adj[b] = adj[b] or {} ; adj[a].east = b ; adj[b].west = a end
local big = { coord = {} }
for i = 0, 2 do for j = 0, 2 do
  local id = i * 3 + j + 1
  big.coord[id] = { j, i } ; adj[id] = adj[id] or {}
  if j > 0 then link(id - 1, id) end
end end
local small = { coord = { [20] = { 0, 0 }, [21] = { 1, 0 } } }
link(20, 21)
elro.smap = { ["3:20"] = "enter hut", ["20:3"] = "out" }   -- room 3 is a corner: a run out of the centre (5) has no clear line
elro.smap_index_dirty()
elro.tr = function() end

local out = elro.special_assemble({ big, small }, adj)
eq(#out, 1, "the hut is docked: two groups become one")
eq(out[1].coord[20] ~= nil and out[1].coord[3] ~= nil, true, "...holding both ends of the exit")
local a, h = out[1].coord[3], out[1].coord[20]
local d = math.max(math.abs(a[1] - h[1]), math.abs(a[2] - h[2]))
eq(d >= 3 and d <= 6, true, "the hut door sits within the offset ring of room 3")
eq(math.abs(a[1] - h[1]) ~= math.abs(a[2] - h[2]), true, "...and not on a 45 (no direction claimed)")
eq(a[1] ~= h[1] and a[2] ~= h[2], true, "...nor on a compass line")
-- nothing overlaps
local cells, clash = {}, false
for _, p in pairs(out[1].coord) do
  local k = p[1] .. ":" .. p[2]
  if cells[k] then clash = true end ; cells[k] = true
end
eq(clash, false, "no two rooms share a cell after the dock")
eq(elro._specialDock.docked, 1, "the stats say one dock")

-- a pair whose rooms already share a group is not a candidate
local one = { coord = { [1] = { 0, 0 }, [2] = { 5, 5 } } }
elro.smap = { ["1:2"] = "enter" }
elro.smap_index_dirty()
local out2 = elro.special_assemble({ one, { coord = { [3] = { 0, 0 } } } }, adj)
eq(#out2, 2, "a same-group pair docks nothing")

-- decline: the anchor is boxed in by a solid 29x29 block, nothing is free as far as a line is drawn
local wall = { coord = {} }
local id = 10000
for i = -14, 14 do for j = -14, 14 do wall.coord[id] = { j, i } ; adj[id] = adj[id] or {} ; id = id + 1 end end
local centre
for r, p in pairs(wall.coord) do if p[1] == 0 and p[2] == 0 then centre = r end end
local hut = { coord = { [300] = { 0, 0 } } }
adj[300] = {}
elro.smap = { [centre .. ":300"] = "enter" }
elro.smap_index_dirty()
local out3 = elro.special_assemble({ wall, hut }, adj)
eq(#out3, 2, "with no free offset the pair is declined and both groups stay")
eq(elro._specialDock.declined, 1, "...and the stats say so")

-- the middle of a 5x5 block: no line comes out clear, so it runs behind rooms
local five, fid, mid = { coord = {} }, 20000, nil
for i = -2, 2 do for j = -2, 2 do
  five.coord[fid] = { j, i } ; adj[fid] = {}
  if i == 0 and j == 0 then mid = fid end
  fid = fid + 1
end end
elro.smap = { [mid .. ":300"] = "enter" }
elro.smap_index_dirty()
local out3b = elro.special_assemble({ five, { coord = { [300] = { 0, 0 } } } }, adj)
eq(#out3b, 1, "a way out of the middle of a grid is docked, its line behind rooms")
local q3 = out3b[1].coord[300]
eq(math.max(math.abs(q3[1]), math.abs(q3[2])) <= 5, true, "...just outside the grid")

-- the run must be clear: a column of rooms east of the anchor at x=2 blocks every slot beyond
-- it on that side, however well the slot itself fits; the hut goes west, where the run is open.
local col = { coord = { [500] = { 0, 0 } } }
adj[500] = {}
for i = 1, 9 do
  local id = 500 + i
  col.coord[id] = { 2, i - 5 } ; adj[id] = adj[id] or {}
  if i > 1 then adj[id].south = id - 1 ; adj[id - 1].north = id end
end
local hut2 = { coord = { [600] = { 0, 0 } } }
adj[600] = {}
elro.smap = { ["500:600"] = "enter" }
elro.smap_index_dirty()
local out4 = elro.special_assemble({ col, hut2 }, adj)
eq(#out4, 1, "the hut docks")
eq(out4[1].coord[600][1] < 0, true, "...on the open west side, not through the wall")

-- levels: the anchor is on a floor stacked over the same wall; the wall is on another level
-- and blocks nothing there, so the hut docks, on the anchor's level
local tower = { coord = {} }
elro._vertZ = {}
id = 700
for i = -6, 6 do for j = -6, 6 do tower.coord[id] = { j, i } ; adj[id] = {} ; elro._vertZ[id] = 0 ; id = id + 1 end end
tower.coord[900] = { 0, 0 } ; adj[900] = {} ; elro._vertZ[900] = 1
local hut3 = { coord = { [950] = { 0, 0 } } }
adj[950] = {} ; elro._vertZ[950] = 0
elro.smap = { ["900:950"] = "out", ["950:900"] = "in" }
elro.smap_index_dirty()
local out5 = elro.special_assemble({ tower, hut3 }, adj)
eq(#out5, 1, "a floor over a crowded level still docks its typed exit")
eq(elro._vertZ[950], 1, "...and the docked room is on the anchor's level")
elro._vertZ = {}

-- the way in leads to the middle of a 3x3 block: the line goes in between the rooms round it
local function block(first, w, h, x0, y0, holes)
  local G, n = { coord = {} }, first
  for y = y0, y0 + h - 1 do
    for x = x0, x0 + w - 1 do
      if not (holes and holes(x, y)) then G.coord[n] = { x, y } ; adj[n] = {} ; n = n + 1 end
    end
  end
  return G, n - 1
end
local function near_line(G, a, b)
  local p, q, least = G.coord[a], G.coord[b], math.huge
  local dx, dy = q[1] - p[1], q[2] - p[2]
  for r, c in pairs(G.coord) do
    if r ~= a and r ~= b then
      local t = ((c[1] - p[1]) * dx + (c[2] - p[2]) * dy) / (dx * dx + dy * dy)
      if t > 0 and t < 1 then
        least = math.min(least, math.abs((c[1] - p[1]) * dy - (c[2] - p[2]) * dx) / math.sqrt(dx * dx + dy * dy))
      end
    end
  end
  return least
end
local yard = block(1000, 3, 3, 0, 0)
local lane = block(1100, 30, 1, 0, 0)
elro.smap = { ["1004:1100"] = "enter" }
elro.smap_index_dirty()
local out6 = elro.special_assemble({ yard, lane }, adj)
eq(#out6, 1, "a way into the middle of a block is docked")
eq(#out6 == 1 and near_line(out6[1], 1004, 1100) >= 0.37, true, "...and its line keeps clear of every room")

-- a chamber in solid rock, ten by six: the lone room, first in the list, would take the middle
-- of it and leave no place for the hall
local function chamber()
  local rock = block(2000, 40, 32, -20, -13, function(x, y) return x >= -4 and x <= 5 and y >= 1 and y <= 6 end)
  local hall = block(5000, 7, 4, 0, 0)
  adj[4000] = {}
  local a, b
  for r, p in pairs(rock.coord) do
    if p[2] == 0 and p[1] == 0 then a = r elseif p[2] == 0 and p[1] == 2 then b = r end
  end
  return { rock, { coord = { [4000] = { 0, 0 } } }, hall }, a, b
end
local three, a7, b7 = chamber()
elro.smap = { [a7 .. ":4000"] = "enter", [b7 .. ":5000"] = "enter" }
elro.smap_index_dirty()
eq(#elro.special_assemble(three, adj), 1, "what found no place is docked first in a second go, and both fit")

-- a keep joined to each corner of a wall: placed by all four ways, the wall goes round the keep
local wall4, wn, at4 = { coord = {} }, 6000, {}
for x = -5, 5 do for y = -5, 5 do
  if math.abs(x) == 5 or math.abs(y) == 5 then
    wall4.coord[wn] = { x, y } ; adj[wn] = {} ; at4[x .. ":" .. y] = wn ; wn = wn + 1
  end
end end
local keep = block(6100, 3, 3, 0, 0)
elro.smap = { ["6100:" .. at4["-5:-5"]] = "climb", ["6102:" .. at4["5:-5"]] = "climb",
              ["6106:" .. at4["-5:5"]] = "climb", ["6108:" .. at4["5:5"]] = "climb" }
elro.smap_index_dirty()
local out7 = elro.special_assemble({ wall4, keep }, adj)
eq(#out7, 1, "a keep and its wall are docked")
local c7 = out7[1].coord
local k, lo, hi = c7[6104], c7[at4["-5:-5"]], c7[at4["5:5"]]
eq(k[1] > lo[1] and k[1] < hi[1] and k[2] > lo[2] and k[2] < hi[2], true, "...with the wall round the keep")

-- the knob
elro.specialDock = false
eq(#elro.special_assemble({ big, small }, adj), 2, "specialDock = false leaves the groups alone")
elro.specialDock = nil

print(string.format("test_special_dock: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
