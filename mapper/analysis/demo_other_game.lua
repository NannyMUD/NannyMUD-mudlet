-- A made-up town walked as another game's room messages, to see the map it gives. For an empty
-- offline profile: lua dofile("<this file>"). It does nothing on NannyMUD or on a map with rooms.
if elro.nanny() then cecho("\n<red>This is a NannyMUD profile: use a new, empty one.\n<reset>") return end
if next(getRooms() or {}) then cecho("\n<red>This profile's map has rooms: use a new, empty one.\n<reset>") return end

local W = {}
local BACK = { n = "s", e = "w", u = "d", d = "u" }
local function link(a, b, d) W[a].ex[d] = b ; W[b].ex[BACK[d]] = a end
local function grid(first, area, frame, x0, y0, z, w, h, skip)
  local function id(i, j) return first + j * w + i end
  for j = 0, h - 1 do for i = 0, w - 1 do
    if not (skip and skip(i, j)) then W[id(i, j)] = { area = area, frame = frame, x = x0 + i, y = y0 + j, z = z, ex = {} } end
  end end
  for j = 0, h - 1 do for i = 0, w - 1 do
    if W[id(i, j)] then
      if i < w - 1 and W[id(i + 1, j)] then link(id(i, j), id(i + 1, j), "e") end
      if j < h - 1 and W[id(i, j + 1)] then link(id(i, j), id(i, j + 1), "n") end
    end
  end end
end
grid(100, "The Town", 5, 0, 0, 0, 7, 5, function(i, j) return i % 2 == 1 and j % 2 == 1 end)
grid(200, "The Town", 5, 2, 2, 1, 3, 3)
grid(300, "The Town", 5, 3, 3, 2, 2, 2)
grid(400, "The Town", 5, 0, 0, -1, 4, 1)
grid(500, "The Wood", 9, 50, 50, 0, 5, 4, function(i, j) return i % 2 == 1 and j % 2 == 0 end)
link(118, 202, "u")
link(204, 300, "u")
link(100, 400, "d")
link(120, 505, "e")

local path, seen = {}, {}
local function walk(id)
  seen[id] = true
  path[#path + 1] = id
  local ds = {}
  for d in pairs(W[id].ex) do ds[#ds + 1] = d end
  table.sort(ds)
  for _, d in ipairs(ds) do
    local to = W[id].ex[d]
    if not seen[to] then walk(to) path[#path + 1] = id end
  end
end
walk(100)

gmcp = gmcp or {}
local function step(i)
  local id = path[i]
  if not id then cecho("\n<green>Walked. Try 'mapborders on', 'mapfloors on', and 'mapmerge The Wood' then 'maprelayout'.\n<reset>") return end
  local r = W[id]
  gmcp.Room = { Info = { num = id, name = r.area .. " " .. id, area = r.area, environment = "Road", exits = r.ex,
    coords = string.format("%d,%d,%d,%d", r.frame, r.x, r.y, r.z) } }
  raiseEvent("gmcp.Room.Info")
  tempTimer(0.1, function() step(i + 1) end)
end
step(1)
