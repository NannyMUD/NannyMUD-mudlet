-- Typed-exit docking: after the vertical pass, bring the two groups a recorded special exit
-- joins next to each other, when they fit. Loaded after vert.lua (reads elro.vert_foot).

elro = elro or {}
local vert_foot = elro.vert_foot or error("special.lua: lua/vert.lua must be loaded first")
local G_ = elro.g or error("special.lua: lua/geom.lua must be loaded first")
local seg_cross_strict = G_.seg_cross_strict

-- Offsets tried for the child's exit room, relative to the anchor room, nearest first, as far
-- as the dotted line is drawn. None is a compass direction or a 45 (a typed exit has no
-- direction, and the geometry must not claim one) and none is the 1:2 / 2:1 of a vertical dock.
local OFFSETS
local function all_offsets()
  local reach = elro.specialMaxDraw or 12
  if OFFSETS and OFFSETS.reach == reach then return OFFSETS end
  OFFSETS = { reach = reach }
  for x = -reach, reach do
    for y = -reach, reach do
      local ax, ay = math.abs(x), math.abs(y)
      if x ~= 0 and y ~= 0 and ax ~= ay and ax ~= 2 * ay and ay ~= 2 * ax then OFFSETS[#OFFSETS + 1] = { x, y, math.max(ax, ay) } end
    end
  end
  table.sort(OFFSETS, function(a, b)
    if a[3] ~= b[3] then return a[3] < b[3] end
    local la, lb = a[1] * a[1] + a[2] * a[2], b[1] * b[1] + b[2] * b[2]
    if la ~= lb then return la < lb end
    if a[1] ~= b[1] then return a[1] > b[1] end
    return a[2] > b[2]
  end)
  return OFFSETS
end

-- The recorded pairs (from elro.smap) whose two rooms lie in different groups.
local function candidates(groupOf)
  if elro.smap == nil then elro.load_smap() end
  local out, seen = {}, {}
  local keys = {}
  for k in pairs(elro.smap or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local a, b = string.match(k, "^(%d+):(%d+)$")
    a, b = tonumber(a), tonumber(b)
    if a and b and groupOf[a] and groupOf[b] and groupOf[a] ~= groupOf[b] then
      local key = math.min(a, b) .. ":" .. math.max(a, b)
      if not seen[key] then seen[key] = true ; out[#out + 1] = { a = a, b = b } end
    end
  end
  return out
end

local function fits(G, foot, dx, dy)
  if foot.minx + dx <= G.maxx and foot.maxx + dx >= G.minx
     and foot.miny + dy <= G.maxy and foot.maxy + dy >= G.miny then
    for i = 1, #foot.cell do
      local c = foot.cell[i]
      local key = (c[1] + dx) .. ":" .. (c[2] + dy)
      if G.cell[key] or G.ecell[key] then return false end
    end
    for i = 1, #foot.ecell do
      local c = foot.ecell[i]
      if G.cell[(c[1] + dx) .. ":" .. (c[2] + dy)] then return false end
    end
  end
  return true
end

local CLEAR = 0.37            -- how near the middle of a room the dotted line may pass, in cells

-- The dotted line is drawn straight from the anchor to the exit room: past every room of both groups.
-- Returns how many edges it crosses, or nil when a room is in the way.
-- `behind`: it may run behind rooms; how many is returned as well.
local function run_clear(G, foot, dx, dy, ax, ay, tx, ty, behind)
  local hidden = 0
  local mine = {}
  for i = 1, #foot.cell do
    local c = foot.cell[i]
    mine[(c[1] + dx) .. ":" .. (c[2] + dy)] = true
  end
  local ddx, ddy = tx - ax, ty - ay
  local steep = math.abs(ddy) > math.abs(ddx)
  local n = math.max(math.abs(ddx), math.abs(ddy))
  local near = CLEAR * math.sqrt(ddx * ddx + ddy * ddy) / n   -- the same distance along one axis
  for i = 1, n - 1 do
    local x = steep and ax + ddx * i / n or ax + (ddx > 0 and i or -i)
    local y = steep and ay + (ddy > 0 and i or -i) or ay + ddy * i / n
    local v = steep and x or y
    for c = math.floor(v), math.floor(v) + 1 do
      if math.abs(c - v) < near then
        local k = steep and (c .. ":" .. y) or (x .. ":" .. c)
        if G.cell[k] or mine[k] then
          if not behind then return nil end
          hidden = hidden + 1
        end
      end
    end
  end
  local crossed = 0
  for i = 1, #G.seg do
    local e = G.seg[i]
    if seg_cross_strict(ax, ay, tx, ty, e[1], e[2], e[3], e[4]) then crossed = crossed + 1 end
  end
  for i = 1, #foot.seg do
    local e = foot.seg[i]
    if seg_cross_strict(ax, ay, tx, ty, e[1] + dx, e[2] + dy, e[3] + dx, e[4] + dy) then crossed = crossed + 1 end
  end
  return crossed, hidden
end

local CROSSING = 2            -- a crossed edge counts as this many cells of line
local BLOCKED = 6             -- as does a room in the way, where one may be

-- How open the slot is: free cells in the 5x5 around the exit room's landing, so a group
-- goes to the anchor's open side and not into the first hole that fits.
local function openness(G, tx, ty)
  local n = 0
  for x = tx - 2, tx + 2 do
    for y = ty - 2, ty + 2 do
      local k = x .. ":" .. y
      if not G.cell[k] and not G.ecell[k] then n = n + 1 end
    end
  end
  return n
end

local function level(r) return elro._vertZ and elro._vertZ[r] or 0 end

-- Occupancy kept per level: a floor stacked above or below blocks nothing on this one.
-- G.lv[z] holds the level's cells, edge cells and edges; returns the footprints by level.
local function rebuild(G, adj)
  local rooms, byZ = {}, {}
  for r in pairs(G.coord) do rooms[#rooms + 1] = r end
  table.sort(rooms)
  for _, r in ipairs(rooms) do
    local z = level(r)
    byZ[z] = byZ[z] or { rooms = {}, lc = {} }
    table.insert(byZ[z].rooms, r)
    byZ[z].lc[r] = G.coord[r]
  end
  G.lv, G.rooms = {}, rooms
  local feet = {}
  for z, B in pairs(byZ) do
    local f = vert_foot(B.rooms, B.lc, adj)
    local L = { cell = {}, ecell = {}, seg = f.seg, minx = f.minx, miny = f.miny, maxx = f.maxx, maxy = f.maxy }
    for _, c in ipairs(f.cell) do L.cell[c[1] .. ":" .. c[2]] = true end
    for _, c in ipairs(f.ecell) do L.ecell[c[1] .. ":" .. c[2]] = true end
    G.lv[z], feet[z] = L, f
  end
  return feet
end

-- every level of the moved group, shifted by dz, clear of the anchor group's same level
local function fits_all(G, feet, dx, dy, dz)
  for z, foot in pairs(feet) do
    local L = G.lv[z + dz]
    if L and not fits(L, foot, dx, dy) then return false end
  end
  return true
end

local function merge(G, H, dx, dy, dz)
  for r, p in pairs(H.coord) do
    G.coord[r] = { p[1] + dx, p[2] + dy }
    elro._vertZ = elro._vertZ or {}
    elro._vertZ[r] = level(r) + dz
  end
end

-- Dock groups joined by a typed exit, the pairs in the order given. The smaller group moves, its
-- exit room placed at the nearest free offset from the anchor. Returns the new list, the pairs
-- declined (both groups stay where they were) and how many docked.
local function dock_all(groups, adj, pairs_, behind)
  local groupOf = {}
  for gi, G in ipairs(groups) do for r in pairs(G.coord) do groupOf[r] = gi end end
  local offsets, alive, ndock = all_offsets(), {}, 0
  for gi in ipairs(groups) do alive[gi] = true end
  local footOf = {}
  for gi, G in ipairs(groups) do footOf[gi] = rebuild(G, adj) end
  -- true when it is declined
  local function dock(p)
    local ga, gb = groupOf[p.a], groupOf[p.b]
    if ga ~= gb then
      -- the smaller group moves; ties to the higher index, so the order is total
      local big, small, bigRoom, smallRoom = ga, gb, p.a, p.b
      local na, nb = #groups[ga].rooms, #groups[gb].rooms
      if nb > na or (nb == na and gb < ga) then
        big, small, bigRoom, smallRoom = gb, ga, p.b, p.a
      end
      local G, H = groups[big], groups[small]
      -- a typed exit has no direction: the exit room lands on the anchor's level
      local dz = level(bigRoom) - level(smallRoom)
      -- all the typed exits between these two groups that end up on one level
      local ways = {}
      for _, q in ipairs(pairs_) do
        local br, r = q.a, q.b
        if groupOf[br] ~= big then br, r = r, br end
        if groupOf[br] == big and groupOf[r] == small and level(br) == level(r) + dz then
          ways[#ways + 1] = { at = G.coord[br], to = H.coord[r], L = G.lv[level(br)], foot = footOf[small][level(r)] }
        end
      end
      -- the lines of all of them, crossings counted in; nil when `first` itself has no clear line
      local function cost_of(first, dx, dy, best)
        local cost = 0
        for i = 0, #ways do
          local w = i == 0 and first or ways[i]
          if i == 0 or w ~= first then
            local tx, ty = w.to[1] + dx, w.to[2] + dy
            local crossed, hidden = run_clear(w.L, w.foot, dx, dy, w.at[1], w.at[2], tx, ty, behind)
            if not crossed and i == 0 then return nil end
            cost = cost + math.max(math.abs(tx - w.at[1]), math.abs(ty - w.at[2]))
                 + (crossed and CROSSING * crossed + BLOCKED * hidden or BLOCKED)
            if best and cost > best then return nil end
          end
        end
        return cost
      end
      -- the place with the least of it; of those as good, the most open
      local placed, best, bestOpen
      for _, w in ipairs(ways) do
        for _, o in ipairs(offsets) do
          if best and o[3] > best then break end
          local tx, ty = w.at[1] + o[1], w.at[2] + o[2]
          local dx, dy = tx - w.to[1], ty - w.to[2]
          local cost = fits_all(G, footOf[small], dx, dy, dz) and cost_of(w, dx, dy, best)
          if cost then
            local open = openness(w.L, tx, ty)
            if not best or cost < best or open > bestOpen then placed, best, bestOpen = { dx, dy, o }, cost, open end
          end
        end
      end
      if placed then
        merge(G, H, placed[1], placed[2], dz)
        for r in pairs(H.coord) do groupOf[r] = big end
        alive[small] = false
        footOf[big] = rebuild(G, adj)
        ndock = ndock + 1
        elro.tr(string.format("special: %d <-> %d -- group of %d docked at (%d,%d), ring %d",
          bigRoom, smallRoom, #H.rooms, placed[3][1], placed[3][2], placed[3][3]))
      else
        elro.tr(string.format("special: %d <-> %d DECLINED -- no room within ring %d",
          bigRoom, smallRoom, offsets[#offsets][3]))
        return true
      end
    end
  end
  local left = {}
  for _, p in ipairs(pairs_) do if dock(p) then left[#left + 1] = p end end
  local declined = {}
  for _, p in ipairs(left) do if groupOf[p.a] ~= groupOf[p.b] then declined[#declined + 1] = p end end
  local out = {}
  for gi, G in ipairs(groups) do if alive[gi] then out[#out + 1] = G end end
  return out, declined, ndock
end

-- dock_all writes into the groups and the levels; a second go needs them as they were
local function copy(groups)
  local out, levels = {}, {}
  for gi, G in ipairs(groups) do
    local c = {}
    for r, p in pairs(G.coord) do c[r] = p end
    out[gi] = setmetatable({ coord = c }, { __index = G })
  end
  for r, z in pairs(elro._vertZ or {}) do levels[r] = z end
  return out, levels
end

-- Groups joined by typed exits, docked; `groups` is what vert_assemble returned (or one per
-- component). When some are left over, all of it is done again with those first, and what is
-- left after that is docked with its line behind rooms.
function elro.special_assemble(groups, adj)
  if elro.specialDock == false or not groups or #groups < 2 then return groups end
  local groupOf = {}
  for gi, G in ipairs(groups) do for r in pairs(G.coord) do groupOf[r] = gi end end
  local pairs_ = candidates(groupOf)
  if #pairs_ == 0 then return groups end
  local again, levels = copy(groups)
  local out, declined, ndock = dock_all(groups, adj, pairs_)
  if #declined > 0 and ndock > 0 then
    local first, order = {}, {}
    for _, p in ipairs(declined) do first[p] = true ; order[#order + 1] = p end
    for _, p in ipairs(pairs_) do if not first[p] then order[#order + 1] = p end end
    local kept = elro._vertZ
    elro._vertZ = levels
    local out2, declined2, ndock2 = dock_all(again, adj, order)
    if #out2 < #out then out, declined, ndock = out2, declined2, ndock2 else elro._vertZ = kept end
  end
  -- a way out of the middle of a grid has no clear line anywhere
  if #declined > 0 then
    local more
    out, declined, more = dock_all(out, adj, declined, true)
    ndock = ndock + more
  end
  elro._specialDock = { pairs = #pairs_, docked = ndock, declined = #declined,
                        before = #groups, after = #out }
  elro.tr(string.format("special: %d pair(s) across groups -- %d docked, %d declined; %d group(s) -> %d",
    #pairs_, ndock, #declined, #groups, #out))
  return out
end
