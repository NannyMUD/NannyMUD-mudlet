-- Rooms with the game's own coordinates: walked in as Room.Info messages that name no source room or
-- command, then laid out. Run: luajit analysis/test_coords.lua
dofile("analysis/engine_load.lua")
cecho = function() end
elro.autoflush = false

local fails, checks = 0, 0
local function ok(cond, what, detail)
  checks = checks + 1
  if not cond then fails = fails + 1 end
  print((cond and "ok   " or "FAIL ") .. what .. (not cond and detail and (" " .. tostring(detail)) or ""))
end

local world
local function go(id)
  local r = world[id]
  gmcp = { Room = { Info = { num = id, name = "room " .. id, area = r.area or "town", exits = r.ex, coords = r.at } } }
  elro.gmcp_room()
end
local function start(w)
  reset_map()
  elro.cs_reset()
  elro.current, elro._lastWays, elro.declWait, elro.dirty = nil, nil, {}, {}
  elro.smap, elro.sentQ, elro.merge = {}, {}, {}
  world = w
end
local function lay(id)
  local coord = elro.compose_spqr(getRoomArea(id), 1)
  local seen, clash = {}, nil
  for r, p in pairs(coord) do
    local k = p[1] .. "," .. p[2]
    if seen[k] then clash = r .. " on " .. seen[k] end
    seen[k] = r
  end
  return coord, clash
end
local function off(c, a, b) return (c[b][1] - c[a][1]) .. "," .. (c[b][2] - c[a][2]) end

ok(elro.given_parse("45,5,4,3")[3] == 3, "the fourth number is the floor")
ok(elro.given_parse("45,-5,4,3,2")[4] == "45:2", "a building has its own coordinates")
ok(elro.given_parse("45") == nil and elro.given_parse(nil) == nil, "anything else is no coordinates")

-- 1-2-3 east with a gap of three between 2 and 3; 4-5 upstairs from 2, over 2 and 3's gap
start({
  [1] = { ex = { e = 2 }, at = "9,0,0,0" },
  [2] = { ex = { w = 1, e = 3, u = 4 }, at = "9,1,0,0" },
  [3] = { ex = { w = 2 }, at = "9,4,0,0" },
  [4] = { ex = { d = 2, e = 5 }, at = "9,1,0,1" },
  [5] = { ex = { w = 4 }, at = "9,2,0,1" },
})
for _, id in ipairs({ 1, 2, 4, 5, 4, 2, 3 }) do go(id) end
ok(getRoomExits(1).east == 2 and getRoomExits(2).up == 4, "moves are found from the last room's exits")
ok(getRoomUserData(1, "assumed_east") ~= "1", "a walked exit counts as seen")
ok(getRoomUserData(3, "given") == "4,0,0,9:0", "the coordinates are kept as sent", getRoomUserData(3, "given"))
local c, clash = lay(1)
ok(off(c, 1, 2) == "1,0" and off(c, 2, 3) == "3,0", "a floor has the game's coordinates, gaps too", off(c, 2, 3))
ok(off(c, 4, 5) == "1,0", "so does the floor above")
ok(c[4][2] > c[2][2] and not clash, "which stands beside its stairs", off(c, 2, 4))

-- a jump
start({
  [1] = { ex = { e = 2 }, at = "9,0,0,0" }, [2] = { ex = { w = 1 }, at = "9,1,0,0" },
  [7] = { ex = { n = 8 }, at = "9,9,9,0" }, [8] = { ex = { s = 7 }, at = "9,9,10,0" },
})
for _, id in ipairs({ 1, 2, 7, 8 }) do go(id) end
ok(next(getRoomExits(2)) and not getRoomExits(2).east, "a jump makes no exit")
c, clash = lay(1)
if getRoomArea(7) == getRoomArea(1) then
  ok(off(c, 1, 7) == "9,9" and not clash, "parts not joined yet keep their places", off(c, 1, 7))
else
  ok(true, "parts not joined yet are on two maps")
end

-- 3 has 1's spot, with 4 beyond it; 5 has no coordinates; 6 is in another area's numbering
start({
  [1] = { ex = { e = 2 }, at = "9,0,0,0" },
  [2] = { ex = { w = 1, n = 3, s = 5, e = 6 }, at = "9,1,0,0" },
  [3] = { ex = { s = 2, e = 4 }, at = "9,0,0,0" },
  [4] = { ex = { w = 3 }, at = "9,1,0,0" },
  [5] = { ex = { n = 2 } },
  [6] = { ex = { w = 2, e = 7 }, at = "12,40,40,0" },
  [7] = { ex = { w = 6 }, at = "12,41,40,0" },
})
for _, id in ipairs({ 1, 2, 3, 4, 3, 2, 6, 7, 6, 2, 5, 2 }) do go(id) end
c, clash = lay(1)
ok(not clash, "no two rooms on one spot", clash)
ok(off(c, 2, 3) == "0,1" and off(c, 3, 4) == "1,0", "a room on a taken spot goes beside its exit with those beyond", off(c, 2, 3))
ok(c[5] and off(c, 2, 5) == "0,-1", "a room without coordinates goes beside its exit", c[5] and off(c, 2, 5))
ok(off(c, 2, 6) == "1,0" and off(c, 6, 7) == "1,0", "another numbering joins at the exit between them", off(c, 2, 6))

-- a tower over the middle of a full square: no room at its stair
local w = {}
for x = 0, 6 do for y = 0, 6 do
  local id = 100 + x * 10 + y
  w[id] = { at = "9," .. x .. "," .. y .. ",0", ex = { e = x < 6 and id + 10 or nil, w = x > 0 and id - 10 or nil,
    n = y < 6 and id + 1 or nil, s = y > 0 and id - 1 or nil } }
end end
w[133].ex.u = 200
w[200] = { at = "9,3,3,1", ex = { d = 133, e = 201 } } ; w[201] = { at = "9,4,3,1", ex = { w = 200 } }
start(w)
for x = 0, 6 do for y = 0, 6 do go(100 + x * 10 + (x % 2 == 0 and y or 6 - y)) end end
go(133) go(200) go(201)
c, clash = lay(133)
ok(c[200] and not clash and elro._vertZ[200] == 0 and off(c, 200, 201) == "1,0", "a floor with no room at its stair goes beside the square")

-- the message NannyMUD sends is read as before
start({ [1] = { ex = { "north" } } })
go(1)
gmcp = { Room = { Info = { num = 2, name = "b", area = "town", exits = { "south" }, from = 1, cmd = "north" } } }
elro.gmcp_room()
ok(getRoomExits(1).north == 2 and getRoomUserData(2, "given") == "", "a named move without coordinates is as before")

print(string.format("coords: %d checks, %d failures", checks, fails))
os.exit(fails == 0 and 0 or 1)
