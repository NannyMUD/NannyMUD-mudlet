-- Area transitions: in a Mudlet that can draw on the map (mapdraw.lua), a box at each way out of the
-- area shown for the area it leads to, and smaller boxes for the areas behind that one. All the
-- choices are made here; Mudlet only draws the boxes and reports their clicks.
elro = elro or {}
local T = elro.transitions or {}
elro.transitions = T

T.MAX_CHILDREN = 6
T.CLUSTER = 4.0          -- doors into the same piece this close share one box
T.CELL = 0.95            -- a box is one room cell wide where its name allows
T.ROOM_HALF = 0.4        -- what is drawn of a room, either side of its centre
T.MARGIN = 0.08
T.EXIT_LEG = 0.75        -- a door's line runs this far out along its exit before turning
T.SEARCH = 14
-- what a spot costs, in cells further away: back past the door, over a road or a box's line, and
-- its own line over a room or box, over another line, over a road
T.COST = { back = 3, cover = 2.5, through = 3, cross = 1, road = 0.3 }
T.PORTALS = 3            -- a room with ways of no direction into this many areas gets them as one list
T.ROW, T.ROW_MAX, T.ROW_CHARS = 0.36, 2.4, 22   -- a row's height, width and letters at most
T.MERGED_MIN = 5         -- rooms an area needs on another's map to be named on its box
T.MERGED_ROWS, T.MERGED_ROW = 4, 0.3   -- such names at most, and a row's height
T.items = T.items or {}  -- [area] = { [id] = { area, entry } }
T.laid = T.laid or {}    -- [area] = the signature its boxes were made for
T.sig = T.sig or {}      -- [area] = what its boxes said when they were laid
T.check = T.check or {}  -- [area] = true when an area they name may have changed since
T.sent = T.sent or {}    -- [area] = the drawing ids sent there; other scripts' drawings are left alone
T.queue = T.queue or {}  -- [area] = boxes laid out but not on the map yet, each { id, drawing }
T.SLICE = 0.03           -- seconds of boxes put on the map at a time, so a full map does not hold up the game
T.uses = T.uses or {}    -- [area] = { [menu] = true } for the menus its boxes open

function T.drop(aid)
  for _, id in ipairs(T.sent[aid] or {}) do elro.mapdraw.remove(aid, id) end
  -- also boxes drawn before the script was reloaded, which T.sent no longer lists
  elro.mapdraw.sweep(aid, "^t%d+$")
  T.sent[aid], T.queue[aid] = nil, nil
  T.uses[aid] = nil
end

-- puts the boxes waiting for a map on it, a slice now and the rest in later ones
local function pour(aid, queue)
  if T.queue[aid] ~= queue then return end   -- dropped, or laid out again, since
  if elro.mapdraw.round then
    -- only noted now; the round puts them on in slices of its own
    for _, q in ipairs(queue) do elro.mapdraw.add(aid, q[1], q[2]) end
    T.queue[aid] = nil
    return
  end
  local t = os.clock()
  repeat
    queue.at = queue.at + 1
    local q = queue[queue.at]
    if q then elro.mapdraw.add(aid, q[1], q[2]) end
  until not q or os.clock() - t > T.SLICE
  if queue.at >= #queue then T.queue[aid] = nil
  else tempTimer(0.01, function() pour(aid, queue) updateMap() end) end
end
-- an earlier version filtered rooms in Mudlet; lift what it left in this session
for aid in pairs(type(setMapAreaPart) == "function" and T.part or {}) do setMapAreaPart(aid, nil) end
T.part = nil

local function tick() if elro.draw_tick then elro.draw_tick() end end   -- a round may pause here (core.lua)
local DIRS = {
  north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 },
  northeast = { 0.7071, 0.7071 }, northwest = { -0.7071, 0.7071 },
  southeast = { 0.7071, -0.7071 }, southwest = { -0.7071, -0.7071 },
}

function T.native() return elro.mapdraw.native() end

function T.on()
  return T.native() and elro.flags and elro.flags.on and elro.flags.on()
end
local on = T.on

local function skip(id) return id == elro.OFF_ROOM or id == elro.FRONTIER_ROOM end

local function xyz(id)
  local x, y, z = getRoomCoordinates(id)
  return x or 0, y or 0, z or 0
end

local function world_id() return (getAreaTable() or {})["world"] end

