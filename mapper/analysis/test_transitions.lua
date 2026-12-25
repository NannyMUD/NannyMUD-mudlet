-- Offline checks for lua/transitions.lua: where the area boxes go
local fails = 0
local function check(name, ok, detail)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. name .. (detail and (" " .. tostring(detail)) or ""))
end

local rooms, drawn = {}, {}
local function room(id, area, x, y, exits, special)
  rooms[id] = { a = area, x = x, y = y, ex = exits or {}, sp = special or {} }
end
function getAreaTable() return { here = 1, alpha = 2, beta = 3, ["beta: hall"] = 4, gamma = 5 } end
function getAreaRooms(a)
  local t = {}
  for id, r in pairs(rooms) do if r.a == a then t[#t + 1] = id end end
  return t
end
function getRoomCoordinates(id) return rooms[id].x, rooms[id].y, 0 end
function getRoomExits(id) return rooms[id].ex end
function getRoomArea(id) return rooms[id].a end
function getRoomName(id) return "the room " .. id end
function roomExists(id) return rooms[id] ~= nil end
function addMapMenu() end
function addMapEvent() end
function removeMapMenu() end
local areas, title, hub = { "here", "alpha", "beta", "beta: hall", "gamma" }, {}, nil
elro = {
  flags = { on = function() return true end },
  mapdraw = { native = function() return true end, sweep = function() end, remove = function() end,
    add = function(_, _, d) drawn[#drawn + 1] = d end },
  can_merge = function() return false end,
  special_list = function(id)
    local o = {}
    for _, to in ipairs(rooms[id].sp) do o[#o + 1] = { to = to } end
    return o
  end,
  area_title = function(a) return title[a] or areas[a] end,
  areaName = function(a) return areas[a] end,
  canvas_base = function(n) return (n:gsub(": .*", "")) end,
  is_hub = function(a) return a == hub end,
  real_area = function(id) return rooms[id].real or areas[rooms[id].a] end,
  area_label = function(id) return ({ "here", "alpha", "beta", "beta", "gamma" })[rooms[id].a] end,
}
dofile("lua/transitions.lua")
local T = elro.transitions

local function layout()
  drawn, T.laid = {}, {}
  T.layout(1)
  local boxes, lines = {}, 0
  for _, d in ipairs(drawn) do
    for _, s in ipairs(d.shapes) do
      local p = s.points
      if s.closed then boxes[#boxes + 1] = { l = p[1], b = p[2], r = p[3], t = p[6], text = s.text, tip = d.tooltip }
      else lines = lines + 1 end
    end
  end
  return boxes, lines
end

-- a room of portals on a street, with a road passing two cells away
room(1, 1, 0, 0, { east = 2 }, { 10, 20, 30 })
room(2, 1, 1, 0, { west = 1 })
room(3, 1, -2, 5, { south = 4 })
room(4, 1, -2, -5, { north = 3 })
room(10, 2, 0, 0, { north = 40 })
room(20, 3, 0, 0)
room(30, 4, 0, 0)
room(40, 5, 0, 0)
local boxes, lines = layout()
check("three portals, three rows, nothing behind them", #boxes == 3, #boxes)
check("one line for the list", lines == 1, lines)
check("rows are one column", #boxes == 3 and boxes[1].l == boxes[2].l and boxes[2].l == boxes[3].l and boxes[1].b > boxes[2].t)
check("maps of one area are told apart by the room", boxes[2].text == "beta: room 20" and boxes[3].text == "beta: room 30", boxes[2].text)
check("the tooltip has the whole room name", boxes[1].tip:find("the room 10", 1, true) ~= nil)
local clear = true
for _, b in ipairs(boxes) do clear = clear and (b.l > -2 or b.r < -2) end
check("the list keeps off the road", clear)

-- two ways out of a room are ordinary boxes, with what lies behind them
rooms[1].sp = { 10, 20 }
boxes = layout()
local text = {}
for _, b in ipairs(boxes) do text[b.text] = true end
check("two portals: boxes of their own, and the area behind", #boxes == 3 and text.alpha and text.beta and text.gamma, #boxes)

-- a name on the map already is not said again behind another box
rooms[40].a = 4
boxes = layout()
check("no second box of the same name", #boxes == 2, #boxes)

-- a hub is a way back: its own box with nothing behind it
rooms[40].a = 5
hub = "alpha"
boxes = layout()
check("nothing behind a hub", #boxes == 2, #boxes)

-- on a hub's own map the tooltip says what is behind a box
hub = "here"
boxes = layout()
local behind
for _, b in ipairs(boxes) do if b.text == "alpha" then behind = b.tip:find("Behind it: gamma", 1, true) end end
check("on a hub's map only the tooltip says what is behind", #boxes == 2 and behind, #boxes)
hub = nil

-- areas merged onto a map are named on its box, small ones only in the tooltip
for i = 1, 6 do room(100 + i, 2, i, 3) rooms[100 + i].real = "delta" end
room(110, 2, 0, 9) rooms[110].real = "speck"
boxes = layout()
local rows, tip = {}, ""
for _, b in ipairs(boxes) do rows[b.text or ""] = true if b.tip:find("^alpha") then tip = b.tip end end
check("a merged area is a row on the box", rows.alpha and rows.delta and not rows.speck)
check("the tooltip has the small one too", tip:find("Also on that map: delta, speck", 1, true) ~= nil, tip)
-- the heading is the map's main area though the way in leads to another, which comes first in the list
rooms[10].real = "speck"
boxes = layout()
local order = {}
for _, b in ipairs(boxes) do if b.tip:find("^alpha") and b.text then order[#order + 1] = b.text end end
check("the main area heads the box, the one entered is next", table.concat(order, ",") == "alpha,speck,delta", table.concat(order, ","))
rooms[10].real = nil
title[2] = "Island"
boxes = layout()
rows = {}
for _, b in ipairs(boxes) do rows[b.text or ""] = true end
check("a map the player named shows no rows", not rows.delta)
title[2] = nil

-- boxes keep off names on the map
elro.regions = { names = { a = { { aid = 1, z = 0, x0 = -3, x1 = 3, y = 1 }, { aid = 1, z = 0, x0 = -3, x1 = 3, y = -1 } } } }
boxes = layout()
local off = true
for _, b in ipairs(boxes) do
  for _, y in ipairs({ 1, -1 }) do
    if b.l < 3 and b.r > -3 and b.b < y + 0.25 and b.t > y - 0.25 then off = false end
  end
end
check("boxes keep off names", off)
elro.regions = nil

-- a map not touched by a relayout keeps its boxes, unless what they say has changed
rooms, title, hub = {}, {}, nil
room(1, 1, 0, 0, { east = 10 })
room(10, 2, 0, 0, { west = 1 })
layout()
drawn, T.check[1] = {}, true
T.recheck(1)
check("nothing changed behind a box: kept", #drawn == 0 and T.laid[1] == 1, #drawn)
room(11, 2, 1, 0, { east = 40 })
room(40, 5, 0, 0)
T.recheck(1)
check("not looked at again until the next relayout", #drawn == 0, #drawn)
T.check[1] = true
T.recheck(1)
check("a new area behind it: laid again", #drawn == 2, #drawn)

-- the placeholder for unexplored exits is no area
elro.FRONTIER_ROOM = 99
room(99, 5, 0, 0)
room(1, 1, 0, 0, { east = 99 })
check("no box for unexplored exits", #layout() == 0)

-- a full map of boxes goes on in slices, and a map dropped meanwhile gets no more
rooms = {}
for i = 1, 6 do
  room(i, 1, i * 8, 0, { north = 100 + i })
  room(100 + i, 2, 0, i)
end
local clock, now, later = os.clock, 0, {}
os.clock = function() now = now + 0.02 return now end
tempTimer = function(_, f) later[#later + 1] = f end
function updateMap() end
layout()
check("some boxes at once, the rest later", #drawn > 0 and #drawn < 6 and #later == 1, #drawn)
while #later > 0 do table.remove(later)() end
check("all of them in the end", #drawn == 6 and T.queue[1] == nil, #drawn)
layout()
local had = #drawn
T.drop(1)
while #later > 0 do table.remove(later)() end
check("none after the map is dropped", #drawn == had, #drawn)
os.clock = clock

print(fails == 0 and "all transition checks pass" or (fails .. " transition checks FAILED"))
os.exit(fails == 0 and 0 or 1)
