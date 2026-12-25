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
  area_title = function(a) return a == 1 and "here" or nil end,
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

print(fails == 0 and "all transition checks pass" or (fails .. " transition checks FAILED"))
os.exit(fails == 0 and 0 or 1)