local function area_rooms(aid)
  local out = {}
  for _, id in pairs(getAreaRooms(aid) or {}) do out[#out + 1] = id end
  table.sort(out)
  return out
end

-- every way out of a room: { to, dx, dy }, no direction for up, down, in, out and named ways
local function ways(id)
  local out = {}
  for dir, to in pairs(getRoomExits(id) or {}) do
    local v = DIRS[dir]
    out[#out + 1] = { to = to, dx = v and v[1] or 0, dy = v and v[2] or 0 }
  end
  for _, s in ipairs(elro.special_list and elro.special_list(id) or {}) do
    out[#out + 1] = { to = s.to, dx = 0, dy = 0 }
  end
  return out
end

-- a canvas's main area, or the player's name for it
local function main_name(aid)
  local area, title = elro.areaName(aid), elro.area_title(aid)
  if title and title ~= area then return title end
  return area and elro.canvas_base(area) or "?"
end

-- the areas drawn on a canvas besides the one named: all of them, and those of some size, the one
-- entered first and then the largest
local function merged(rooms, name, entered)
  local n, all, large = {}, {}, {}
  for _, id in ipairs(rooms) do
    local a = elro.real_area(id)
    if a and a ~= name then n[a] = (n[a] or 0) + 1 end
  end
  for a in pairs(n) do all[#all + 1] = a end
  table.sort(all, function(a, b)
    if (a == entered) ~= (b == entered) then return a == entered end
    if n[a] ~= n[b] then return n[a] > n[b] end
    return a < b
  end)
  for _, a in ipairs(all) do if n[a] >= T.MERGED_MIN or a == entered then large[#large + 1] = a end end
  return all, large
end

-- ---- layout ----------------------------------------------------------------

local function len(x, y) return math.sqrt(x * x + y * y) end
local function norm(x, y)
  local l = len(x, y)
  if l < 1e-9 then return 0, 0 end
  return x / l, y / l
end

local function box_size(text, depth, home)
  local h = depth == 1 and 0.42 or 0.36
  local pad = 0.4 * h
  local natural = #text * 0.55 * 0.6 * h + pad
  local w
  if natural <= T.CELL then w = math.max(natural, 2 * h)
  else w = math.max(T.CELL, (natural - pad) * 0.75 + pad) end
  if home then return math.max(1.6, w * 1.4), 0.6 end
  return w, h
end

-- where a ray from the box's centre along (dx, dy) leaves it
local function edge(b, dx, dy)
  if len(dx, dy) < 1e-9 then return b.x, b.y end
  local tx = math.abs(dx) > 1e-9 and (b.w / 2) / math.abs(dx) or math.huge
  local ty = math.abs(dy) > 1e-9 and (b.h / 2) / math.abs(dy) or math.huge
  local t = math.min(tx, ty)
  return b.x + dx * t, b.y + dy * t
end
local function edge_towards(b, fx, fy) return edge(b, norm(fx - b.x, fy - b.y)) end

-- whether the line from (x1, y1) to (x2, y2) passes through the box, grown by m
local function through(x1, y1, x2, y2, b, m)
  local t0, t1 = 0, 1
  local function clip(p, q)
    if p == 0 then return q >= 0 end
    if p < 0 then t0 = math.max(t0, q / p) else t1 = math.min(t1, q / p) end
    return t0 <= t1
  end
  local hw, hh, dx, dy = b.w / 2 + m, b.h / 2 + m, x2 - x1, y2 - y1
  return clip(-dx, x1 - b.x + hw) and clip(dx, b.x + hw - x1) and clip(-dy, y1 - b.y + hh) and clip(dy, b.y + hh - y1)
end

local function side(ax, ay, bx, by, x, y) return (bx - ax) * (y - ay) - (by - ay) * (x - ax) end
local function crosses(a, x1, y1, x2, y2)
  -- most are far apart
  local ax, ay, bx, by = a[1], a[2], a[3], a[4]
  if (ax < x1 and ax < x2 and bx < x1 and bx < x2) or (ax > x1 and ax > x2 and bx > x1 and bx > x2)
     or (ay < y1 and ay < y2 and by < y1 and by < y2) or (ay > y1 and ay > y2 and by > y1 and by > y2) then return false end
  return side(a[1], a[2], a[3], a[4], x1, y1) * side(a[1], a[2], a[3], a[4], x2, y2) < -1e-9
    and side(x1, y1, x2, y2, a[1], a[2]) * side(x1, y1, x2, y2, a[3], a[4]) < -1e-9
end

local function colour_of(room)
  local env = getRoomEnv and getRoomEnv(room)
  for _, t in pairs(elro.terrain or {}) do
    if t.env == env then return t.col end
  end
  return { 70, 110, 190 }
end
local function mix(c, amount)
  local g = { 22, 28, 44 }
  return { math.floor(g[1] + (c[1] - g[1]) * amount), math.floor(g[2] + (c[2] - g[2]) * amount), math.floor(g[3] + (c[3] - g[3]) * amount) }
end

-- what the boxes of a map say: the items, the lists among them, how many are left out behind each,
-- and which canvases count as a way back
local function gather(aid, rooms)
  -- the ways back, one gold box each with nothing behind it: the world, and the hubs unless this is one
  local hub = elro.is_hub(elro.areaName(aid) or "")
  local world, homes = world_id(), {}
  local function home(b)
    if homes[b] == nil then homes[b] = b == world or (not hub and elro.is_hub(elro.areaName(b) or "")) end
    return homes[b]
  end
  -- first level: a box per canvas entered and per cluster of its doors
  local items, shown, byKey = {}, {}, {}
  for _, id in ipairs(rooms) do
    tick()
    local x, y, z = xyz(id)
    for _, w in ipairs(ways(id)) do
      if roomExists(w.to) and not skip(w.to) then
        local b = getRoomArea(w.to)
        if b ~= aid then
          local found
          for _, i in ipairs(byKey[b] or {}) do
            for _, d in ipairs(items[i].doors) do
              if d.z == z and len(d.x - x, d.y - y) <= T.CLUSTER then found = i break end
            end
            if found then break end
          end
          if not found then
            items[#items + 1] = { area = b, entry = w.to, depth = 1, doors = {}, dx = 0, dy = 0 }
            found = #items
            byKey[b] = byKey[b] or {}
            table.insert(byKey[b], found)
            shown[b] = true
          end
          local it = items[found]
          table.insert(it.doors, { room = id, x = x, y = y, z = z, dx = w.dx, dy = w.dy })
          it.dx, it.dy = it.dx + w.dx, it.dy + w.dy
        end
      end
    end
  end

  local names = { [elro.area_title(aid) or ""] = true }
  for _, it in ipairs(items) do
    it.name = main_name(it.area)
    names[it.name] = true
  end

  -- a room of portals: their boxes become the rows of one list
  local lists, byRoom = {}, {}
  for _, it in ipairs(items) do
    local d = it.doors[1]
    local only = not home(it.area)
    for _, o in ipairs(it.doors) do only = only and o.room == d.room and len(o.dx, o.dy) < 1e-9 end
    if only then
      byRoom[d.room] = byRoom[d.room] or {}
      table.insert(byRoom[d.room], it)
    end
  end
  for _, id in ipairs(rooms) do
    local rows = byRoom[id]
    if rows and #rows >= T.PORTALS then
      table.sort(rows, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.entry < b.entry end)
      for _, it in ipairs(rows) do it.list = rows end
      lists[#lists + 1] = rows
    end
  end

  -- the areas merged onto a box's map: rows on it, unless they have a box here, and all in its tooltip
  for _, it in ipairs(items) do
    tick()
    if not home(it.area) then
      local entered = elro.real_area(it.entry)
      local all, large = merged(area_rooms(it.area), it.name, entered)
      it.also, it.rows = all, {}
      -- a map the player named goes by that name alone
      if elro.area_title(it.area) == elro.areaName(it.area) and not it.list then
        for _, a in ipairs(large) do if a == entered or not names[a] then it.rows[#it.rows + 1] = a end end
      end
      if #it.rows > T.MERGED_ROWS then
        local over = #it.rows - T.MERGED_ROWS + 1
        while #it.rows >= T.MERGED_ROWS do table.remove(it.rows) end
        it.rows[#it.rows + 1] = "+" .. over
      end
    end
  end

  -- second level: what each first box's canvas leads to, nearest its entry first. Nothing behind a
  -- list, and no name that is on the map already. On a hub's map only the tooltip says it.
  local more = {}
  local firsts = #items
  for p = 1, firsts do
    tick()
    local par = items[p]
    if not home(par.area) and not par.list then
      local ex, ey = xyz(par.entry)
      local found, list, said = {}, {}, {}
      for _, id in ipairs(area_rooms(par.area)) do
        tick()
        for _, w in ipairs(ways(id)) do
          if roomExists(w.to) and not skip(w.to) then
            local b = getRoomArea(w.to)
            if b ~= aid and b ~= par.area and not home(b) and not shown[b] and not found[b] then
              local vx, vy = xyz(id)
              local name = main_name(b)
              found[b] = true
              if not names[name] and not said[name] then
                said[name] = true
                list[#list + 1] = { area = b, entry = w.to, depth = 2, parent = p, name = name,
                  via = id, vdx = w.dx, vdy = w.dy, dist = len(vx - ex, vy - ey) }
              end
            end
          end
        end
      end
      table.sort(list, function(a, b) if a.dist ~= b.dist then return a.dist < b.dist end return a.entry < b.entry end)
      if hub then
        par.behind = {}
        for i, c in ipairs(list) do par.behind[i] = c.name end
      else
        for i, c in ipairs(list) do
          if i <= T.MAX_CHILDREN then
            shown[c.area], names[c.name] = true, true
            items[#items + 1] = c
          end
        end
        if #list > T.MAX_CHILDREN then more[p] = #list - T.MAX_CHILDREN end
      end
    end
  end
  return items, lists, more, home
end

-- the same for two gatherings whose boxes would come out alike
local function signature(items, more)
  local out = {}
  for i, it in ipairs(items) do
    local doors = {}
    for _, d in ipairs(it.doors or {}) do doors[#doors + 1] = table.concat({ d.room, d.x, d.y, d.z, d.dx, d.dy }, ",") end
    out[i] = table.concat({ it.name, it.area, it.entry, it.depth, it.parent or 0, it.via or 0, more[i] or 0,
      table.concat(doors, ";"), table.concat(it.rows or {}, ","), table.concat(it.also or {}, ","),
      table.concat(it.behind or {}, ",") }, "|")
  end
  return table.concat(out, "\n")
end

-- a map whose own rooms are as they were: laid again only if an area behind its ways out changed
function T.recheck(aid)
  if not T.check[aid] then return end
  T.check[aid] = nil
  if not on() or not T.laid[aid] then return end
  local items, _, more = gather(aid, area_rooms(aid))
  if signature(items, more) == T.sig[aid] then return end
  T.laid[aid] = nil
  T.layout(aid)
end

function T.layout(aid)
  if not on() then return end
  local rooms = area_rooms(aid)
  if T.laid[aid] == #rooms then return end
  T.laid[aid], T.check[aid] = #rooms, nil
  T.drop(aid)
  T.items[aid] = {}

  -- what of the shown area is drawn, by level, for the free-space test
  local occ = {}
  for _, id in ipairs(rooms) do
    local x, y, z = xyz(id)
    occ[z] = occ[z] or {}
    occ[z][x .. "," .. y] = true
  end
  -- the lines between the rooms, by each cell they pass
  local roads = {}
  for _, id in ipairs(rooms) do
    local x, y, z = xyz(id)
    for _, to in pairs(getRoomExits(id) or {}) do
      if roomExists(to) and getRoomArea(to) == aid then
        local tx, ty, tz = xyz(to)
        if tz == z then
          local road = { x, y, tx, ty }
          local n = math.max(1, math.ceil(len(tx - x, ty - y) * 2))
          local last
          roads[z] = roads[z] or {}
          for i = 0, n do
            local key = math.floor(x + (tx - x) * i / n + 0.5) .. "," .. math.floor(y + (ty - y) * i / n + 0.5)
            if key ~= last then
              roads[z][key] = roads[z][key] or {}
              table.insert(roads[z][key], road)
              last = key
            end
          end
        end
      end
    end
  end
  tick()
  local placed, leads = {}, {}   -- leads: the boxes' own lines, { x1, y1, x2, y2, z, item }
  -- what a box and its lines from `starts` would cover; `from` is the box its line leaves
  local function clutter(b, z, starts, from, limit)
    local C, cost = T.COST, 0
    local left, right = b.x - b.w / 2 - T.MARGIN, b.x + b.w / 2 + T.MARGIN
    for _, l in ipairs(leads) do
      if l[5] == z and not (l[6] and l[6] == starts.item) and (l[1] > left or l[3] > left) and (l[1] < right or l[3] < right)
         and through(l[1], l[2], l[3], l[4], b, T.MARGIN) then cost = cost + C.cover end
    end
    if cost >= limit then return cost end
    local seen, R = {}, roads[z] or {}
    for x = math.floor(b.x - b.w / 2 + 0.5), math.floor(b.x + b.w / 2 + 0.5) do
      for y = math.floor(b.y - b.h / 2 + 0.5), math.floor(b.y + b.h / 2 + 0.5) do
        for _, r in ipairs(R[x .. "," .. y] or {}) do
          if not seen[r] and through(r[1], r[2], r[3], r[4], b, T.MARGIN) then
            seen[r] = true
            cost = cost + C.cover
            if cost >= limit then return cost end
          end
        end
      end
    end
    for _, s in ipairs(starts) do
      if cost >= limit then return cost end
      local x1, y1 = s[1], s[2]
      local x2, y2 = edge_towards(b, x1, y1)
      for _, p in ipairs(placed) do
        if p ~= from and p.z == z and through(x1, y1, x2, y2, p, 0.03) then cost = cost + C.through end
      end
      for _, l in ipairs(leads) do
        if l[5] == z and not (l[6] and l[6] == starts.item) and crosses(l, x1, y1, x2, y2) then cost = cost + C.cross end
      end
      if cost >= limit then return cost end
      local n = math.max(1, math.ceil(len(x2 - x1, y2 - y1) * 4))
      local met, cut = {}, {}
      for i = 0, n do
        local x, y = x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n
        local rx, ry = math.floor(x + 0.5), math.floor(y + 0.5)
        local key = rx .. "," .. ry
        if not met[key] and (occ[z] or {})[key] and len(x - rx, y - ry) < 0.35 and not (rx == s[3] and ry == s[4]) then
          met[key] = true
          cost = cost + C.through
          if cost >= limit then return cost end
        end
        for _, r in ipairs(R[key] or {}) do
          if not cut[r] and crosses(r, x1, y1, x2, y2) then
            cut[r] = true
            cost = cost + C.road
          end
        end
      end
    end
    return cost
  end
  local function free(cx, cy, w, h, z)
    local l, r, b, t = cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2
    for _, p in ipairs(placed) do
      if p.z == z and l - T.MARGIN < p.x + p.w / 2 and r + T.MARGIN > p.x - p.w / 2
         and b - T.MARGIN < p.y + p.h / 2 and t + T.MARGIN > p.y - p.h / 2 then return false end
    end
    local o = occ[z] or {}
    for x = math.ceil(l - T.ROOM_HALF), math.floor(r + T.ROOM_HALF) do
      for y = math.ceil(b - T.ROOM_HALF), math.floor(t + T.ROOM_HALF) do
        if o[x .. "," .. y] then return false end
      end
    end
    return true
  end
  local function away(ax, ay, z)
    local o, vx, vy = occ[z] or {}, 0, 0
    local rx, ry = math.floor(ax + 0.5), math.floor(ay + 0.5)
    for x = rx - 3, rx + 3 do
      for y = ry - 3, ry + 3 do
        if (x ~= rx or y ~= ry) and o[x .. "," .. y] then
          local nx, ny = norm(ax - x, ay - y)
          vx, vy = vx + nx, vy + ny
        end
      end
    end
    return norm(vx, vy)
  end
  -- the free spot near the next cell out along the exit that covers least. starts: where its lines
  -- begin, { x, y, and the cell of the room they leave }. Given a grain, the search is that fine and
  -- keeps to no side.
  local function place(w, h, ax, ay, dx, dy, z, starts, from, grain)
    dx, dy = norm(dx, dy)
    if len(dx, dy) < 1e-9 then dx, dy = away(ax, ay, z) end
    if len(dx, dy) < 1e-9 then dx, dy = 0, 1 end
    local reach = math.abs(dx) * w / 2 + math.abs(dy) * h / 2
    local m = math.max(math.abs(dx), math.abs(dy))
    -- a long box starts past the exit's arrow
    local step = reach > 0.6 and reach + T.EXIT_LEG or 1 + math.max(0, reach - 0.5)
    local ix, iy = ax + dx / m * step, ay + dy / m * step
    local back = T.COST.back
    if grain then ix, iy, back = ax, ay, 0 end
    grain = grain or 0.5
    local best, bx, by = math.huge, ix, iy
    local r = 0
    while r <= T.SEARCH and r < best do
      tick()
      local n = r == 0 and 1 or math.ceil(2 * math.pi * r / grain)
      for i = 0, n - 1 do
        local a = 2 * math.pi * i / n
        local cx, cy = ix + math.cos(a) * r, iy + math.sin(a) * r
        local along = (cx - ax) * dx + (cy - ay) * dy
        local cost = r + (along < reach and back or 0)
        if cost < best and free(cx, cy, w, h, z) then
          cost = cost + clutter({ x = cx, y = cy, w = w, h = h }, z, starts, from, best - cost)
          if cost < best then best, bx, by = cost, cx, cy end
        end
      end
      r = r + grain
    end
    return bx, by
  end

  -- names and floor tags on this map, which boxes and their lines keep off
  for _, spots in pairs(elro.regions and elro.regions.names or {}) do
    for _, s in ipairs(spots) do
      if s.aid == aid then
        placed[#placed + 1] = { x = (s.x0 + s.x1) / 2, y = s.y, w = s.x1 - s.x0, h = 0.5, z = s.z }
      end
    end
  end

  local items, lists, more, home = gather(aid, rooms)
  T.sig[aid] = signature(items, more)

  -- place and send them: the lines under the rooms, so they start inside the door, and the box over them
  local n, queue = 0, { at = 0 }
  T.queue[aid] = queue
  local function send(it, b, lines)
    n = n + 1
    local id = "t" .. n
    local name = b.name or b.text
    local fill, border, text = mix(b.col, b.depth == 1 and 0.3 or 0.18), b.depth == 1 and b.col or mix(b.col, 0.6), { 255, 255, 255 }
    if b.home then fill, border = { 80, 62, 22 }, { 235, 195, 95 } end
    if b.tag then fill, border = mix(b.col, 0.4), b.col end
    if b.more then fill, border, text = { 55, 60, 75 }, { 90, 95, 110 }, { 220, 225, 235 } end
    local shapes = {}
    for _, l in ipairs(lines) do
      for i = 1, #l - 3, 2 do leads[#leads + 1] = { l[i], l[i + 1], l[i + 2], l[i + 3], b.z } end
      shapes[#shapes + 1] = { points = l, under = true, width = 0.05, dash = b.depth > 1,
        color = b.depth == 1 and { 150, 175, 220, 200 } or { 120, 135, 170, 170 } }
    end
    local l, r, bt, t = b.x - b.w / 2, b.x + b.w / 2, b.y - b.h / 2, b.y + b.h / 2
    -- under the rooms with its lines, so the box and its lines are one picture that lights up as one
    shapes[#shapes + 1] = { closed = true, under = true, points = { l, bt, r, bt, r, t, l, t }, radius = (b.rows and b.head or b.h) * 0.25,
      fill = fill, color = border, width = 0.04, text = not b.rows and b.text or nil, textColor = text }
    if b.rows then
      local function row(top, h, what, color)
        shapes[#shapes + 1] = { closed = true, under = true, width = 0, text = what, textColor = color,
          points = { l, top - h, r, top - h, r, top, l, top } }
      end
      row(t, b.head, b.text, text)
      for i, a in ipairs(b.rows) do row(t - b.head - (i - 1) * T.MERGED_ROW, T.MERGED_ROW, a, { 190, 200, 215 }) end
    end
    local menu
    if not b.more then
      menu = b.depth == 1 and elro.can_merge(it.entry, it.doors[1].room) and T.MENU_MERGE or T.MENU
      T.menu(menu)
      T.uses[aid] = T.uses[aid] or {}
      T.uses[aid][menu] = true
    end
    T.sent[aid] = T.sent[aid] or {}
    table.insert(T.sent[aid], id)
    queue[#queue + 1] = { id, {
      z = b.z, clickable = true, menu = menu, shapes = shapes,
      tooltip = b.more and (b.more .. " more areas behind this one")
        or (name .. (b.tip and ("\n" .. b.tip) or "") .. (b.notes or "") .. "\nClick to view, double-click to walk there, right-click for more"),
      onClick = function(button) T.clicked(aid, id, button) end,
      onDoubleClick = function(button) T.double_clicked(aid, id, button) end,
    } }
    if not b.more then T.items[aid][id] = { area = it.area, entry = it.entry, name = name, door = it.doors and it.doors[1] and it.doors[1].room } end
  end

  local function few(list)
    local n = #list - 10
    return table.concat(list, ", ", 1, math.min(#list, 10)) .. (n > 0 and (" and " .. n .. " more") or "")
  end
  local function notes(it)
    return (it.also and #it.also > 0 and ("\nAlso on that map: " .. few(it.also)) or "")
      .. (it.behind and #it.behind > 0 and ("\nBehind it: " .. few(it.behind)) or "")
  end

  -- the way out of a door is kept free for its own box
  for _, it in ipairs(items) do
    for _, d in ipairs(it.doors or {}) do
      if len(d.dx, d.dy) > 1e-9 then
        leads[#leads + 1] = { d.x, d.y, d.x + d.dx * T.EXIT_LEG, d.y + d.dy * T.EXIT_LEG, d.z, it }
      end
    end
  end

  -- a list needs the most room, so it goes first
  for _, rows in ipairs(lists) do
    local count, w = {}, T.CELL
    for _, it in ipairs(rows) do count[it.name] = (count[it.name] or 0) + 1 end
    for _, it in ipairs(rows) do
      it.row = it.name
      if count[it.name] > 1 then
        -- several maps of one area: the room each way leads to tells them apart
        local room = (getRoomName(it.entry) or ""):gsub("^[Tt]he ", ""):gsub("^[Aa]n? ", "")
        it.row = it.name .. ": " .. room
      end
      if #it.row > T.ROW_CHARS then it.row = it.row:sub(1, T.ROW_CHARS - 2):gsub("%s+$", "") .. ".." end
      w = math.min(T.ROW_MAX, math.max(w, (#it.row * 0.33 + 0.4) * T.ROW))
    end
    local d, pitch = rows[1].doors[1], T.ROW + T.MARGIN
    local whole = { w = w, h = #rows * pitch - T.MARGIN, z = d.z }
    whole.x, whole.y = place(whole.w, whole.h, d.x, d.y, 0, 0, d.z, { { d.x, d.y, d.x, d.y } }, nil, 0.1)
    local tx, ty = edge_towards(whole, d.x, d.y)
    placed[#placed + 1] = whole
    for i, it in ipairs(rows) do
      it.box = { text = it.row, name = it.name, tip = getRoomName(it.entry), notes = notes(it), depth = 1, col = colour_of(it.entry), w = w, h = T.ROW, z = d.z,
        x = whole.x, y = whole.y + whole.h / 2 - T.ROW / 2 - (i - 1) * pitch }
      send(it, it.box, i == 1 and { { d.x, d.y, tx, ty } } or {})
    end
  end

  local function start(d)
    if len(d.dx, d.dy) < 1e-9 then return { d.x, d.y, d.x, d.y } end
    return { d.x + d.dx * T.EXIT_LEG, d.y + d.dy * T.EXIT_LEG, d.x, d.y }
  end
  for i, it in ipairs(items) do if not it.list then
    local isHome = home(it.area)
    local name = it.name
    local tag = it.depth == 1 and not isHome and elro.starter and elro.starter.flag and elro.starter.flag(it.area)
    local w, h = box_size(name, it.depth, isHome)
    local rows, head = it.depth == 1 and it.rows and #it.rows > 0 and it.rows or nil, h
    for _, a in ipairs(rows or {}) do w = math.max(w, (#a * 0.33 + 0.4) * T.MERGED_ROW) end
    if rows then h = head + #rows * T.MERGED_ROW + 0.06 end
    local b = { text = name, rows = rows, head = head, notes = notes(it), tip = tag and tag.tip, depth = it.depth, home = isHome, col = colour_of(it.entry), w = w, h = h }
    local lines = {}
    if it.depth == 1 then
      local sx, sy, cnt, starts = 0, 0, 0, { item = it }
      b.z = it.doors[1].z
      for _, d in ipairs(it.doors) do
        if d.z == b.z then
          sx, sy, cnt = sx + d.x, sy + d.y, cnt + 1
          starts[cnt] = start(d)
        end
      end
      b.x, b.y = place(w, h, sx / cnt, sy / cnt, it.dx, it.dy, b.z, starts)
      for _, s in ipairs(starts) do
        local tx, ty = edge_towards(b, s[1], s[2])
        if s[1] == s[3] and s[2] == s[4] then lines[#lines + 1] = { s[1], s[2], tx, ty }
        else lines[#lines + 1] = { s[3], s[4], s[1], s[2], tx, ty } end
      end
    else
      local pb = items[it.parent].box
      local par = items[it.parent]
      local vx, vy = xyz(it.via)
      local ex, ey = xyz(par.entry)
      local nx, ny = norm(vx - ex, vy - ey)
      local dx, dy = nx + it.vdx, ny + it.vdy
      if len(dx, dy) < 1e-9 then dx, dy = par.dx, par.dy end
      dx, dy = norm(dx, dy)
      local ax, ay = edge(pb, dx, dy)
      b.z = pb.z
      b.x, b.y = place(w, h, ax, ay, dx, dy, b.z, { { pb.x, pb.y } }, pb)
      ax, ay = edge_towards(pb, b.x, b.y)
      local tx, ty = edge_towards(b, ax, ay)
      lines[1] = { ax, ay, tx, ty }
    end
    it.box = b
    placed[#placed + 1] = b
    send(it, b, lines)

    -- what a new player finds there, chained to the box in the legend's colour
    if tag then
      local tw, th = box_size(tag.text, 2)
      local dx, dy = norm(it.dx, it.dy)
      if len(dx, dy) < 1e-9 then dx, dy = 0, -1 end
      local ax, ay = edge(b, dx, dy)
      local tb = { text = tag.text, name = name, tip = tag.tip, depth = 2, tag = true, col = tag.col, w = tw, h = th, z = b.z }
      tb.x, tb.y = place(tw, th, ax, ay, dx, dy, b.z, { { b.x, b.y } }, b)
      ax, ay = edge_towards(b, tb.x, tb.y)
      local tx, ty = edge_towards(tb, ax, ay)
      placed[#placed + 1] = tb
      send(it, tb, { { ax, ay, tx, ty } })
    end

    -- after a parent's last child, a box counting the areas left out
    local last = it.parent and (i == #items or items[i + 1].parent ~= it.parent)
    if last and more[it.parent] then
      local pb = items[it.parent].box
      local mtext = "+" .. more[it.parent]
      local mw, mh = box_size(mtext, 2)
      local mb = { text = mtext, depth = 2, more = more[it.parent], col = { 90, 95, 110 }, w = mw, h = mh, z = pb.z }
      local ax, ay = edge(pb, 0, -1)
      mb.x, mb.y = place(mw, mh, ax, ay, 0, -1, mb.z, { { pb.x, pb.y } }, pb)
      ax, ay = edge_towards(pb, mb.x, mb.y)
      placed[#placed + 1] = mb
      local tx, ty = edge_towards(mb, ax, ay)
      send(it, mb, { { ax, ay, tx, ty } })
    end
  end end
  T.prune_menus()
  pour(aid, queue)
end

-- runs draw() with the area's boxes away and lays them again after it, so they lie over what it drew
function T.over(aid, draw)
  local had = T.sent[aid] ~= nil
  if had then T.drop(aid) end
  draw()
  if had then
    T.laid[aid] = nil
    T.layout(aid)
  end
end

-- ---- menus -----------------------------------------------------------------

-- a box's right-click menu; Mudlet keeps a menu out of the map's own only while a box opens it,
-- so each exists only while some box uses it
T.MENU, T.MENU_MERGE = "elro_tr", "elro_tr_merge"
T.ACTION = "elroTransitionMenu"
T.made = T.made or {}

function T.menu(m)
  if T.made[m] then return end
  T.made[m] = true
  addMapMenu(m, "", "Area")
  if m == T.MENU_MERGE then
    addMapEvent(m .. "_draw", T.ACTION, m, "Draw that area on this map", "draw")
  end
  addMapEvent(m .. "_show", T.ACTION, m, "Show that area", "show")
  addMapEvent(m .. "_walk", T.ACTION, m, "Walk there", "walk")
end

function T.prune_menus()
  for m in pairs(T.made) do
    local used = false
    for _, menus in pairs(T.uses) do
      if menus[m] then used = true end
    end
    if not used then
      T.made[m] = nil
      -- takes the menu's events with it
      removeMapMenu(m)
    end
  end
end

local function drop_menus()
  T.uses = {}
  T.prune_menus()
end

-- ---- switching -------------------------------------------------------------

function T.clear_all()
  if not T.native() then return end
  if elro.draw_stop then T.stopped = elro.draw_stop() or T.stopped end
  for aid in pairs(T.sent) do T.drop(aid) end
  -- also boxes from before a profile reset, in areas not shown since
  if not on() then elro.mapdraw.sweep_all("^t%d+$") end
  drop_menus()
  T.items, T.laid, T.check = {}, {}, {}
end

-- another map is loaded: the boxes and the views stepped through were the old one's
function T.forget()
  T.sent, T.queue, T.items, T.laid, T.sig, T.check = {}, {}, {}, {}, {}, {}
  T.at, T.back, T.fwd = {}, {}, {}
  if T.native() then drop_menus() end
end

-- the player's room, if it is in `aid` (any area when nil)
local function me(aid)
  local id = elro.here and elro.here()
  if id and (aid == nil or getRoomArea(id) == aid) then return id end
end

-- after the switch or a map change: start again from the area the player is in
function T.refresh()
  T.clear_all()
  local id = me()
  if on() and id then T.layout(getRoomArea(id)) end
  -- the area on screen may be another one
  if on() and T.shown and #area_rooms(T.shown) > 0 then T.layout(T.shown) end
  -- a round given up for this leaves the other layers to draw
  if T.stopped then
    T.stopped = nil
    if id then elro.canvas_show(getRoomArea(id)) end
    if T.shown then elro.canvas_show(T.shown) end
  end
end

-- the player moved: their map drawn if it has not been; one that grew is elro.canvas_grew's
function T.on_room()
  local id = me()
  if on() and id and not T.laid[getRoomArea(id)] then elro.canvas_show(getRoomArea(id)) end
end

T.at = T.at or {}            -- [area] = the room it was last viewed at
T.back, T.fwd = T.back or {}, T.fwd or {}

local function view(entry)
  T.at[getRoomArea(entry)] = entry
  elro.canvas_show(getRoomArea(entry))
  centerview(entry, false)
end

-- the map now shows `aid`: the area left goes on the back list, unless this is a step back or forward
local function arrived(aid, old)
  T.shown = aid
  if T.at[aid] == nil or not roomExists(T.at[aid]) then
    T.at[aid] = me(aid) or area_rooms(aid)[1]
  end
  if T.expect == aid then T.expect = nil return end
  if not old or old < 1 or old == aid or not T.at[old] then return end
  if T.back[#T.back] ~= old then table.insert(T.back, old) end
  if #T.back > 50 then table.remove(T.back, 1) end
  T.fwd = {}
end

-- the mouse's back and forward buttons walk the areas viewed, like a browser
function T.step(from, to)
  local aid = table.remove(from)
  while aid and (aid == T.shown or not (T.at[aid] and roomExists(T.at[aid]))) do aid = table.remove(from) end
  if not aid then return end
  if T.shown then table.insert(to, T.shown) end
  T.expect = aid
  view(me(aid) or T.at[aid])
end

T.DOUBLE_CLICK = 0.5          -- Windows' default double-click time, in seconds

local function item(aid, id)
  return id and (T.items[tonumber(aid)] or {})[id]
end

-- a click, not a drag, views the area once a double click can no longer follow, since viewing moves the box away
function T.clicked(aid, id, button)
  local it = item(aid, id)
  if button ~= "LeftButton" or not it then return end
  if T.clickTimer then killTimer(T.clickTimer) end
  T.clickTimer = tempTimer(T.DOUBLE_CLICK, function() T.clickTimer = nil view(it.entry) end)
end

function T.double_clicked(aid, id, button)
  local it = item(aid, id)
  if button ~= "LeftButton" or not it then return end
  if T.clickTimer then killTimer(T.clickTimer) T.clickTimer = nil end
  elro.gotoRoom(it.entry)
end

if type(registerAnonymousEventHandler) == "function" then
  for _, h in ipairs(T.handlers or {}) do killAnonymousEventHandler(h) end
  T.handlers = {
    registerAnonymousEventHandler("sysMapWindowMousePressed", function(_, button)
      if button == "BackButton" then T.step(T.back, T.fwd)
      elseif button == "ForwardButton" then T.step(T.fwd, T.back) end
    end),
    registerAnonymousEventHandler(T.ACTION, function(_, _, a, b, what)
      local it = item(elro.mapdraw.menu_target(a, b))
      if not it then return end
      if what == "walk" then elro.gotoRoom(it.entry)
      elseif what == "draw" then elro.merge_label(it.entry, it.door)
      else view(it.entry) end
    end),
    registerAnonymousEventHandler("sysMapAreaChanged", function(_, aid, old)
      aid = tonumber(aid)
      if aid then arrived(aid, tonumber(old)) end
      if aid then elro.canvas_show(aid) end
    end),
    registerAnonymousEventHandler("gmcp.Room.Info", function()
      if on() then tempTimer(0, T.on_room) end
    end),
  }
end
