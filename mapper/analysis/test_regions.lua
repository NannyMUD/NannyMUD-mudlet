-- Offline checks for lua/regions.lua: outlines of known cell sets, and holes filled
package.path = "lua/?.lua;" .. package.path
local rooms, exits = {}, {}
function getRoomCoordinates(id) local r = rooms[id] return r[1], r[2], 0 end
function getRoomExits(id) return exits[id] or {} end
elro = {}
dofile("lua/regions.lua")
local R = elro.regions

local fails = 0
local function check(name, ok, detail)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. name .. (detail and (" " .. detail) or ""))
end

local function region(list, links)
  rooms, exits = {}, {}
  local ids = {}
  for i, p in ipairs(list) do rooms[i] = p ids[#ids + 1] = i end
  for _, l in ipairs(links or {}) do
    exits[l[1]] = exits[l[1]] or {}
    exits[l[1]]["to" .. l[2]] = l[2]
  end
  return R.loops(R.cells(ids))
end

local function corners(loop) return #loop / 2 end

local sq = region({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } })
check("square: one loop", #sq == 1)
check("square: four corners", corners(sq[1]) == 4, tostring(corners(sq[1])))

local L = region({ { 0, 0 }, { 1, 0 }, { 2, 0 }, { 0, 1 }, { 0, 2 } })
check("L: one loop, its inner corner filled in", #L == 1 and corners(L[1]) == 8, #L .. " " .. corners(L[1]))

local diag = region({ { 0, 0 }, { 1, 1 } })
check("corner-touching pieces: two loops", #diag == 2, tostring(#diag))
local joined = region({ { 0, 0 }, { 1, 1 } }, { { 1, 2 } })
check("diagonal exit joins them", #joined == 1, tostring(#joined))

local ring = {}
for x = 0, 2 do for y = 0, 2 do if not (x == 1 and y == 1) then ring[#ring + 1] = { x, y } end end end
local r = region(ring)
check("ring: hole filled, one square loop", #r == 1 and corners(r[1]) == 4, #r .. " " .. corners(r[1]))

local gap = region({ { 0, 0 }, { 2, 0 } }, { { 1, 2 } })
check("rooms two apart along an exit join", #gap == 1 and corners(gap[1]) == 4, #gap .. " " .. corners(gap[1]))
local apart = region({ { 0, 0 }, { 2, 0 } })
check("rooms with one free cell between them join", #apart == 1, tostring(#apart))
local far = region({ { 0, 0 }, { 3, 0 } })
check("rooms further apart without an exit stay apart", #far == 2, tostring(#far))

-- counterclockwise: positive area
local function area(p)
  local s = 0
  for i = 1, #p, 2 do
    local j = i + 2 > #p and 1 or i + 2
    s = s + p[i] * p[j + 1] - p[j] * p[i + 1]
  end
  return s / 2
end
check("L: area 6, counterclockwise", math.abs(area(L[1]) - 6) < 1e-9, tostring(area(L[1])))

-- labels: in the empty middle of a ring of rooms, else below a region with no room for one
local function spot(list, text)
  rooms, exits = {}, {}
  local ids = {}
  for i, p in ipairs(list) do rooms[i] = p ids[#ids + 1] = i end
  return R.label_spot(R.cells(ids), text)
end
local big = {}
for x = 0, 6 do for y = 0, 4 do if x == 0 or x == 6 or y == 0 or y == 4 then big[#big + 1] = { x, y } end end end
local lx, ly, lw = spot(big, "town")
check("label inside a ring", lx == 3 and ly >= 1 and ly <= 3 and lw > 1, lx .. "," .. ly .. " w " .. lw)
lx, ly = spot({ { 0, 0 }, { 1, 0 } }, "raya")
check("label below a region with no space", ly == -1, lx .. "," .. ly)

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
