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
    exits[l[1]][l[3] or "to" .. l[2]] = l[2]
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

local long = region({ { 0, 0 }, { 12, 0 } }, { { 1, 2, "east" } })
check("a long exit has the backdrop along it", #long == 1 and corners(long[1]) == 4, tostring(#long))
local slope = region({ { 0, 0 }, { 9, 9 } }, { { 1, 2, "northeast" } })
check("...a diagonal one too", #slope == 1, tostring(#slope))
local slant = R.cells((function() rooms, exits = { { 0, 0 }, { 4, 9 } }, { { northeast = 2 } } return { 1, 2 } end)())
local off = 0
for _, c in pairs(slant) do off = math.max(off, math.abs(c[1] - c[2] * 4 / 9)) end
check("...and a slanted one has it under the line", #R.loops(slant) == 1 and off <= 1.5, tostring(off))
local wrong = region({ { 0, 0 }, { 12, 0 } }, { { 1, 2, "north" } })
check("an exit to a room that does not lie that way joins nothing", #wrong == 2, tostring(#wrong))
local stairs = region({ { 0, 0 }, { 0, 12 } }, { { 1, 2, "up" } })
check("nor do long stairs", #stairs == 2, tostring(#stairs))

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

-- colours: strips of cells side by side, each area { name, column, rooms }
local saved = {}
function elro.kv_load(k) local t = {} for a, i in pairs(saved[k] or {}) do t[a] = tostring(i) end return t end
function elro.kv_save(k, t) saved[k] = {} for a, i in pairs(t) do saved[k][a] = i end end
local function colours(areas)
  local names, groups, cells = {}, {}, {}
  for _, s in ipairs(areas) do
    names[#names + 1], groups[s[1]], cells[s[1]] = s[1], {}, { [0] = {} }
    for i = 1, s[3] do groups[s[1]][i] = i end
    cells[s[1]][0][s[2] .. "," .. 0] = { s[2], 0 }
  end
  table.sort(names)
  local out = {}
  for a, c in pairs(R.pick_colors(names, groups, cells)) do
    for i, p in ipairs(R.PALETTE) do if p == c then out[a] = i end end
  end
  return out
end
local c1 = colours({ { "dale", 0, 9 }, { "elm", 1, 5 }, { "fen", 5, 3 } })
check("touching areas differ in colour", c1.dale ~= c1.elm)
local c2 = colours({ { "ash", 2, 4 }, { "birch", 9, 4 }, { "dale", 0, 9 }, { "elm", 1, 5 }, { "fen", 5, 3 } })
check("new areas leave the others' colours alone", c2.dale == c1.dale and c2.elm == c1.elm and c2.fen == c1.fen)
check("a new area differs from the one it touches", c2.ash ~= c2.elm)
R.forget()
local c3 = colours({ { "dale", 0, 9 }, { "elm", 1, 5 }, { "fen", 5, 3 } })
check("...also after a restart, and with an area gone", c3.dale == c1.dale and c3.elm == c1.elm and c3.fen == c1.fen)
saved["elro.areaColors"] = { dale = 2, elm = 2 }
R.forget()
local c4 = colours({ { "dale", 0, 5 }, { "elm", 1, 9 } })
check("two alike that come to touch: the smaller changes", c4.elm == 2 and c4.dale ~= 2)
local c5 = colours({ { "dale", 0, 5 }, { "elm", 4, 9 } })
check("...and keeps its new colour", c5.elm == 2 and c5.dale == c4.dale)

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
