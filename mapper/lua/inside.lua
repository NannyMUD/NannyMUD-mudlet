-- A walled loop keeps its yard. Where a loop is crossed by its own way out, and that way leads
-- through a yard to a ring around it all, the crossing can sit at either end of the yard: the
-- loop's wall is slid past the yard, so the yard lies inside it. Same crossings, longer walls.
-- Where the shipped hints say so, a room that hangs on the yard side of an inner wall, a balcony,
-- is drawn facing the yard: that wall is slid past the rooms at the way out, and no further.

elro = elro or {}
local each_exit = elro.exits or error("inside.lua: lua/core.lua must be loaded first")

if elro.keepInside == nil then elro.keepInside = true end

local X, Y = 1, 2

local function axis(de) return de[1] == 0 and Y or X end
local function axial(de) return (de[1] == 0) ~= (de[2] == 0) end

-- one entry per joined pair of rooms, and each room's own list of them
local function graph(coord, adj)
  local edges, nb, seen, ids = {}, {}, {}, {}
  for u in pairs(coord) do ids[#ids + 1] = u end
  table.sort(ids)
  for _, u in ipairs(ids) do nb[u] = {} end
  for _, u in ipairs(ids) do
    seen[u] = {}
    for d, v in each_exit(adj[u] or {}) do
      local de = elro.delta[d]
      if coord[v] and v ~= u and de and (de[1] ~= 0 or de[2] ~= 0) and not seen[u][v] and not (seen[v] and seen[v][u]) then
        seen[u][v] = true
        local e = { u = u, v = v, de = de }
        edges[#edges + 1] = e
        nb[u][#nb[u] + 1] = e
        nb[v][#nb[v] + 1] = e
      end
    end
  end
  return edges, nb
end

local function other(e, r) return e.u == r and e.v or e.u end

local function true_line(coord, e)
  local a, b = coord[e.u], coord[e.v]
  return elro.edge_truthful(e.de, b[1] - a[1], b[2] - a[2])
end

local function skewed(coord, e)
  local a, b = coord[e.u], coord[e.v]
  return e.de[1] ~= 0 and e.de[2] ~= 0 and math.abs(b[1] - a[1]) ~= math.abs(b[2] - a[2])
end

-- the straight lines that cross, as { one, the other }
local function crossings(coord, edges)
  local rows, out = {}, {}
  for _, e in ipairs(edges) do
    if axial(e.de) and axis(e.de) == X and true_line(coord, e) then
      local y = coord[e.u][2]
      rows[y] = rows[y] or {}
      table.insert(rows[y], e)
    end
  end
  for _, v in ipairs(edges) do
    if axial(v.de) and axis(v.de) == Y and true_line(coord, v) then
      local x, y1, y2 = coord[v.u][1], coord[v.u][2], coord[v.v][2]
      for y = math.min(y1, y2) + 1, math.max(y1, y2) - 1 do
        for _, h in ipairs(rows[y] or {}) do
          local x1, x2 = coord[h.u][1], coord[h.v][1]
          if x > math.min(x1, x2) and x < math.max(x1, x2) then out[#out + 1] = { h, v } ; out[#out + 1] = { v, h } end
        end
      end
    end
  end
  return out
end

-- Walk everything reached from `root` without the line `banned`. Returns when each room was
-- reached, how many rooms lie beyond it, and the bridges as { near room, far room, line }.
local function walk(root, nb, banned)
  local tin, low, size, n, bridges = { [root] = 1 }, { [root] = 1 }, { [root] = 1 }, 1, {}
  local stack = { { root, nil, 0 } }
  while #stack > 0 do
    local top = stack[#stack]
    local r, via = top[1], top[2]
    top[3] = top[3] + 1
    local e = nb[r][top[3]]
    if not e then
      stack[#stack] = nil
      local up = stack[#stack]
      if up then
        local p = up[1]
        size[p] = size[p] + size[r]
        if low[r] < low[p] then low[p] = low[r] end
        if low[r] > tin[p] then bridges[#bridges + 1] = { p, r, via } end
      end
    elseif e ~= via and e ~= banned then
      local s = other(e, r)
      if tin[s] then
        if tin[s] < low[r] then low[r] = tin[s] end
      else
        n = n + 1
        tin[s], low[s], size[s] = n, n, 1
        stack[#stack + 1] = { s, e, 0 }
      end
    end
  end
  return tin, size, bridges
end

-- The straight wall `e` is part of, as its rooms and the two corners, both turning towards `sign`
-- on the other axis; nil when something else hangs on it.
local function wall(coord, nb, e, sign)
  local along = axis(e.de)
  local rooms, ends = { [e.u] = true, [e.v] = true }, {}
  for _, start in ipairs({ e.u, e.v }) do
    local r, from = start, e
    while true do
      if #nb[r] ~= 2 then return nil end
      local nx = nb[r][1] == from and nb[r][2] or nb[r][1]
      if not axial(nx.de) then return nil end
      local s = other(nx, r)
      if axis(nx.de) ~= along then
        local o = 3 - along
        if (coord[s][o] - coord[r][o]) * sign <= 0 then return nil end
        ends[#ends + 1] = coord[r][along]
        break
      end
      if rooms[s] then return nil end
      rooms[s], r, from = true, s, nx
    end
  end
  return rooms, math.min(ends[1], ends[2]), math.max(ends[1], ends[2])
end

-- do the lines among `far` rooms lie on all four sides of the point p?
local function around(coord, edges, far, p)
  local hit = {}
  for _, e in ipairs(edges) do
    if far(e.u) and far(e.v) then
      local a, b = coord[e.u], coord[e.v]
      for o = 1, 2 do
        local c = 3 - o
        if math.min(a[c], b[c]) <= p[c] and math.max(a[c], b[c]) >= p[c] then
          if math.min(a[o], b[o]) > p[o] then hit[o] = true end
          if math.max(a[o], b[o]) < p[o] then hit[-o] = true end
        end
      end
    end
  end
  return hit[1] and hit[-1] and hit[2] and hit[-2]
end

local function no_worse(old, new, edges)
  for _, e in ipairs(edges) do
    if true_line(old, e) and not true_line(new, e) then return false end
    if skewed(new, e) and not skewed(old, e) then return false end
  end
  local _, o1, r1, x1 = elro.count_defects(old, old, edges)
  local _, o2, r2, x2 = elro.count_defects(new, new, edges)
  return o2 <= o1 and r2 <= r1 and x2 <= x1
end

-- `way` when it is the only way out of the loop `hit` is in: its end at the loop, its other end,
-- the axis it runs on and the sign that leads to the loop
local function way_out(coord, nb, way, hit)
  local side = walk(way.u, nb, way)
  if side[way.v] then return nil end
  local p, q = way.v, way.u
  if side[hit.u] then p, q = way.u, way.v end
  local o = axis(way.de)
  return p, q, o, coord[p][o] > coord[q][o] and 1 or -1
end

-- the way on from the yard to the ring: the last one there is, so the yard is all of it.
-- Returns its near room, its far room and which rooms lie beyond it.
local function to_ring(coord, edges, p, o, sign, tin, size, bridges)
  local best
  for _, b in ipairs(bridges) do
    local k, a, e = b[1], b[2], b[3]
    if size[a] >= 4 and axial(e.de) and axis(e.de) == o and (coord[k][o] - coord[a][o]) * sign > 0
        and (not best or size[a] < size[best[2]]) then
      local t1, t2 = tin[a], tin[a] + size[a] - 1
      local function far(r) return tin[r] and tin[r] >= t1 and tin[r] <= t2 end
      if around(coord, edges, far, coord[p]) then best = { k, a, far } end
    end
  end
  if best then return best[1], best[2], best[3] end
end

-- The wall that `way` crosses, moved to the far end of the yard: new positions, or nil.
local function slide(coord, edges, nb, way, hit)
  local p, q, o, sign = way_out(coord, nb, way, hit)
  if not p then return nil end
  local c = 3 - o
  local rooms, lo, hi = wall(coord, nb, hit, sign)
  if not rooms then return nil end
  local tin, size, bridges = walk(q, nb, way)
  -- only the outermost wall goes round the yard: none of the loop's own lies beyond it
  local row, mid = coord[hit.u][o], coord[p][c]
  for _, e in ipairs(edges) do
    local u, v = coord[e.u], coord[e.v]
    if not tin[e.u] and not tin[e.v] and (u[o] - row) * sign < 0 and math.min(u[c], v[c]) <= mid and math.max(u[c], v[c]) >= mid then
      return nil
    end
  end
  local k, a, far = to_ring(coord, edges, p, o, sign, tin, size, bridges)
  if not k then return nil end
  local yard, nr, ne, ymin, ymax = {}, 0, 0, math.huge, -math.huge
  for r in pairs(tin) do
    if not far(r) then
      yard[r], nr = true, nr + 1
      ymin, ymax = math.min(ymin, coord[r][c]), math.max(ymax, coord[r][c])
    end
  end
  for _, e in ipairs(edges) do if yard[e.u] and yard[e.v] then ne = ne + 1 end end
  if ne < nr then return nil end                             -- a passage, not a yard

  local wideLo, wideHi = math.max(0, lo - ymin + 1), math.max(0, ymax - hi + 1)
  local at = coord[k][o]
  local gap = (at - coord[a][o]) * sign
  -- a free row there is, or else one made next to the yard
  for i = 1, gap do
    local open = i == gap
    local new = {}
    for r, pos in pairs(coord) do
      local n = { pos[1], pos[2] }
      if open and (n[o] - at) * sign >= 0 then n[o] = n[o] + sign end
      if not yard[r] then
        if pos[c] <= lo then n[c] = n[c] - wideLo elseif pos[c] >= hi then n[c] = n[c] + wideHi end
      end
      if rooms[r] then n[o] = open and at or at - i * sign end
      new[r] = n
    end
    if no_worse(coord, new, edges) then return new end
  end
end

-- How far each room moves along axis `c` so that the rooms from `edge` outwards are `by` further out,
-- or nearer when it is negative.
-- whole: all of them. Else only those within `span` on the other axis and what they push or pull
-- along. nil when a kept room would have to move.
local function widen(coord, nb, keep, c, edge, by, out, span, whole)
  local set, queue = {}, {}
  if by == 0 then return set end
  local o = 3 - c
  for r, p in pairs(coord) do
    if not keep[r] and (p[c] - edge) * out >= 0 and (whole or (p[o] >= span[1] and p[o] <= span[2])) then
      set[r] = by * out ; queue[#queue + 1] = r
    end
  end
  if whole then return set end
  local dir, step = by > 0 and out or -out, math.abs(by)
  while #queue > 0 do
    local r = table.remove(queue)
    for _, e in ipairs(nb[r]) do
      local t = other(e, r)
      local ahead = (coord[t][c] - coord[r][c]) * dir
      if not set[t] and (not axial(e.de) or axis(e.de) == o or (ahead > 0 and ahead <= step)) then
        if keep[t] then return nil end
        set[t] = by * out ; queue[#queue + 1] = t
      end
    end
  end
  return set
end

-- is this room in an area listed as having such a balcony? No exit tells one from a closet.
local function listed(r)
  local h = elro.shipped()
  return h and h.overlook and h.overlook[elro.real_area(r)]
end

-- An inner wall that `way` crosses, with a room hanging on its yard side, moved past the rooms
-- between the loop and the yard: new positions, or nil.
local function overlook(coord, edges, nb, way, hit)
  if not listed(hit.u) then return nil end
  local p, q, o, sign = way_out(coord, nb, way, hit)
  if not p then return nil end
  local c = 3 - o
  -- the lines of the loop's side that only lead to a dead end, and the rooms beyond each
  local tin, size, bridges = walk(p, nb, way)
  local dead = {}
  for _, b in ipairs(bridges) do dead[b[3]] = b[2] end
  if dead[hit] then return nil end
  local row, move, lo, hi, faces = coord[hit.u][o], {}, math.huge, -math.huge, false
  local queue = { hit.u, hit.v }
  move[hit.u], move[hit.v] = true, true
  while #queue > 0 do
    local r = table.remove(queue)
    lo, hi = math.min(lo, coord[r][c]), math.max(hi, coord[r][c])
    local turns = false
    for _, e in ipairs(nb[r]) do
      local t = other(e, r)
      if dead[e] then
        if (coord[t][o] - row) * sign < 0 then faces = true end
      elseif not axial(e.de) then return nil
      elseif axis(e.de) == o then
        if (coord[t][o] - row) * sign <= 0 then return nil end
        turns = true
      elseif not move[t] then move[t] = true ; queue[#queue + 1] = t end
    end
    if turns and r ~= hit.u and r ~= hit.v then
      -- a wall ends where it turns
      for _, e in ipairs(nb[r]) do
        if not dead[e] and axis(e.de) == c and not move[other(e, r)] then return nil end
      end
    end
  end
  if not faces then return nil end
  local hung = {}
  for e, t in pairs(dead) do
    if move[other(e, t)] then hung[#hung + 1] = t end
  end
  for _, t in ipairs(hung) do
    for r, n in pairs(tin) do if n >= tin[t] and n < tin[t] + size[t] then move[r] = true end end
  end

  -- the rooms at the way out: up to the first yard, holding no loop
  local tin2, size2, bridges2 = walk(q, nb, way)
  local _, _, far = to_ring(coord, edges, p, o, sign, tin2, size2, bridges2)
  if not far then return nil end
  local k, a
  for _, b in ipairs(bridges2) do
    local e = b[3]
    if axial(e.de) and axis(e.de) == o and not far(b[1]) and not far(b[2]) and (coord[b[1]][o] - coord[b[2]][o]) * sign > 0
        and size2[b[2]] >= 4 and (not k or size2[b[2]] < size2[a]) then
      local t1, t2, nr, ne = tin2[b[2]], tin2[b[2]] + size2[b[2]] - 1, 0, 0
      local function near(r) return tin2[r] and (tin2[r] < t1 or tin2[r] > t2) end
      for r in pairs(tin2) do if near(r) then nr = nr + 1 end end
      for _, x in ipairs(edges) do if near(x.u) and near(x.v) then ne = ne + 1 end end
      if ne < nr then k, a = b[1], b[2] end
    end
  end
  if not k then return nil end
  local t1, t2, cmin, cmax = tin2[a], tin2[a] + size2[a] - 1, math.huge, -math.huge
  for r, n in pairs(tin2) do
    if n < t1 or n > t2 then cmin, cmax = math.min(cmin, coord[r][c]), math.max(cmax, coord[r][c]) end
  end
  local wideLo, wideHi = math.max(0, lo - cmin + 1), math.max(0, cmax - hi + 1)
  local deep = 0
  for r in pairs(move) do deep = math.max(deep, (row - coord[r][o]) * sign) end
  local at = coord[k][o]
  local open = math.max(0, deep + 1 - ((at - coord[a][o]) * sign - 1))
  local to = coord[a][o] + sign * (deep + 1)
  local keep, span = {}, { math.huge, -math.huge }
  for r in pairs(tin2) do if not far(r) then keep[r] = true end end
  for r in pairs(tin) do span[1], span[2] = math.min(span[1], coord[r][o]), math.max(span[2], coord[r][o]) end
  for _, whole in ipairs({ true, false }) do
    local left = widen(coord, nb, keep, c, lo, wideLo, -1, span, whole)
    local right = widen(coord, nb, keep, c, hi, wideHi, 1, span, whole)
    local new = {}
    for r, pos in pairs(left and right and coord or {}) do
      local n = { pos[1], pos[2] }
      if move[r] then n[o] = pos[o] - row + to
      elseif (pos[o] - at) * sign >= 0 then n[o] = pos[o] + sign * open end
      n[c] = pos[c] + (left[r] or 0) + (right[r] or 0)
      new[r] = n
    end
    if next(new) and no_worse(coord, new, edges) then return new end
  end
end

-- A moved wall leaves its old rows empty: close those within the loop, one at a time.
local function close_up(coord, edges, nb, way, hit)
  local p, _, o = way_out(coord, nb, way, hit)
  if not p then return end
  local c = 3 - o
  local lo, hi = { math.huge, math.huge }, { -math.huge, -math.huge }
  for r in pairs(walk(p, nb, way)) do
    for i = 1, 2 do lo[i], hi[i] = math.min(lo[i], coord[r][i]), math.max(hi[i], coord[r][i]) end
  end
  for row = hi[o] - 1, lo[o] + 1, -1 do
    local used = false
    for _, pos in pairs(coord) do
      if pos[o] == row and pos[c] >= lo[c] and pos[c] <= hi[c] then used = true break end
    end
    if not used then
      elro.bg_tick("keep-inside")
      local set = widen(coord, nb, {}, o, row + 1, -1, 1, { lo[c], hi[c] })
      local new = {}
      for r, pos in pairs(coord) do
        new[r] = { pos[1], pos[2] }
        new[r][o] = pos[o] + (set[r] or 0)
      end
      if no_worse(coord, new, edges) then for r, pos in pairs(new) do coord[r] = pos end end
    end
  end
end

-- `coord` is one laid-out piece; positions are changed in place. Returns how many walls moved.
function elro.keep_inside(coord, adj)
  if elro.keepInside == false then return 0 end
  local edges, nb = graph(coord, adj)
  local moved = 0
  for _ = 1, 4 do
    local new, at
    for _, x in ipairs(crossings(coord, edges)) do
      elro.bg_tick("keep-inside")
      new, at = slide(coord, edges, nb, x[1], x[2]), x
      if new then break end
    end
    for _, x in ipairs(new and {} or crossings(coord, edges)) do
      new, at = overlook(coord, edges, nb, x[1], x[2]), x
      if new then break end
    end
    if not new then break end
    for r, p in pairs(new) do coord[r] = p end
    close_up(coord, edges, nb, at[1], at[2])
    moved = moved + 1
    elro.step_snap(coord, "a wall slid past its yard")
  end
  return moved
end
