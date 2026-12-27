-- A walled loop keeps the yard beyond its way out inside it (inside.lua).
-- Run from mapper/:  luajit analysis/test_inside.lua
function getRooms() return {} end
elro = {}
for _, m in ipairs({ "geom", "keys", "game", "core", "tune", "canvas", "inside", "topo" }) do dofile("lua/" .. m .. ".lua") end

function elro.step_snap() end
local listed = false
function elro.shipped() return { overlook = { keep = listed } } end
function elro.real_area() return "keep" end

local fails = 0
local function check(what, ok, got)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. what .. (got ~= nil and " " .. tostring(got) or ""))
end

local BACK = { north = "south", south = "north", east = "west", west = "east" }
-- a ring round everything, a gate in its south side, a yard north of the gate and a walled house
-- north of the yard, whose south wall crosses the way to the yard
local function build(opt)
  local at = {
    [1] = { 0, 0 }, [2] = { 6, 0 }, [3] = { 14, 0 }, [4] = { 14, 16 }, [5] = { 0, 16 },
    [6] = { 6, 2 }, [7] = { opt.wide or 8, 2 }, [8] = { opt.wide or 8, 4 }, [9] = { 6, 4 },
    [10] = { 6, 8 }, [11] = { 9, 8 }, [12] = { 9, 6 }, [13] = { 3, 6 }, [14] = { 3, 8 },
  }
  local adj = {}
  for r in pairs(at) do adj[r] = {} end
  local function join(a, d, b) adj[a][d] = b ; adj[b][BACK[d]] = a end
  join(1, "east", 2) ; join(2, "east", 3) ; join(3, "north", 4) ; join(5, "south", 1)
  if not opt.open then join(4, "west", 5) else at[4] = { 14, 1 } end
  if opt.open then at[5] = { 0, 1 } end
  join(2, "north", 6) ; join(6, "east", 7) ; join(7, "north", 8) ; join(9, "south", 6)
  if not opt.passage then join(8, "west", 9) end
  join(9, "north", 10) ; join(10, "east", 11) ; join(11, "south", 12) ; join(12, "west", 13)
  join(13, "north", 14) ; join(14, "east", 10)
  if opt.tower then at[15] = { 3, 5 } ; adj[15] = {} ; join(13, "south", 15) end
  return at, adj
end
local function pairs_of(adj)
  local t = {}
  for u, ex in pairs(adj) do for _, v in pairs(ex) do if u < v then t[#t + 1] = { u = u, v = v } end end end
  return t
end
local function text(at)
  local t = {}
  for r = 1, 15 do if at[r] then t[#t + 1] = at[r][1] .. "," .. at[r][2] end end
  return table.concat(t, " ")
end

local at, adj = build({})
check("the wall crosses the way out once", select(4, elro.count_defects(at, at, pairs_of(adj))) == 1)
check("one wall moved", elro.keep_inside(at, adj) == 1)
check("the wall is between the gate and the yard", at[12][2] == 1 and at[13][2] == 1, at[12][2])
check("the gate and the ring stay", at[6][2] == 2 and at[2][2] == 0 and at[4][1] == 14)
check("empty rows are closed, the one in the yard too", at[9][2] == 3 and at[10][2] == 4 and at[14][2] == 4, at[9][2] .. " " .. at[10][2])
check("still one crossing and nothing worse", elro.count_defects(at, at, pairs_of(adj)) == 1)
check("a second time does nothing", elro.keep_inside(at, adj) == 0)

at, adj = build({})
at[2], at[1], at[3] = { 6, 1 }, { 0, 1 }, { 14, 1 }
check("no free row at the gate: one is made", elro.keep_inside(at, adj) == 1 and at[13][2] > at[2][2] and at[13][2] < at[6][2],
  at[2][2] .. " " .. at[13][2] .. " " .. at[6][2])

at, adj = build({ wide = 11 })
check("a yard wider than the house: the walls make room", elro.keep_inside(at, adj) == 1 and at[12][1] > at[7][1] and at[11][1] == at[12][1],
  at[7][1] .. " " .. at[12][1])
check("the ring still goes round", at[3][1] > at[12][1] and at[4][1] == at[3][1])

for what, opt in pairs({ ["no ring round it"] = { open = true }, ["a passage, not a yard"] = { passage = true },
    ["a room hanging on the wall"] = { tower = true } }) do
  at, adj = build(opt)
  local was = text(at)
  check(what .. ": left alone", elro.keep_inside(at, adj) == 0 and text(at) == was)
end

-- the house has a hall between two stairs, with a balcony (25) on its yard side, and a row of
-- rooms (21-23) at the way out, which now lies between the balcony and the yard
local function hall(opt)
  local at, adj = build({})
  for r, y in pairs({ [4] = 26, [5] = 26 }) do at[r][2] = y end
  at[10], at[11], at[14] = { 6, 16 }, { 9, 16 }, { 3, 16 }
  at[12], at[13] = { 9, 1 }, { 3, 1 }
  local function join(a, d, b) adj[a][d] = b ; adj[b] = adj[b] or {} ; adj[b][BACK[d]] = a end
  at[20], at[21], at[22], at[23] = { 6, 7 }, { 5, 7 }, { 4, 7 }, { 7, 7 }
  at[26], at[27], at[28], at[29], at[25] = { 5, 14 }, { 5, 12 }, { 7, 12 }, { 7, 14 }, { 5, 11 }
  at[24] = { 6, 14 }
  join(9, "north", 20) ; join(20, "west", 21) ; join(21, "west", 22) ; join(20, "east", 23)
  join(20, "north", 24) ; join(24, "north", 10)
  join(24, "west", 26) ; join(26, "south", 27) ; join(27, "east", 28) ; join(28, "north", 29) ; join(29, "west", 24)
  if not opt.plain then join(27, "south", 25) else at[25] = nil end
  return at, adj
end
at, adj = hall({})
check("a hall with a balcony stays where no hint names the area", elro.keep_inside(at, adj) == 0)
listed = true
local n0 = elro.count_defects(at, at, pairs_of(adj))
check("a hall with a balcony moves past the rooms at the way out", elro.keep_inside(at, adj) == 1, at[25][2])
check("the balcony is next to the yard", at[25][2] > at[9][2] and at[25][2] < at[20][2] and at[27][2] < at[20][2],
  at[9][2] .. " " .. at[25][2] .. " " .. at[20][2])
check("the stairs pass outside those rooms", at[27][1] < at[22][1] and at[28][1] > at[23][1])
check("no more defects than before", elro.count_defects(at, at, pairs_of(adj)) <= n0)
at, adj = hall({ plain = true })
check("a hall without one stays", elro.keep_inside(at, adj) == 0)

at, adj = build({})
elro.keepInside = false
local was = text(at)
check("switched off", elro.keep_inside(at, adj) == 0 and text(at) == was)

print(fails == 0 and "all passed" or fails .. " FAILED")
os.exit(fails == 0 and 0 or 1)
