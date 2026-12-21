-- Regions: a soft backdrop under a set of rooms that follows their outline, drawn with map overlays.
elro = elro or {}
local R = elro.regions or {}
elro.regions = R

R.RADIUS = 0.35     -- corners rounded this much, in room units
R.BRIDGE = 3        -- rooms in the set this close along an exit are joined by the cells between

local function key(x, y) return x .. "," .. y end

-- the cells of the rooms on one level, the cells along exits between them, and any holes filled
function R.cells(rooms, bridge)
  bridge = bridge or R.BRIDGE
  local set, inSet = {}, {}
  for _, id in ipairs(rooms) do inSet[id] = true end
  -- each cell says what is in it: a room, an exit line, or nothing (a filled hole)
  local rank = { room = 3, way = 2, fill = 1 }
  local function add(x, y, kind)
    local k, c = key(x, y), set[key(x, y)]
    if not c or rank[kind] > rank[c[3]] then set[k] = { x, y, kind } end
  end
  for _, id in ipairs(rooms) do
    local x, y = getRoomCoordinates(id)
    add(x, y, "room")
    for _, to in pairs(getRoomExits(id) or {}) do
      if inSet[to] then
        local tx, ty = getRoomCoordinates(to)
        local dx, dy = tx - x, ty - y
        if math.max(math.abs(dx), math.abs(dy)) <= bridge then
          -- one step at a time, across before up, so diagonal neighbours share an edge
          local cx, cy = x, y
          while cx ~= tx or cy ~= ty do
            if cx ~= tx then cx = cx + (tx > cx and 1 or -1) add(cx, cy, "way") end
            if cy ~= ty then cy = cy + (ty > cy and 1 or -1) add(cx, cy, "way") end
          end
        end
      end
    end
  end
  -- holes: whatever the outside cannot reach becomes part of the region
  local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
  for _, c in pairs(set) do
    x0, y0, x1, y1 = math.min(x0, c[1]), math.min(y0, c[2]), math.max(x1, c[1]), math.max(y1, c[2])
  end
  if x0 == math.huge then return set end
  x0, y0, x1, y1 = x0 - 1, y0 - 1, x1 + 1, y1 + 1
  local out, stack = { [key(x0, y0)] = true }, { { x0, y0 } }
  while #stack > 0 do
    local c = table.remove(stack)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
      local nx, ny = c[1] + d[1], c[2] + d[2]
      local k = key(nx, ny)
      if nx >= x0 and nx <= x1 and ny >= y0 and ny <= y1 and not out[k] and not set[k] then
        out[k] = true
        stack[#stack + 1] = { nx, ny }
      end
    end
  end
  for x = x0, x1 do
    for y = y0, y1 do
      if not out[key(x, y)] then add(x, y, "fill") end
    end
  end
  return set
end

-- the outline of a set of cells: one loop of corner points per separate piece, counterclockwise
function R.loops(set)
  local from = {}
  local function edge(ax, ay, bx, by)
    local k = key(ax, ay)
    from[k] = from[k] or {}
    table.insert(from[k], { ax, ay, bx, by })
  end
  for _, c in pairs(set) do
    local x, y = c[1], c[2]
    local l, r, b, t = x - 0.5, x + 0.5, y - 0.5, y + 0.5
    if not set[key(x, y - 1)] then edge(l, b, r, b) end
    if not set[key(x + 1, y)] then edge(r, b, r, t) end
    if not set[key(x, y + 1)] then edge(r, t, l, t) end
    if not set[key(x - 1, y)] then edge(l, t, l, b) end
  end
  -- where two pieces touch at a corner, turn left so each keeps its own loop
  local function pick(list, dx, dy)
    local best, bestScore
    for i, e in ipairs(list) do
      local ex, ey = e[3] - e[1], e[4] - e[2]
      local cross, dot = dx * ey - dy * ex, dx * ex + dy * ey
      local score = cross > 0 and 3 or (dot > 0 and 2 or 1)
      if not bestScore or score > bestScore then best, bestScore = i, score end
    end
    return table.remove(list, best)
  end
  local loops = {}
  -- start from the lowest, leftmost corner left so the order does not depend on table order
  local starts = {}
  for k in pairs(from) do starts[#starts + 1] = k end
  table.sort(starts)
  for _, sk in ipairs(starts) do
    while from[sk] and #from[sk] > 0 do
      local e = table.remove(from[sk], 1)
      local pts = { e[1], e[2] }
      local dx, dy = e[3] - e[1], e[4] - e[2]
      local cx, cy = e[3], e[4]
      while key(cx, cy) ~= sk do
        local list = from[key(cx, cy)]
        if not list or #list == 0 then break end
        local n = pick(list, dx, dy)
        local ndx, ndy = n[3] - n[1], n[4] - n[2]
        -- a corner only where the direction changes
        if ndx ~= dx or ndy ~= dy then pts[#pts + 1] = cx pts[#pts + 1] = cy end
        dx, dy, cx, cy = ndx, ndy, n[3], n[4]
      end
      if #pts >= 6 then loops[#loops + 1] = pts end
    end
  end
  return loops
end

R.CHAR = 0.25      -- room units a label letter needs at full size

-- where a label fits: the longest run of empty cells in a row, nearest the middle, else just below
function R.label_spot(set, text)
  local need = #text * R.CHAR + 0.3
  local sx, sy, n, ymin = 0, 0, 0, math.huge
  local rows = {}
  for _, c in pairs(set) do
    if c[3] == "room" then sx, sy, n = sx + c[1], sy + c[2], n + 1 end
    ymin = math.min(ymin, c[2])
    if c[3] == "fill" then
      rows[c[2]] = rows[c[2]] or {}
      table.insert(rows[c[2]], c[1])
    end
  end
  if n == 0 then return nil end
  local mx, my = sx / n, sy / n
  local best
  for y, xs in pairs(rows) do
    table.sort(xs)
    local i = 1
    while i <= #xs do
      local j = i
      while j < #xs and xs[j + 1] == xs[j] + 1 do j = j + 1 end
      local w = xs[j] - xs[i] + 1
      local cx = (xs[i] + xs[j]) / 2
      local score = math.min(w, need) * 10 - math.sqrt((cx - mx) ^ 2 + (y - my) ^ 2)
      if w >= 2 and w >= need * 0.6 and (not best or score > best.score) then
        best = { x = cx, y = y, w = math.min(w, need), score = score }
      end
      i = j + 1
    end
  end
  if best then return best.x, best.y, best.w end
  return mx, ymin - 1, need
end

-- R.draw(name, rooms, { fill = {r,g,b,a}, color = {r,g,b,a}, label = text, bridge = n }): one overlay per area and level
function R.draw(name, rooms, opts)
  opts = opts or {}
  R.drawn = R.drawn or {}
  R.clear(name)
  local byLevel = {}
  for _, id in ipairs(rooms) do
    if roomExists(id) then
      local _, _, z = getRoomCoordinates(id)
      local k = getRoomArea(id) .. ":" .. z
      byLevel[k] = byLevel[k] or { aid = getRoomArea(id), z = z, rooms = {} }
      table.insert(byLevel[k].rooms, id)
    end
  end
  local made = {}
  for k, lv in pairs(byLevel) do
    local shapes = {}
    local color = opts.color or { 90, 150, 220, 140 }
    local set = R.cells(lv.rooms, opts.bridge)
    for _, pts in ipairs(R.loops(set)) do
      shapes[#shapes + 1] = { points = pts, closed = true, under = true, radius = R.RADIUS,
        fill = opts.fill or { 90, 150, 220, 45 }, color = color, width = 0.06 }
    end
    local text = opts.label or name
    local lx, ly, lw = R.label_spot(set, text)
    if lx and text ~= "" then
      local h = 0.35
      shapes[#shapes + 1] = { closed = true, under = true, width = 0, text = text,
        points = { lx - lw / 2, ly - h, lx + lw / 2, ly - h, lx + lw / 2, ly + h, lx - lw / 2, ly + h },
        textColor = { color[1], color[2], color[3], 235 } }
    end
    local id = "region:" .. name .. ":" .. lv.z
    addMapOverlay(lv.aid, id, { z = lv.z, tooltip = opts.label or name, shapes = shapes })
    made[#made + 1] = { aid = lv.aid, id = id }
  end
  R.drawn[name] = made
  return made
end

function R.clear(name)
  for _, o in ipairs((R.drawn or {})[name] or {}) do removeMapOverlay(o.aid, o.id) end
  if R.drawn then R.drawn[name] = nil end
end

-- the rooms whose own area (not the canvas they are drawn on) is `area`
function R.rooms_of(area)
  local out = {}
  for id in pairs(getRooms() or {}) do
    if elro.real_area and elro.real_area(id) == area then out[#out + 1] = id end
  end
  table.sort(out)
  return out
end

-- ---- mapborders: each area outlined on a map that holds several ----------------

R.PALETTE = {
  { 90, 170, 230 }, { 220, 110, 160 }, { 120, 220, 120 }, { 235, 185, 80 },
  { 170, 130, 230 }, { 90, 210, 200 }, { 230, 130, 90 }, { 200, 200, 120 },
}
R.laid = R.laid or {}   -- [canvas] = how many rooms it had when its outlines were drawn
R.auto = R.auto or {}   -- [canvas] = the region names drawn there

function R.on()
  if R.state == nil then
    local ok, s = pcall(getMapUserData, "elro.borders")
    R.state = ok and s == "on"
  end
  return R.state
end

local function native() return type(addMapOverlay) == "function" end

local function drop(aid)
  for _, name in ipairs(R.auto[aid] or {}) do R.clear(name) end
  R.auto[aid], R.laid[aid] = nil, nil
end

-- outline every area on this canvas but the world, when it holds more than one
function R.show(aid)
  aid = tonumber(aid)
  if not aid or not native() or not R.on() then return end
  -- the world map: areas folded into it are a room or two each, outlined they would only scatter
  if elro.canvas_base and elro.canvas_base(elro.areaName(aid)) == "world" then return end
  local rooms = getAreaRooms(aid) or {}
  local count = 0
  for _ in pairs(rooms) do count = count + 1 end
  if R.laid[aid] == count then return end
  drop(aid)
  R.laid[aid] = count
  local groups, names = {}, {}
  for _, id in pairs(rooms) do
    local a = elro.real_area(id)
    if a then
      if not groups[a] then groups[a] = {} names[#names + 1] = a end
      table.insert(groups[a], id)
    end
  end
  if #names < 2 then return end
  table.sort(names)
  R.auto[aid] = {}
  local n = 0
  for _, a in ipairs(names) do
    if a ~= "world" then
      n = n + 1
      local c = R.PALETTE[(n - 1) % #R.PALETTE + 1]
      local name = "auto:" .. aid .. ":" .. a
      R.draw(name, groups[a], { label = a, fill = { c[1], c[2], c[3], 50 }, color = { c[1], c[2], c[3], 170 } })
      table.insert(R.auto[aid], name)
    end
  end
end

-- after a relayout or the switch: the canvases on screen and under the player drawn again
function R.refresh()
  for aid in pairs(R.auto) do drop(aid) end
  R.laid = {}
  if not native() or not R.on() then return end
  local here = elro.here and elro.here()
  if here and roomExists(here) then R.show(getRoomArea(here)) end
  local shown = elro.transitions and elro.transitions.shown
  if shown then R.show(shown) end
end

function elro.cmd_borders(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    cecho(string.format("\n<green>[elro]: area borders %s. 'mapborders %s' to change it.\n<reset>",
      R.on() and "on" or "off", R.on() and "off" or "on"))
    if not native() then cecho("<grey>  This Mudlet cannot draw them: it needs one with map overlays.<reset>\n") end
    return
  end
  R.state = arg == "on"
  pcall(setMapUserData, "elro.borders", arg)
  R.refresh()
  if type(saveMap) == "function" then pcall(saveMap) end
  cecho(R.state and "\n<green>[elro]: area borders ON: on a map that holds several areas, each is outlined and named.\n<reset>"
    or "\n<green>[elro]: area borders off.\n<reset>")
end

if type(registerAnonymousEventHandler) == "function" then
  if R.handler then killAnonymousEventHandler(R.handler) end
  R.handler = registerAnonymousEventHandler("sysMapAreaChanged", function(_, aid) R.show(aid) end)
end
