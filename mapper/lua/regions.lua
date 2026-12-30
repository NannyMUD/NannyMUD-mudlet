-- Regions: a soft backdrop under a set of rooms that follows their outline, drawn through mapdraw.lua.
elro = elro or {}
local R = elro.regions or {}
elro.regions = R

R.RADIUS = 0.35     -- corners rounded this much, in room units
R.BRIDGE = 3        -- rooms in the set this close along an exit are joined by the cells between

-- which way each compass exit goes on the map: a room that lies that way is joined at any distance
local WAY = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 }, northeast = { 1, 1 },
  northwest = { -1, 1 }, southeast = { 1, -1 }, southwest = { -1, -1 } }
local function sign(v) return v > 0 and 1 or v < 0 and -1 or 0 end

local function key(x, y) return x .. "," .. y end
local function tick() if elro.draw_tick then elro.draw_tick() end end   -- a round may pause here (core.lua)

-- the cells of the rooms on one level, the cells along exits between them, and any holes filled.
-- `blocked` (key = true): cells of other areas' rooms and other outlines, which only a room of
-- this set may take
function R.cells(rooms, bridge, blocked)
  bridge = bridge or R.BRIDGE
  blocked = blocked or {}
  local set, inSet, own = {}, {}, {}
  for _, id in ipairs(rooms) do
    inSet[id] = true
    local x, y = getRoomCoordinates(id)
    own[key(x, y)] = true
  end
  local function foreign(k) return blocked[k] and not own[k] end
  -- each cell says what is in it: a room, an exit line, or nothing (a filled hole)
  local rank = { room = 3, way = 2, fill = 1 }
  local function add(x, y, kind)
    local k, c = key(x, y), set[key(x, y)]
    if not c or rank[kind] > rank[c[3]] then set[k] = { x, y, kind } end
  end
  for _, id in ipairs(rooms) do
    local x, y = getRoomCoordinates(id)
    add(x, y, "room")
    for dir, to in pairs(getRoomExits(id) or {}) do
      if inSet[to] then
        local tx, ty = getRoomCoordinates(to)
        local dx, dy, way = tx - x, ty - y, WAY[dir]
        local n = math.max(math.abs(dx), math.abs(dy))
        if n <= bridge or (way and way[1] == sign(dx) and way[2] == sign(dy)) then
          -- one step at a time, across before up, so diagonal neighbours share an edge;
          -- a bridge over anything not this set's is left out whole
          local cx, cy, path = x, y, {}
          for i = 1, n do
            local nx, ny = math.floor(x + dx * i / n + 0.5), math.floor(y + dy * i / n + 0.5)
            if nx ~= cx then cx = nx path[#path + 1] = { cx, cy } end
            if ny ~= cy then cy = ny path[#path + 1] = { cx, cy } end
          end
          local clear = true
          for _, p in ipairs(path) do
            if foreign(key(p[1], p[2])) then clear = false break end
          end
          if clear then
            for _, p in ipairs(path) do add(p[1], p[2], "way") end
          end
        end
      end
    end
  end
  local D4 = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
  -- one smoothing pass: a free cell with the set on both sides, or in an inner corner, joins it
  local fills = {}
  for _, c in pairs(set) do
    for _, d in ipairs(D4) do
      local x, y = c[1] + d[1], c[2] + d[2]
      local k = key(x, y)
      if not set[k] and not fills[k] and not foreign(k) then
        local function s(ox, oy) return set[key(x + ox, y + oy)] ~= nil end
        if (s(-1, 0) and s(1, 0)) or (s(0, -1) and s(0, 1))
           or (s(-1, 0) and s(0, 1) and s(-1, 1)) or (s(1, 0) and s(0, 1) and s(1, 1))
           or (s(-1, 0) and s(0, -1) and s(-1, -1)) or (s(1, 0) and s(0, -1) and s(1, -1)) then
          fills[k] = { x, y }
        end
      end
    end
  end
  for _, p in pairs(fills) do add(p[1], p[2], "fill") end
  -- holes: whatever the outside cannot reach becomes part of the region, piece by piece, so
  -- pieces far apart do not flood the whole box between them
  local seen, pieces = {}, {}
  for k, c in pairs(set) do
    if not seen[k] then
      seen[k] = true
      local b, stack = { c[1], c[2], c[1], c[2] }, { c }
      while #stack > 0 do
        local p = table.remove(stack)
        b[1], b[2], b[3], b[4] = math.min(b[1], p[1]), math.min(b[2], p[2]), math.max(b[3], p[1]), math.max(b[4], p[2])
        for _, d in ipairs(D4) do
          local nk = key(p[1] + d[1], p[2] + d[2])
          if set[nk] and not seen[nk] then seen[nk] = true stack[#stack + 1] = set[nk] end
        end
      end
      pieces[#pieces + 1] = b
    end
  end
  for _, b in ipairs(pieces) do
    tick()
    local x0, y0, x1, y1 = b[1] - 1, b[2] - 1, b[3] + 1, b[4] + 1
    -- a hole holding anything not this set's stays open: the flood starts there too
    local out, stack = { [key(x0, y0)] = true }, { { x0, y0 } }
    for x = x0, x1 do
      for y = y0, y1 do
        local k = key(x, y)
        if not set[k] and foreign(k) then out[k] = true stack[#stack + 1] = { x, y } end
      end
    end
    while #stack > 0 do
      local c = table.remove(stack)
      for _, d in ipairs(D4) do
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
        if not out[key(x, y)] and not set[key(x, y)] then add(x, y, "fill") end
      end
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
      -- a hole's edge runs clockwise; a shape cannot be cut, so the hole is drawn filled and
      -- what is inside it draws its own outline over that
      local area2 = 0
      for i = 1, #pts - 1, 2 do
        local j = i + 2 > #pts and 1 or i + 2
        area2 = area2 + pts[i] * pts[j + 1] - pts[j] * pts[i + 1]
      end
      if #pts >= 6 and area2 > 0 then loops[#loops + 1] = pts end
    end
  end
  return loops
end

R.CHAR = 0.25      -- room units a label letter needs at full size

-- the separate pieces of a set, each a list of its cells, by their lowest cell
local function pieces_of(set)
  local seen, out = {}, {}
  for k, c in pairs(set) do
    if not seen[k] then
      local piece, stack = {}, { c }
      seen[k] = true
      while #stack > 0 do
        local p = table.remove(stack)
        piece[#piece + 1] = p
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
          local nk = key(p[1] + d[1], p[2] + d[2])
          if set[nk] and not seen[nk] then seen[nk] = true stack[#stack + 1] = set[nk] end
        end
      end
      for _, p in ipairs(piece) do
        if not piece.x or p[2] < piece.y or (p[2] == piece.y and p[1] < piece.x) then piece.x, piece.y = p[1], p[2] end
      end
      out[#out + 1] = piece
    end
  end
  table.sort(out, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
  return out
end

local function biggest_piece(set)
  local best = {}
  for _, p in ipairs(pieces_of(set)) do if #p > #best then best = p end end
  return best
end

-- marks the cells along lines between rooms: mark(level, x, y)
function R.line_cells(rooms, mark)
  local z = {}
  for _, id in ipairs(rooms) do z[id] = select(3, getRoomCoordinates(id)) end
  local function line(id, to)
    if z[to] ~= z[id] then return end
    local x, y = getRoomCoordinates(id)
    local tx, ty = getRoomCoordinates(to)
    local n = math.max(math.abs(tx - x), math.abs(ty - y)) * 2
    for i = 1, n - 1 do mark(z[id], x + (tx - x) * i / n, y + (ty - y) * i / n) end
  end
  for _, id in ipairs(rooms) do
    for _, to in pairs(getRoomExits(id) or {}) do line(id, to) end
    for _, s in ipairs(elro.special_list and elro.special_list(id) or {}) do line(id, s.to) end
  end
end

-- the free run of cells beside the piece nearest its middle, clear of `taken`, `busy` and the set,
-- `gap` cells away from it
local function outside_spot(set, piece, span, taken, busy, mx, my, gap)
  local best
  local function try(x0, y, extra)
    for x = x0, x0 + span - 1 do
      local k = key(x, y)
      if set[k] or taken[k] or busy[k] then return end
    end
    local cx = x0 + (span - 1) / 2
    local score = math.sqrt((cx - mx) ^ 2 + (y - my) ^ 2) + extra
    if not best or score < best.score then best = { x = cx, y = y, x0 = x0, score = score } end
  end
  for _, c in ipairs(piece) do
    local x, y = c[1], c[2]
    try(x - span - gap, y, 0)
    try(x + 1 + gap, y, 0)
    try(x - math.floor(span / 2), y - 1 - gap, 0.5)
    try(x - math.floor(span / 2), y + 1 + gap, 0.5)
  end
  return best
end

-- where a label fits: the longest run of empty cells in a row, nearest the middle, else beside the
-- biggest piece where nothing else is drawn. Given `busy`, cells under other names or lines, those are
-- not empty, and with no spot left there is no label. Where there is no spot clear of `taken`, one over
-- other outlines will do if `busy` allows it and `over` is set
function R.label_spot(set, text, taken, busy, over)
  local must = not busy
  taken, busy = taken or {}, busy or {}
  local need = #text * R.CHAR + 0.3
  local piece = biggest_piece(set)
  local sx, sy, n, ymin = 0, 0, 0, math.huge
  for _, c in ipairs(piece) do
    sx, sy, n = sx + c[1], sy + c[2], n + 1
    ymin = math.min(ymin, c[2])
  end
  if n == 0 then return nil end
  local mx, my = sx / n, sy / n
  local rows = {}
  for _, c in pairs(set) do
    if c[3] == "fill" and not busy[key(c[1], c[2])] then
      rows[c[2]] = rows[c[2]] or {}
      table.insert(rows[c[2]], c[1])
    end
  end
  local function claim(x0, x1, y)
    for x = x0, x1 do taken[key(x, y)], busy[key(x, y)] = true, true end
  end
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
        best = { x = cx, y = y, w = math.min(w, need), score = score, x0 = xs[i], x1 = xs[j] }
      end
      i = j + 1
    end
  end
  if best then
    claim(best.x0, best.x1, best.y)
    return best.x, best.y, best.w
  end
  local span = math.ceil(need)
  local out = outside_spot(set, piece, span, taken, busy, mx, my, 0)
  for gap = 0, over and not out and 1 or -1 do out = out or outside_spot(set, piece, span, {}, busy, mx, my, gap) end
  if out then
    claim(out.x0, out.x0 + span - 1, out.y)
    return out.x, out.y, need
  end
  if must then return mx, ymin - 1, need end
end

-- R.draw(name, rooms, { fill = {r,g,b,a}, color = {r,g,b,a}, label = text, bridge = n,
--   untagged = true for no name, over = true for a name over other outlines, later = a list that gets the name to draw instead, cells = { [z] = set }, within = { [z] = the cells its name belongs in }, taken and busy = { [z] = cells labels keep off } }): a drawing per piece and one for the name, per area and level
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
    tick()
    local base = "region:" .. name .. ":" .. lv.z .. ":"
    -- also pieces drawn before a reload, which R.drawn no longer lists
    elro.mapdraw.sweep(lv.aid, "^" .. base:gsub("%p", "%%%0"))
    local function add(id, shapes)
      local spec = { z = lv.z, tooltip = opts.label or name, shapes = shapes }
      local isName = id:match(":name$")
      R.specs[id] = isName and spec or nil
      if isName and opts.later then table.insert(opts.later, { lv.aid, id, spec })
      else elro.mapdraw.add(lv.aid, id, spec) end
      made[#made + 1] = { aid = lv.aid, id = id }
    end
    local color = opts.color or { 90, 150, 220, 140 }
    local set = opts.cells and opts.cells[lv.z] or R.cells(lv.rooms, opts.bridge)
    -- a drawing per piece, so each is a label of its own size that the map editor moves alone
    for i, pts in ipairs(R.loops(set)) do
      add(base .. i, { { points = pts, closed = true, under = true, radius = R.RADIUS,
        fill = opts.fill or { 90, 150, 220, 45 }, color = color, width = 0.06 } })
    end
    tick()
    local text = opts.untagged and "" or opts.label or name
    local lx, ly, lw
    if text ~= "" then lx, ly, lw = R.label_spot(opts.within and opts.within[lv.z] or set, text, opts.taken and opts.taken[lv.z], opts.busy and opts.busy[lv.z], opts.over) end
    if lx then
      R.names[name] = R.names[name] or {}
      table.insert(R.names[name], { aid = lv.aid, z = lv.z, x0 = lx - lw / 2, x1 = lx + lw / 2, y = ly, id = base .. "name" })
      local h = 0.35
      add(base .. "name", { { closed = true, under = true, width = 0, text = text,
        points = { lx - lw / 2, ly - h, lx + lw / 2, ly - h, lx + lw / 2, ly + h, lx - lw / 2, ly + h },
        textColor = { color[1], color[2], color[3], 235 } } })
    end
  end
  R.drawn[name] = made
  return made
end

R.names = R.names or {}   -- [name] = where its label is, per level
R.specs = R.specs or {}   -- [drawing id] = what a label's drawing was made from

function R.clear(name)
  for _, s in ipairs(R.names[name] or {}) do R.specs[s.id] = nil end
  R.names[name] = nil
  for _, o in ipairs((R.drawn or {})[name] or {}) do elro.mapdraw.remove(o.aid, o.id) end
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

-- ---- mapborders: each area on a map outlined ----------------

R.PALETTE = {
  { 90, 170, 230 }, { 220, 110, 160 }, { 120, 220, 120 }, { 235, 185, 80 },
  { 170, 130, 230 }, { 90, 210, 200 }, { 230, 130, 90 }, { 200, 200, 120 },
}
R.laid = R.laid or {}   -- [canvas] = how many rooms it had when its outlines were drawn
R.auto = R.auto or {}   -- [canvas] = the region names drawn there
R.floors = R.floors or {}   -- [canvas] = { [first room of a floor off the ground] = its cells }
R.colors = R.colors or {}   -- [canvas] = { [area] = the colour of its outline }

function R.on()
  if R.state == nil then
    local ok, s = pcall(getMapUserData, "elro.borders")
    R.state = not (ok and s == "off")
  end
  -- a tour that keeps the rooms plain has no backdrops either
  return R.state and not (elro.guide and elro.guide.env())
end

local function native() return elro.mapdraw and elro.mapdraw.native() end

local function drop(aid)
  for _, name in ipairs(R.auto[aid] or {}) do R.clear(name) end
  R.auto[aid], R.laid[aid], R.colors[aid], R.floors[aid] = nil, nil, nil, nil
end
R.drop = drop

-- [area] = its place in the palette, kept in the map, so that a new area leaves the others' colours alone
local KEPT = "elro.areaColors"
local function kept_colors()
  if R.kept == nil then
    R.kept = {}
    for a, i in pairs(elro.kv_load(KEPT)) do
      i = tonumber(i)
      if i and R.PALETTE[i] then R.kept[a] = i end
    end
  end
  return R.kept
end

-- a colour per area, no two that touch alike: first those that have one, the largest first, then the
-- new ones, from a place by name
function R.pick_colors(names, groups, cells)
  local owner, touch = {}, {}
  for _, a in ipairs(names) do
    touch[a] = {}
    for z, set in pairs(cells[a]) do
      for k in pairs(set) do owner[z .. ":" .. k] = a end
    end
  end
  for _, a in ipairs(names) do
    tick()
    for z, set in pairs(cells[a]) do
      for _, c in pairs(set) do
        for ox = -1, 1 do
          for oy = -1, 1 do
            local b = owner[z .. ":" .. key(c[1] + ox, c[2] + oy)]
            if b and b ~= a then touch[a][b], touch[b][a] = true, true end
          end
        end
      end
    end
  end
  local order, index, chosen = {}, {}, {}
  for i, a in ipairs(names) do order[i], index[a] = a, i end
  local kept, changed = kept_colors(), false
  table.sort(order, function(a, b)
    if (kept[a] ~= nil) ~= (kept[b] ~= nil) then return kept[a] ~= nil end
    if #groups[a] ~= #groups[b] then return #groups[a] > #groups[b] end
    return a < b
  end)
  for _, a in ipairs(order) do
    local used, first = {}, kept[a] or (index[a] - 1) % #R.PALETTE + 1
    for b in pairs(touch[a]) do if chosen[b] then used[chosen[b]] = true end end
    for step = 0, #R.PALETTE - 1 do
      local i = (first - 1 + step) % #R.PALETTE + 1
      if not used[i] then chosen[a] = i break end
    end
    chosen[a] = chosen[a] or first
  end
  for a, i in pairs(chosen) do
    if kept[a] ~= i then kept[a], changed = i, true end
  end
  if changed then elro.kv_save(KEPT, kept) end
  local out = {}
  for a, i in pairs(chosen) do out[a] = R.PALETTE[i] end
  return out
end

-- ---- the levels above and below ----
-- With Mudlet showing the rooms one level up and down (maplevels), each area's floors there get a faint
-- dashed outline on this level, and the largest a tag that says whose it is and goes there on a click.
function R.levels_on()
  local ok, v = pcall(getConfig, "showUpperLowerLevels")
  return ok and v == true
end

R.GHOST_TAG = 3      -- a floor of fewer rooms has its tooltip only

-- the floor most rooms of a piece belong to; at: [cell] = the floor there
local function floor_in(piece, at)
  local count, best = {}, nil
  for _, c in ipairs(piece) do
    local f = at[key(c[1], c[2])]
    if f then
      count[f] = (count[f] or 0) + 1
      if not best or count[f] > count[best] or count[f] == count[best] and f.rooms[1] < best.rooms[1] then best = f end
    end
  end
  return best
end

-- where a piece is, seen from level z: by its true floor, since one map level can hold floors of many heights
local function side(f, here, dz)
  local low, high
  for _, h in ipairs(f and here or {}) do
    if h.main == f.main then low, high = math.min(low or h.level, h.level), math.max(high or h.level, h.level) end
  end
  if not low then return dz > 0 and "above" or "below" end
  if f.level > high then return "above" elseif f.level < low then return "below" end
  return f.level == 0 and "main floor" or elro.floors.tag(f.level)
end

-- the colour of a piece drawn from another level: light for one above, as a patch one up has, else the
-- area's own. Returns the colour, and whether it is above
function R.faint_color(where, c)
  local up = where == "above" or where:find(" up$") ~= nil
  return up and select(2, elro.floors.paint(1, c)) or c, up
end

-- `cells`: [area][level] = its cells, `floors`: the floors there. Returns the outlines to draw, and the pieces that want a tag
local function ghosts(names, cells, floors)
  local out, tags, levels = {}, {}, {}
  local at, here = {}, {}
  for _, f in ipairs(floors) do
    at[f.z] = at[f.z] or {}
    for _, id in ipairs(f.rooms) do
      local x, y = getRoomCoordinates(id)
      at[f.z][key(x, y)] = f
    end
    local k = f.area .. "\0" .. f.z
    here[k] = here[k] or {}
    table.insert(here[k], f)
  end
  for _, a in ipairs(names) do for z in pairs(cells[a]) do levels[z] = true end end
  local zs = {}
  for z in pairs(levels) do zs[#zs + 1] = z end
  table.sort(zs)
  for _, z in ipairs(zs) do
    for _, dz in ipairs({ -1, 1 }) do
      for _, a in ipairs(names) do
        tick()
        local most
        local sides, by = {}, {}
        for _, piece in ipairs(pieces_of(cells[a][z + dz] or {})) do
          local rooms, set = 0, {}
          for _, c in ipairs(piece) do
            set[key(c[1], c[2])] = c
            if c[3] == "room" then rooms = rooms + 1 end
          end
          local where = side(floor_in(piece, at[z + dz] or {}), here[a .. "\0" .. z], dz)
          local g = { area = a, z = z, dz = dz, set = set, rooms = rooms, where = where }
          if not by[where] then by[where] = {} sides[#sides + 1] = where end
          table.insert(by[where], g)
          if rooms >= R.GHOST_TAG and (not most or rooms > most.rooms) then most = g end
        end
        -- those with the same tooltip together: they become one picture
        for _, where in ipairs(sides) do
          for _, g in ipairs(by[where]) do out[#out + 1] = g end
        end
        tags[#tags + 1] = most
      end
    end
  end
  return out, tags
end

local outline

-- the cells of one area's rooms on one level: the ground's, and each other floor's by itself, so the
-- ground does not run up the stairs. Returns all of them, the ground's, and the floors' by first room
local function area_cells(list, floor_of, blocked)
  local ground, floors, order = {}, {}, {}
  for _, id in ipairs(list) do
    local f = floor_of[id]
    if not f or f.level == 0 then ground[#ground + 1] = id
    else
      local first = f.rooms[1]
      if not floors[first] then floors[first] = {} order[#order + 1] = first end
      table.insert(floors[first], id)
    end
  end
  -- the ground may close round this area's own floors, not round another area's rooms
  local own = {}
  for _, first in ipairs(order) do
    for _, id in ipairs(floors[first]) do
      local x, y = getRoomCoordinates(id)
      own[key(x, y)] = true
    end
  end
  for k in pairs(own) do blocked[k] = nil end
  local base = R.cells(ground, nil, blocked)
  for k in pairs(own) do blocked[k] = true end
  local all, each = {}, {}
  for k, c in pairs(base) do all[k] = c end
  for _, first in ipairs(order) do
    tick()
    each[first] = R.cells(floors[first], nil, blocked)
    for k, c in pairs(each[first]) do all[k], blocked[k] = c, true end
  end
  for k in pairs(all) do blocked[k] = true end
  return all, #ground > 0 and base or all, each
end

-- outline every area on this canvas
function R.show(aid)
  aid = tonumber(aid)
  if not aid or not native() or not R.on() then return end
  local rooms = getAreaRooms(aid) or {}
  local count = 0
  for _ in pairs(rooms) do count = count + 1 end
  if R.laid[aid] == count then return end
  local function draw()
    -- floor patches lie over the outlines, so they are drawn again after them
    if elro.floors then elro.floors.drop(aid) end
    drop(aid)
    -- ones from an earlier session go first too: a number freed later would put a box under an outline
    elro.mapdraw.sweep(aid, "^region:auto:")
    elro.mapdraw.sweep(aid, "^region:floor:")
    R.laid[aid] = count
    outline(aid, rooms)
  end
  -- the boxes of the ways out lie over the outlines
  if elro.transitions and elro.transitions.over then elro.transitions.over(aid, draw) else draw() end
end

-- the lowest room of an outline from another level
local function room_in(rooms, g)
  local best
  for _, id in pairs(rooms) do
    local x, y, z = getRoomCoordinates(id)
    if z == g.z + g.dz and g.set[key(x, y)] and elro.real_area(id) == g.area and (not best or id < best) then best = id end
  end
  return best
end

function outline(aid, rooms)
  local groups, names = {}, {}
  for _, id in pairs(rooms) do
    local a = elro.real_area(id)
    if a then
      if not groups[a] then groups[a] = {} names[#names + 1] = a end
      table.insert(groups[a], id)
    end
  end
  if #names == 0 then return end
  table.sort(names)
  tick()
  R.auto[aid] = {}
  -- by level, every room here and each outline's cells as it is made: an outline keeps off
  -- other areas' rooms and earlier outlines, and labels keep off all of them
  local taken = {}
  local function mark(z, k) taken[z] = taken[z] or {} taken[z][k] = true end
  for _, id in pairs(rooms) do
    local x, y, z = getRoomCoordinates(id)
    mark(z, key(x, y))
  end
  local list = {}
  for _, id in pairs(rooms) do list[#list + 1] = id end
  local floor_of, floors = {}, elro.floors and elro.floors.find and elro.floors.find(list) or {}
  for _, f in ipairs(floors) do
    for _, id in ipairs(f.rooms) do floor_of[id] = f end
  end
  tick()
  local cells, grounds = {}, {}
  R.floors[aid] = {}
  for _, a in ipairs(names) do
    local byZ = {}
    for _, id in ipairs(groups[a]) do
      local _, _, z = getRoomCoordinates(id)
      byZ[z] = byZ[z] or {}
      table.insert(byZ[z], id)
    end
    tick()
    cells[a], grounds[a] = {}, {}
    for z, ids in pairs(byZ) do
      local each
      cells[a][z], grounds[a][z], each = area_cells(ids, floor_of, taken[z])
      for first, set in pairs(each) do R.floors[aid][first] = set end
    end
  end
  -- names keep off rooms and lines
  local ids, busy = {}, {}
  local function mark_busy(z, x, y)
    busy[z] = busy[z] or {}
    busy[z][key(math.floor(x + 0.5), math.floor(y + 0.5))] = true
  end
  for _, id in pairs(rooms) do
    ids[#ids + 1] = id
    local x, y, z = getRoomCoordinates(id)
    mark_busy(z, x, y)
  end
  R.line_cells(ids, mark_busy)
  -- the names after every outline: a label lies over those made before it
  local later = {}
  R.colors[aid] = R.pick_colors(names, groups, cells)
  -- the other levels' outlines first, under everything
  local gname, faint, tags = "auto:" .. aid .. ":levels", {}, {}
  if R.levels_on() then faint, tags = ghosts(names, cells, floors) end
  R.drawn = R.drawn or {}
  R.drawn[gname], R.names[gname] = {}, {}
  table.insert(R.auto[aid], gname)
  local function whose(g) return g.area .. " " .. g.where end
  local n = 0
  local function add_faint(g, id, shapes, more)
    local spec = { z = g.z, shapes = shapes, tooltip = whose(g) .. (more and "\nClick to view" or "") }
    for k, v in pairs(more or {}) do spec[k] = v end
    table.insert(R.drawn[gname], { aid = aid, id = id })
    return spec
  end
  -- one picture for all an area has on that level: the time goes into how many there are
  local shapes = {}
  for i, g in ipairs(faint) do
    tick()
    local after = faint[i + 1]
    local c, up = R.faint_color(g.where, R.colors[aid][g.area])
    for _, pts in ipairs(R.loops(g.set)) do
      shapes[#shapes + 1] = { points = pts, closed = true, under = true, radius = R.RADIUS,
        fill = { c[1], c[2], c[3], up and 30 or 14 }, color = { c[1], c[2], c[3], up and 140 or 110 }, width = 0.04, dash = true }
    end
    if not after or after.area ~= g.area or after.z ~= g.z or after.dz ~= g.dz or after.where ~= g.where then
      n = n + 1
      local id = "region:" .. gname .. ":" .. n
      elro.mapdraw.add(aid, id, add_faint(g, id, shapes))
      shapes = {}
    end
  end
  for _, a in ipairs(names) do
    local c = R.colors[aid][a]
    local name = "auto:" .. aid .. ":" .. a
    -- an area alone on its map is named in the map's title
    R.draw(name, groups[a], { label = a, untagged = #names == 1, taken = taken, busy = busy, over = true,
      cells = cells[a], within = grounds[a], later = later,
      fill = { c[1], c[2], c[3], 50 }, color = { c[1], c[2], c[3], 170 } })
    table.insert(R.auto[aid], name)
  end
  -- their tags last, on what room the names left
  for i, g in ipairs(tags) do
    tick()
    local text, c = whose(g), R.faint_color(g.where, R.colors[aid][g.area])
    taken[g.z], busy[g.z] = taken[g.z] or {}, busy[g.z] or {}
    local x, y, w = R.label_spot(g.set, text, taken[g.z], busy[g.z], true)
    if x then
      local id, h, at = "region:" .. gname .. ":tag" .. i, 0.3, room_in(rooms, g)
      local spec = add_faint(g, id, { { closed = true, under = true, width = 0, text = text,
        points = { x - w / 2, y - h, x + w / 2, y - h, x + w / 2, y + h, x - w / 2, y + h },
        textColor = { c[1], c[2], c[3], 170 } } },
        { clickable = true, onClick = function(button) if button == "LeftButton" and roomExists(at) then centerview(at, false) end end })
      table.insert(R.names[gname], { aid = aid, z = g.z, x0 = x - w / 2, x1 = x + w / 2, y = y, id = id })
      R.specs[id] = spec
      later[#later + 1] = { aid, id, spec }
    end
  end
  for _, l in ipairs(later) do elro.mapdraw.add(l[1], l[2], l[3]) end
end

-- another map is loaded, which has its own setting
function R.forget()
  R.names, R.specs, R.drawn, R.laid, R.auto, R.floors, R.colors = {}, {}, {}, {}, {}, {}, {}
  R.state, R.kept = nil, nil
end

function R.clear_all()
  for aid in pairs(R.auto) do drop(aid) end
  R.laid = {}
  -- also outlines from before a profile reset, on maps not shown since
  if native() then elro.mapdraw.sweep_all("^region:auto:") end
end

function elro.cmd_borders(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    cecho(string.format("\n<green>[elro]: area borders %s. 'mapborders %s' to change it.\n<reset>",
      R.on() and "on" or "off", R.on() and "off" or "on"))
    if not native() then cecho("<grey>  This Mudlet cannot draw them: it needs one that can draw on the map.<reset>\n") end
    return
  end
  R.state = arg == "on"
  pcall(setMapUserData, "elro.borders", arg)
  elro.redraw_round()
  if type(saveMap) == "function" then pcall(saveMap) end
  cecho(R.state and "\n<green>[elro]: area borders ON: each area is outlined, and named on a map that holds several.\n<reset>"
    or "\n<green>[elro]: area borders off.\n<reset>")
end

-- a map coming on screen is elro.canvas_show's; lifts the handler an earlier version left in this session
if R.handler then killAnonymousEventHandler(R.handler) R.handler = nil end
