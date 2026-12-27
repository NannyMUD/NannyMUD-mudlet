-- Floors: a patch under each floor above or below its area's main one, tagged with how far up or down it is.
elro = elro or {}
local F = elro.floors or {}
elro.floors = F

F.UP = { 120, 170, 235 }      -- patch colour of floors above the main one
F.DOWN = { 205, 145, 90 }     -- and below it
F.TAG_MIN = 2                 -- rooms a floor needs to get a tag; the tooltip says it for any

F.laid = F.laid or {}         -- [canvas] = how many rooms it had when its patches were drawn
F.drawn = F.drawn or {}       -- [canvas] = the drawings' names there

local COMPASS = {
  north = true, south = true, east = true, west = true,
  northeast = true, northwest = true, southeast = true, southwest = true,
}
local STEP = { up = 1, down = -1 }
local LEAVE = { out = true, exit = true, leave = true }

function F.on()
  if F.state == nil then
    local ok, s = pcall(getMapUserData, "elro.floors")
    F.state = not (ok and s == "off")
  end
  return F.state and not (elro.guide and elro.guide.env())
end

-- the floors among these rooms: rooms of one area on one map level joined by compass exits. Each is
-- { rooms, area, z, level, main }, level counted along up and down from `main`, the largest storey it is joined to.
-- A storey is an area's floors that compass exits join, by way of other areas too
function F.find(rooms)
  rooms = { unpack(rooms) }
  table.sort(rooms)
  local area, level, near, walk, links = {}, {}, {}, {}, {}
  for _, id in ipairs(rooms) do
    local _, _, z = getRoomCoordinates(id)
    area[id], level[id], near[id], walk[id] = elro.real_area(id) or "", z, {}, {}
  end
  for _, id in ipairs(rooms) do
    for dir, to in pairs(getRoomExits(id) or {}) do
      local flat = COMPASS[dir] and level[to] == level[id]
      if flat then
        table.insert(walk[id], to)
        table.insert(walk[to], id)
      end
      if area[to] == area[id] and to ~= id then
        if flat then
          table.insert(near[id], to)
          table.insert(near[to], id)
        else
          links[#links + 1] = { id, to, STEP[dir] or 0, LEAVE[dir] }
        end
      end
    end
    for _, s in ipairs(elro.special_list and elro.special_list(id) or {}) do
      if area[s.to] == area[id] and s.to ~= id then
        links[#links + 1] = { id, s.to, STEP[elro.cmd_vert and elro.cmd_vert(s.cmd) or ""] or 0, LEAVE[s.cmd:lower()] }
      end
    end
  end
  -- each room's group along these ways, made by new(first room)
  local function groups(ways, new)
    local of = {}
    for _, id in ipairs(rooms) do
      if not of[id] then
        local g, stack = new(id), { id }
        of[id] = g
        while #stack > 0 do
          local r = table.remove(stack)
          table.insert(g.rooms, r)
          for _, n in ipairs(ways[r]) do
            if not of[n] then of[n] = g stack[#stack + 1] = n end
          end
        end
        table.sort(g.rooms)
      end
    end
    return of
  end
  local floors, storeys = {}, {}
  local ground = groups(walk, function() return { rooms = {}, by = {} } end)
  local floor = groups(near, function(id)
    local f = { rooms = {}, area = area[id], z = level[id] }
    floors[#floors + 1] = f
    local by = ground[id].by
    if not by[f.area] then
      by[f.area] = { rooms = {}, links = {} }
      storeys[#storeys + 1] = by[f.area]
    end
    f.storey = by[f.area]
    return f
  end)
  for _, id in ipairs(rooms) do table.insert(floor[id].storey.rooms, id) end
  -- how well a way tells the height: 1 stairs both up and down again, 2 one way only, 3 a doorway,
  -- which has a way 'out', 4 any other, such as a gate or a mirror
  local climbs, doors = {}, {}
  for _, l in ipairs(links) do
    local a, b = floor[l[1]].storey, floor[l[2]].storey
    climbs[a] = climbs[a] or {}
    climbs[a][b] = climbs[a][b] or {}
    climbs[a][b][l[3]] = true
    if l[4] then doors[a], doors[b] = doors[a] or {}, doors[b] or {} doors[a][b], doors[b][a] = true, true end
  end
  for _, l in ipairs(links) do
    local a, b, by = floor[l[1]].storey, floor[l[2]].storey, l[3]
    if a ~= b then
      local back = (climbs[b] or {})[a]
      local rank = by == 0 and ((doors[a] or {})[b] and 3 or 4) or back and back[-by] and 1 or 2
      table.insert(a.links, { b, by, rank })
      table.insert(b.links, { a, -by, rank })
    end
  end
  local function larger(a, b)
    if #a.rooms ~= #b.rooms then return #a.rooms > #b.rooms end
    return a.rooms[1] < b.rooms[1]
  end
  table.sort(floors, larger)
  table.sort(storeys, larger)
  for _, f in ipairs(storeys) do
    table.sort(f.links, function(a, b)
      if a[1] ~= b[1] then return a[1].rooms[1] < b[1].rooms[1] end
      return a[2] < b[2]
    end)
  end
  for _, main in ipairs(storeys) do
    if not main.level then
      main.level, main.main = 0, main
      -- the best way left from any floor reached so far, so a hole down to the street does not put a tower's top there
      local queue, head = { {}, {}, {}, {} }, { 1, 1, 1, 1 }
      local function reach(f)
        for _, l in ipairs(f.links) do table.insert(queue[l[3]], { l[1], f.level + l[2] }) end
      end
      reach(main)
      local rank = 1
      while rank <= 4 do
        local q = queue[rank][head[rank]]
        if not q then rank = rank + 1
        else
          head[rank] = head[rank] + 1
          if not q[1].level then
            q[1].level, q[1].main = q[2], main
            reach(q[1])
            rank = 1
          end
        end
      end
    end
  end
  for _, f in ipairs(floors) do f.level, f.main = f.storey.level, f.storey.main end
  return floors
end

-- a patch's fill and line: blue or brown, or in an area with an outline a shade of its colour,
-- lighter for up and darker for down, more so the further it is; far: the most floors off in its area
function F.paint(level, c, far)
  if not c then
    c = level > 0 and F.UP or F.DOWN
    return { c[1], c[2], c[3], 40 }, { c[1], c[2], c[3], 120 }
  end
  local more = math.min(1, (math.abs(level) - 1) / math.max(3, (far or 1) - 1))
  local function up(v) return math.floor(v + (255 - v) * (0.45 + 0.2 * more)) end
  local light = { up(c[1]), up(c[2]), up(c[3]) }
  if level > 0 then return { light[1], light[2], light[3], math.floor(75 + 85 * more) }, { light[1], light[2], light[3], 190 } end
  return { 0, 0, 0, math.floor(130 + 80 * more) }, { c[1], c[2], c[3], 130 }
end

function F.tag(level)
  return math.abs(level) .. (level > 0 and " up" or " down")
end

local function tick() if elro.draw_tick then elro.draw_tick() end end   -- a round may pause here (core.lua)
local function native() return elro.mapdraw and elro.mapdraw.native() end

function F.drop(aid)
  for _, name in ipairs(F.drawn[aid] or {}) do elro.regions.clear(name) end
  F.drawn[aid], F.laid[aid] = nil, nil
end

-- by level, the cells tags keep off: under area names, and along lines between rooms
local function busy_cells(aid, rooms)
  local busy = {}
  local function mark(lv, x, y)
    busy[lv] = busy[lv] or {}
    busy[lv][math.floor(x + 0.5) .. "," .. math.floor(y + 0.5)] = true
  end
  for _, spots in pairs(elro.regions.names) do
    for _, s in ipairs(spots) do
      if s.aid == aid then
        for x = math.floor(s.x0 + 0.5), math.floor(s.x1 + 0.5) do mark(s.z, x, s.y) end
      end
    end
  end
  elro.regions.line_cells(rooms, mark)
  return busy
end

local function patches(aid, rooms)
  local R = elro.regions
  -- also ones from before a reload
  elro.mapdraw.sweep(aid, "^region:floor:")
  F.drawn[aid] = {}
  -- a new label takes the lowest free number and lies over lower ones: the areas' names come off
  -- first and go back last, over the patches
  local over = {}
  for name, spots in pairs(R.names) do
    for _, s in ipairs(name:match("^auto:") and spots or {}) do
      if s.aid == aid and R.specs[s.id] then over[#over + 1] = s.id end
    end
  end
  table.sort(over)
  for _, id in ipairs(over) do elro.mapdraw.remove(aid, id) end
  local taken, cells = {}, {}
  local function mark(z, k) taken[z] = taken[z] or {} taken[z][k] = true end
  for _, id in ipairs(rooms) do
    local x, y, z = getRoomCoordinates(id)
    mark(z, x .. "," .. y)
  end
  tick()
  local floors, far = F.find(rooms), {}
  tick()
  for i, f in ipairs(floors) do
    if f.level ~= 0 then
      far[f.area] = math.max(far[f.area] or 0, math.abs(f.level))
      -- with borders on, exactly what the area's outline has for it
      cells[i] = (R.floors[aid] or {})[f.rooms[1]] or R.cells(f.rooms, nil, taken[f.z])
      for k in pairs(cells[i]) do mark(f.z, k) end
    end
  end
  tick()
  local busy = busy_cells(aid, rooms)
  for _, f in ipairs(floors) do busy[f.z] = busy[f.z] or {} end
  for i, f in ipairs(floors) do
    if f.level ~= 0 then
      local fill, color = F.paint(f.level, (R.colors[aid] or {})[f.area], far[f.area])
      local name = "floor:" .. aid .. ":" .. i
      R.draw(name, f.rooms, {
        label = F.tag(f.level), untagged = #f.rooms < F.TAG_MIN,
        cells = { [f.z] = cells[i] }, taken = taken, busy = busy,
        fill = fill, color = color,
      })
      table.insert(F.drawn[aid], name)
    end
  end
  for _, id in ipairs(over) do elro.mapdraw.add(aid, id, R.specs[id]) end
end

function F.show(aid)
  aid = tonumber(aid)
  if not aid or not native() or not F.on() then return end
  local rooms = {}
  for _, id in pairs(getAreaRooms(aid) or {}) do rooms[#rooms + 1] = id end
  if F.laid[aid] == #rooms then return end
  local function draw()
    F.drop(aid)
    F.laid[aid] = #rooms
    patches(aid, rooms)
  end
  -- the boxes of the ways out lie over the patches
  if elro.transitions and elro.transitions.over then elro.transitions.over(aid, draw) else draw() end
end

-- another map is loaded, which has its own setting
function F.forget() F.drawn, F.laid, F.state = {}, {}, nil end

function F.clear_all()
  for aid in pairs(F.drawn) do F.drop(aid) end
  F.laid = {}
  if native() then elro.mapdraw.sweep_all("^region:floor:") end
end

function elro.cmd_floors(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    cecho(string.format("\n<green>[elro]: floor patches %s. 'mapfloors %s' to change it.\n<reset>",
      F.on() and "on" or "off", F.on() and "off" or "on"))
    if not native() then cecho("<grey>  This Mudlet cannot draw them: it needs one that can draw on the map.<reset>\n") end
    return
  end
  F.state = arg == "on"
  pcall(setMapUserData, "elro.floors", arg)
  elro.redraw_round()
  if type(saveMap) == "function" then pcall(saveMap) end
  cecho(F.state and "\n<green>[elro]: floor patches ON: floors above the main one lie on blue, floors below it on brown; with area borders, on a lighter or darker shade of the area's colour.\n<reset>"
    or "\n<green>[elro]: floor patches off.\n<reset>")
end

-- a map coming on screen is elro.canvas_show's; lifts the handler an earlier version left in this session
if F.handler then killAnonymousEventHandler(F.handler) F.handler = nil end
