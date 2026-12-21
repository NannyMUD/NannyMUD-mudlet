-- mapoverview: every area placed beside the doors that lead into it, read from the map's exits,
-- and drawn as one picture of the world.
local O = elro.overview or {}
elro.overview = O

local STEP = {
  north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 },
  northeast = { 1, 1 }, northwest = { -1, 1 }, southeast = { 1, -1 }, southwest = { -1, -1 },
}
-- Exits with no way across the land: a door all the same, placed wherever there is room
local VAGUE = { up = true, down = true, ["in"] = true, out = true }
-- Cells between a door and the room it leads to
O.GAP = O.GAP or 1
-- Cells between the mainland and a group's panel, and between panels; a panel's title above it
O.PANEL = O.PANEL or 12
O.TITLE = O.TITLE or 4
-- The root's steps are the long ones across the land, an area's the short ones inside it
O.STRETCH = O.STRETCH or 3
-- A door whose two rooms end up further apart than this many cells is drawn as a dotted guide
O.LONG = O.LONG or 2
-- A named way longer than this many cells is not drawn
O.FAR = O.FAR or 12
-- An area wider or taller than this many cells is only marked beside its doors, drawn in a panel
O.BIG = O.BIG or 30
-- Times every area is lifted and placed again once its neighbours stand
O.PASSES = O.PASSES or 3
-- The index: a box's width in cells per letter of its name, and the world's stretch there
O.LETTER = O.LETTER or 0.9
O.INDEX_STRETCH = O.INDEX_STRETCH or 2
-- Ids of an area's further pieces: the area's own id plus this, times the piece's number
local SPLIT = 1000000

-- The game's one room for every place it leaves unmapped: exits into it say nothing about where
function O.standin(r)
  local name = type(getRoomName) == "function" and getRoomName(r)
  return type(name) == "string" and name:lower():match("^%s*off the map%s*$") ~= nil
end

-- Areas set apart by hand ('mapoverview apart'), each the start of a group of its own: their names,
-- one per line, kept in the map
local APART_KEY = "elro.overview.apart"
function O.apart_names()
  local raw = type(getMapUserData) == "function" and getMapUserData(APART_KEY) or ""
  local t = {}
  for name in tostring(raw or ""):gmatch("[^\n]+") do t[#t + 1] = name end
  return t
end
function O.apart_ids()
  local ids, table_ = {}, getAreaTable() or {}
  for _, name in ipairs(O.apart_names()) do
    if table_[name] then ids[table_[name]] = true end
  end
  return ids
end
-- Sets the area apart (on) or back (not on); the area's name as the map has it and whether that
-- changed anything, or nil and why
function O.set_apart(query, on)
  local q = query:lower()
  local exact, partial = nil, {}
  for name in pairs(getAreaTable() or {}) do
    if name:lower() == q then exact = name elseif name:lower():find(q, 1, true) then partial[#partial + 1] = name end
  end
  local name = exact or (#partial == 1 and partial[1])
  if not name then
    table.sort(partial)
    return nil, #partial == 0 and ("no area matches '" .. query .. "'")
      or ("'" .. query .. "' matches " .. table.concat(partial, ", ", 1, math.min(#partial, 8)))
  end
  local kept, was = {}, false
  for _, n in ipairs(O.apart_names()) do if n == name then was = true else kept[#kept + 1] = n end end
  if on then kept[#kept + 1] = name end
  if type(setMapUserData) == "function" then setMapUserData(APART_KEY, table.concat(kept, "\n")) end
  return name, was ~= on
end

local function say(s) cecho("\n<green>[elro]: " .. s .. "\n<reset>") end

local function median(t)
  table.sort(t)
  local n = #t
  if n % 2 == 1 then return t[(n + 1) / 2] end
  return (t[n / 2] + t[n / 2 + 1]) / 2
end

-- The rooms of a sorted list in the pieces that exits inside it join, either way; largest first
local function components(list)
  local adj = {}
  for _, r in ipairs(list) do adj[r] = {} end
  for _, r in ipairs(list) do
    for _, d in pairs(getRoomExits(r) or {}) do
      if adj[d] then
        adj[r][#adj[r] + 1] = d
        adj[d][#adj[d] + 1] = r
      end
    end
  end
  local seen, pieces = {}, {}
  for _, r in ipairs(list) do
    if not seen[r] then
      local piece, stack = {}, { r }
      seen[r] = true
      while #stack > 0 do
        local c = table.remove(stack)
        piece[#piece + 1] = c
        for _, d in ipairs(adj[c]) do
          if not seen[d] then seen[d] = true ; stack[#stack + 1] = d end
        end
      end
      table.sort(piece)
      pieces[#pieces + 1] = piece
    end
  end
  table.sort(pieces, function(a, b)
    if #a ~= #b then return #a > #b end
    return a[1] < b[1]
  end)
  return pieces
end

-- Every area's offset from its own coordinates into the world's. An area whose rooms fall apart
-- into pieces reached from different places is split, each piece placed on its own. how[id] is
-- "door" when placed from the root, "group" when in a group of its own, nil when nothing reaches it.
function O.build(rootName, index)
  local areaNames = getAreaTableSwap() or {}
  local rootId = (getAreaTable() or {})[rootName or "world"]
  if not rootId then return nil, "no area named '" .. (rootName or "world") .. "'" end
  local areaRooms, areaOf, pos = {}, {}, {}
  local aids = {}
  for aid in pairs(areaNames) do
    aids[#aids + 1] = aid
    local list = {}
    for _, r in pairs(getAreaRooms(aid) or {}) do
      if not O.standin(r) then
        list[#list + 1] = r
        areaOf[r] = aid
        local x, y = getRoomCoordinates(r)
        pos[r] = { x or 0, y or 0 }
      end
    end
    table.sort(list)
    areaRooms[aid] = list
  end
  table.sort(aids)
  -- Only the root's largest piece: a loose one (a teleport arrival, a folded cluster) has no place
  -- relative to it, so it is left out and nothing is placed from it
  local kept = components(areaRooms[rootId])[1] or {}
  local keep = {}
  for _, r in ipairs(kept) do keep[r] = true end
  for _, r in ipairs(areaRooms[rootId]) do
    if not keep[r] then areaOf[r], pos[r] = nil, nil end
  end
  areaRooms[rootId] = kept

  -- Each room's ways out, to rooms the picture has, in a fixed order
  local outs = {}
  for r in pairs(areaOf) do
    local t = {}
    for dir, d in pairs(getRoomExits(r) or {}) do
      if areaOf[d] then t[#t + 1] = { d = d, step = STEP[dir] or (VAGUE[dir] and { 0, 0 }), cmd = not STEP[dir] and not VAGUE[dir] and dir or nil, key = dir } end
    end
    if type(getSpecialExitsSwap) == "function" then
      for cmd, d in pairs(getSpecialExitsSwap(r) or {}) do
        d = tonumber(d)
        if d and areaOf[d] then t[#t + 1] = { d = d, cmd = cmd, key = cmd } end
      end
    end
    table.sort(t, function(a, b)
      if a.d ~= b.d then return a.d < b.d end
      return a.key < b.key
    end)
    outs[r] = t
  end

  -- Split areas. A piece another area leads into stands alone; one without goes with the piece a
  -- named way inside the area joins it to, or else with the largest
  local outward, joins = {}, {}
  for _, aid in ipairs(aids) do
    for _, r in ipairs(areaRooms[aid]) do
      for _, o in ipairs(outs[r]) do
        if areaOf[o.d] ~= aid then outward[o.d] = true
        elseif o.cmd then joins[#joins + 1] = { r, o.d } end
      end
    end
  end
  local base, names = {}, {}
  for _, aid in ipairs(aids) do
    base[aid], names[aid] = aid, areaNames[aid]
    local pieces = aid ~= rootId and components(areaRooms[aid]) or {}
    if #pieces > 1 then
      local of, parent, ext = {}, {}, {}
      for i, p in ipairs(pieces) do
        parent[i] = i
        for _, r in ipairs(p) do
          of[r] = i
          if outward[r] then ext[i] = true end
        end
      end
      local function find(i)
        while parent[i] ~= i do i = parent[i] end
        return i
      end
      local changed = true
      while changed do
        changed = false
        for _, j in ipairs(joins) do
          local a, b = of[j[1]], of[j[2]]
          if a and b then
            a, b = find(a), find(b)
            if a ~= b and not (ext[a] and ext[b]) then
              local lo, hi = math.min(a, b), math.max(a, b)
              parent[hi], ext[lo] = lo, ext[lo] or ext[hi]
              changed = true
            end
          end
        end
      end
      for i = 1, #pieces do
        local s = find(i)
        if not ext[s] and s ~= find(1) then parent[s] = find(1) end
      end
      local sets, setList = {}, {}
      for i, p in ipairs(pieces) do
        local s = find(i)
        if not sets[s] then sets[s] = {} ; setList[#setList + 1] = sets[s] end
        for _, r in ipairs(p) do table.insert(sets[s], r) end
      end
      for _, s in ipairs(setList) do table.sort(s) end
      table.sort(setList, function(a, b)
        if #a ~= #b then return #a > #b end
        return a[1] < b[1]
      end)
      for k, s in ipairs(setList) do
        local pid = k == 1 and aid or aid + SPLIT * (k - 1)
        areaRooms[pid], base[pid] = s, aid
        names[pid] = k == 1 and areaNames[aid] or (areaNames[aid] .. " " .. k)
        for _, r in ipairs(s) do areaOf[r] = pid end
      end
    end
  end
  -- In id order, so the same map gives the same picture
  local order = {}
  for pid in pairs(areaRooms) do order[#order + 1] = pid end
  table.sort(order)

  local links, byArea = {}, {}
  for _, pid in ipairs(order) do
    for _, r in ipairs(areaRooms[pid]) do
      for _, o in ipairs(outs[r]) do
        local other = areaOf[o.d]
        if other ~= pid then
          -- in the index a named way places a box beside its room like a door
          local l = { a = r, b = o.d, step = o.step or (index and { 0, 0 } or nil), cmd = o.cmd }
          links[#links + 1] = l
          byArea[pid] = byArea[pid] or {}
          byArea[pid][#byArea[pid] + 1] = l
          byArea[other] = byArea[other] or {}
          byArea[other][#byArea[other] + 1] = l
        end
      end
    end
  end

  local apartIds = O.apart_ids()
  local function apart(pid) return apartIds[base[pid]] end
  -- The index: every area but the root and those set apart is a box with its name, its half
  -- width and height in cells here, all its rooms at its middle
  local mini = {}
  if index then
    for _, pid in ipairs(order) do
      if pid ~= rootId and not apart(pid) then
        mini[pid] = { math.ceil((#(names[pid] or "") * O.LETTER + 1) / 2), 1 }
        for _, r in ipairs(areaRooms[pid]) do pos[r] = { 0, 0 } end
      end
    end
  end
  local function bbox(aid)
    if mini[aid] then return -mini[aid][1], -mini[aid][2], mini[aid][1], mini[aid][2] end
    local x0, y0, x1, y1
    for _, r in ipairs(areaRooms[aid]) do
      local p = pos[r]
      x0, x1 = math.min(x0 or p[1], p[1]), math.max(x1 or p[1], p[1])
      y0, y1 = math.min(y0 or p[2], p[2]), math.max(y1 or p[2], p[2])
    end
    return x0 or 0, y0 or 0, x1 or 0, y1 or 0
  end
  local function big(aid)
    if mini[aid] then return false end
    local x0, y0, x1, y1 = bbox(aid)
    return math.max(x1 - x0, y1 - y0) > O.BIG
  end

  local off, how = {}, {}
  -- A hub is an area others hang off (the root, a group's first area): its rows and columns are
  -- spread apart, each gap as wide as what hangs off it there needs
  local hubs = {}
  local function elastic(hub, k)
    hubs[hub] = true
    local xs, ys, xi, yi = {}, {}, {}, {}
    for _, r in ipairs(areaRooms[hub]) do
      local x, y = pos[r][1], pos[r][2]
      if not xi[x] then xi[x] = true ; xs[#xs + 1] = x end
      if not yi[y] then yi[y] = true ; ys[#ys + 1] = y end
    end
    table.sort(xs) ; table.sort(ys)
    for i, x in ipairs(xs) do xi[x] = i end
    for i, y in ipairs(ys) do yi[y] = i end
    -- Each piece its doors lead into, by its own size only: what hangs off that finds room further out
    local need = { e = {}, w = {}, n = {}, s = {} }
    local function want(t, i, v) if v > (t[i] or 0) then t[i] = v end end
    for _, l in ipairs(byArea[hub] or {}) do
      local q = areaOf[l.b]
      if l.step and areaOf[l.a] == hub and not off[q] and not apart(q) then
        local x0, y0, x1, y1 = bbox(q)
        if big(q) then x0, y0, x1, y1 = 0, 0, 4, 4 end
        local i, j = xi[pos[l.a][1]], yi[pos[l.a][2]]
        local sx, sy = l.step[1], l.step[2]
        if sx > 0 then want(need.e, i, x1 - x0 + 3 + O.GAP)
        elseif sx < 0 then want(need.w, i, x1 - x0 + 3 + O.GAP) end
        if sy > 0 then want(need.n, j, y1 - y0 + 3 + O.GAP)
        elseif sy < 0 then want(need.s, j, y1 - y0 + 3 + O.GAP) end
      end
    end
    -- A long empty stretch shrinks to about its square root: it is road, not land anything stands on
    local function spread(vals, hi, lo)
      local at = {}
      for i, v in ipairs(vals) do
        local gap = i > 1 and v - vals[i - 1] or 0
        if gap > 1 then gap = 1 + math.sqrt(gap - 1) end
        at[i] = i == 1 and 0
          or at[i - 1] + math.ceil(math.max(gap * k, (hi[i - 1] or 0) + (lo[i] or 0)))
      end
      return at
    end
    local X, Y = spread(xs, need.e, need.w), spread(ys, need.n, need.s)
    for _, r in ipairs(areaRooms[hub]) do
      pos[r] = { X[xi[pos[r][1]]], Y[yi[pos[r][2]]] }
    end
  end

  -- Ground taken so far, as boxes in buckets: an area's whole box, so no two interleave, and a
  -- hub's rooms and roads one by one, as areas sit between them. Each with a cell of air around it
  local BUCKET = 16
  local taken = {}
  local function each_bucket(x0, y0, x1, y1, f)
    for bx = math.floor(x0 / BUCKET), math.floor(x1 / BUCKET) do
      for by = math.floor(y0 / BUCKET), math.floor(y1 / BUCKET) do
        if f(bx .. "," .. by) then return true end
      end
    end
  end
  local owned, stubs, stubbed = {}, {}, {}
  local function claim(x0, y0, x1, y1, owner)
    local box = { x0 - 1, y0 - 1, x1 + 1, y1 + 1 }
    each_bucket(box[1], box[2], box[3], box[4], function(k)
      taken[k] = taken[k] or {}
      taken[k][#taken[k] + 1] = box
    end)
    if owner then
      owned[owner] = owned[owner] or {}
      owned[owner][#owned[owner] + 1] = box
    end
  end
  -- An area's ground given back, to be placed again
  local function lift(aid)
    for _, b in ipairs(owned[aid] or {}) do b.dead = true end
    owned[aid] = nil
  end
  local function hit(x0, y0, x1, y1)
    return each_bucket(x0, y0, x1, y1, function(k)
      for _, b in ipairs(taken[k] or {}) do
        if not b.dead and b[1] <= x1 and b[3] >= x0 and b[2] <= y1 and b[4] >= y0 then return true end
      end
    end) or false
  end
  local function fits(aid, ox, oy)
    if hubs[aid] then
      for _, r in ipairs(areaRooms[aid]) do
        local x, y = pos[r][1] + ox, pos[r][2] + oy
        if hit(x, y, x, y) then return false end
      end
      return true
    end
    local x0, y0, x1, y1 = bbox(aid)
    return not hit(x0 + ox, y0 + oy, x1 + ox, y1 + oy)
  end
  local function take(aid)
    local o = off[aid]
    if hubs[aid] then
      for _, r in ipairs(areaRooms[aid]) do
        local x, y = pos[r][1] + o[1], pos[r][2] + o[2]
        claim(x, y, x, y)
      end
    else
      local x0, y0, x1, y1 = bbox(aid)
      claim(x0 + o[1], y0 + o[2], x1 + o[1], y1 + o[2], aid)
    end
  end
  -- A hub's roads too, as its spread rooms stand apart: nothing is placed across a road
  local function roads(hub)
    local o = off[hub]
    for _, r in ipairs(areaRooms[hub]) do
      for _, x in ipairs(outs[r]) do
        if areaOf[x.d] == hub and not x.cmd then
          local ax, ay, bx, by = pos[r][1] + o[1], pos[r][2] + o[2], pos[x.d][1] + o[1], pos[x.d][2] + o[2]
          local steps = math.max(math.abs(bx - ax), math.abs(by - ay))
          for t = 1, steps - 1 do
            local cx, cy = math.floor(ax + (bx - ax) * t / steps + 0.5), math.floor(ay + (by - ay) * t / steps + 0.5)
            local box = { cx, cy, cx, cy }
            each_bucket(cx, cy, cx, cy, function(k)
              taken[k] = taken[k] or {}
              taken[k][#taken[k] + 1] = box
            end)
          end
        end
      end
    end
  end
  -- Of the free places in the first rings around where its doors want it that have any, the one
  -- with the shortest doors to areas already placed, a door's far side the wrong way costing extra.
  -- Doors both ways count, to the areas of its group. keep: where it stands now, placed again from
  -- where all its doors want it, staying unless somewhere is better
  local SLACK = 4
  local function settle(aid, inGroup, keep)
    local doors = {}
    for _, l in ipairs(byArea[aid] or {}) do
      local here, there, sign = l.a, l.b, 1
      if areaOf[here] == aid then here, there, sign = there, here, -1 end
      local o = off[areaOf[here]]
      if l.step and areaOf[here] ~= aid and o and inGroup and inGroup[areaOf[here]] then
        -- where this area's offset puts the door's two rooms side by side, and which way it faces
        doors[#doors + 1] = { pos[here][1] + o[1] + sign * l.step[1] * O.GAP - pos[there][1],
          pos[here][2] + o[2] + sign * l.step[2] * O.GAP - pos[there][2], sign * l.step[1], sign * l.step[2] }
      end
    end
    if keep and #doors > 0 then
      local xs, ys = {}, {}
      for i, d in ipairs(doors) do xs[i], ys[i] = d[1], d[2] end
      off[aid] = { median(xs), median(ys) }
    end
    local ox, oy = math.floor(off[aid][1] + 0.5), math.floor(off[aid][2] + 0.5)
    local function cost(x, y)
      local c = 0
      for _, d in ipairs(doors) do
        local ex, ey = x - d[1], y - d[2]
        c = c + math.sqrt(ex * ex + ey * ey)
        local back = ex * d[3] + ey * d[4]
        if back < 0 then c = c - 3 * back end
      end
      return c
    end
    local best, bestC, last = nil, math.huge, 400
    if keep and fits(aid, keep[1], keep[2]) then best, bestC = keep, cost(keep[1], keep[2]) end
    for ring = 0, 400 do
      if ring > last then break end
      for i = -ring, ring do
        for _, p in ipairs({ { i, -ring }, { i, ring }, { -ring, i }, { ring, i } }) do
          if ring > 0 or i == 0 then
            local x, y = ox + p[1], oy + p[2]
            if fits(aid, x, y) then
              local c = cost(x, y)
              if c < bestC then best, bestC = { x, y }, c end
              if last == 400 then last = ring + SLACK end
            end
          end
        end
      end
    end
    off[aid] = best or { ox, oy }
    take(aid)
  end

  elastic(rootId, index and O.INDEX_STRETCH or O.STRETCH)
  off[rootId], how[rootId] = { 0, 0 }, "door"
  take(rootId)
  roads(rootId)
  -- Where the doors into an area from those already in its group put it. Only a way in counts: a
  -- one-way exit out of an area says nothing about where it lies
  local function wanted(aid, inGroup)
    local xs, ys, fx, fy = {}, {}, 0, 0
    for _, m in ipairs(byArea[aid] or {}) do
      if m.step and areaOf[m.b] == aid and inGroup[areaOf[m.a]] then
        local o = off[areaOf[m.a]]
        xs[#xs + 1] = pos[m.a][1] + o[1] + m.step[1] * O.GAP - pos[m.b][1]
        ys[#ys + 1] = pos[m.a][2] + o[2] + m.step[2] * O.GAP - pos[m.b][2]
        fx, fy = fx + m.step[1], fy + m.step[2]
      end
    end
    return xs, ys, fx, fy
  end
  -- An area too big to fit beside its doors without pushing everything apart is only marked there,
  -- a small box beside the doors, and drawn whole in a panel of its own
  local function stub(aid, inGroup)
    stubbed[aid] = true
    local xs, ys, doors = {}, {}, {}
    for _, m in ipairs(byArea[aid] or {}) do
      if m.step and areaOf[m.b] == aid and inGroup[areaOf[m.a]] then
        local o = off[areaOf[m.a]]
        local ax, ay = pos[m.a][1] + o[1], pos[m.a][2] + o[2]
        doors[#doors + 1] = { ax, ay }
        xs[#xs + 1], ys[#ys + 1] = ax + m.step[1] * 3, ay + m.step[2] * 3
      end
    end
    local cx, cy = math.floor(median(xs) + 0.5), math.floor(median(ys) + 0.5)
    for ring = 0, 400 do
      local spot
      for i = -ring, ring do
        for _, p in ipairs({ { i, -ring }, { i, ring }, { -ring, i }, { ring, i } }) do
          if not spot and not hit(cx + p[1] - 1, cy + p[2] - 1, cx + p[1] + 1, cy + p[2] + 1) then spot = p end
        end
      end
      if spot then
        cx, cy = cx + spot[1], cy + spot[2]
        break
      end
    end
    claim(cx - 1, cy - 1, cx + 1, cy + 1)
    stubs[#stubs + 1] = { aid = aid, x = cx, y = cy, doors = doors }
  end
  -- Out from the seeds through doors. Of the areas waiting, the one with the most doors in from
  -- the group goes first, so an area is placed when most of its neighbours are
  local function grow(seeds, tag)
    local inGroup, waiting = {}, {}
    local function reach(aid)
      inGroup[aid] = true
      for _, l in ipairs(byArea[aid] or {}) do
        local other = areaOf[l.b]
        if l.step and areaOf[l.a] == aid and not off[other] and not apart(other) and not stubbed[other] then
          waiting[other] = true
        end
      end
    end
    for _, aid in ipairs(seeds) do reach(aid) end
    local placed = {}
    while true do
      local best, bestN = nil, 0
      for aid in pairs(waiting) do
        local xs = wanted(aid, inGroup)
        if #xs > bestN or (#xs == bestN and best and aid < best) then best, bestN = aid, #xs end
      end
      if not best then break end
      waiting[best] = nil
      if bestN > 0 and big(best) then
        stub(best, inGroup)
      elseif bestN > 0 then
        local xs, ys = wanted(best, inGroup)
        off[best] = { median(xs), median(ys) }
        how[best] = tag
        settle(best, inGroup)
        reach(best)
        placed[#placed + 1] = best
      end
    end
    -- Each area lifted and placed again now its neighbours all stand, a few times over, so one
    -- placed early moves next to those that came after it
    for _ = 1, O.PASSES do
      for _, aid in ipairs(placed) do
        local keep = off[aid]
        lift(aid)
        settle(aid, inGroup, keep)
      end
    end
  end
  grow({ rootId }, "door")
  for _, s in ipairs(stubs) do s.group = 0 end

  local group = {}
  for aid in pairs(off) do group[aid] = 0 end
  local function extent(members)
    local x0, y0, x1, y1
    for _, aid in ipairs(members) do
      local o = off[aid]
      local a, b, c, d = bbox(aid)
      x0, x1 = math.min(x0 or a + o[1], a + o[1]), math.max(x1 or c + o[1], c + o[1])
      y0, y1 = math.min(y0 or b + o[2], b + o[2]), math.max(y1 or d + o[2], d + o[2])
    end
    return x0 or 0, y0 or 0, x1 or 0, y1 or 0
  end
  local mainland = {}
  for aid in pairs(off) do mainland[#mainland + 1] = aid end
  local _, my0, mx1, my1 = extent(mainland)

  -- What a boat, a portal, another named way or an area set apart leads to is a group of its own,
  -- with everything that hangs off it by doors, in a panel of its own beside the mainland
  local groups = {}
  local colX, colTop, colW = mx1 + O.PANEL, my1, 0
  -- A group, placed far off, moved into the next free place in the columns beside the mainland
  local function panel(gi, members, firstStub, title, dock, cmd)
    local x0, y0, x1, y1 = extent(members)
    for i = firstStub, #stubs do
      local s = stubs[i]
      x0, y0 = math.min(x0, s.x - 1), math.min(y0, s.y - 1)
      x1, y1 = math.max(x1, s.x + 1), math.max(y1, s.y + 1)
    end
    if colW > 0 and colTop - (y1 - y0) < my0 then
      colX, colTop, colW = colX + colW + O.PANEL, my1, 0
    end
    local dx, dy = colX - x0, colTop - O.TITLE - y1
    for _, aid in ipairs(members) do
      off[aid] = { off[aid][1] + dx, off[aid][2] + dy }
      group[aid] = gi
    end
    for i = firstStub, #stubs do
      local s = stubs[i]
      s.x, s.y, s.group = s.x + dx, s.y + dy, gi
      for _, d in ipairs(s.doors) do d[1], d[2] = d[1] + dx, d[2] + dy end
    end
    local g = { seed = members[1], title = title, members = members, dock = dock, cmd = cmd,
      x0 = x0 + dx, y0 = y0 + dy, x1 = x1 + dx, y1 = y1 + dy }
    g.via = dock and ("from " .. (names[areaOf[dock]] or "?") .. (cmd and (": " .. cmd) or ""))
      or (title and "" or "nothing on the map leads here")
    -- The title's width in cells, at about six tenths of a font size a letter
    g.titleW = (#(title or "") * 2.6 + (#g.via + 1) * 1.8) * 0.6
    groups[gi] = g
    colTop = y0 + dy - O.PANEL
    colW = math.max(colW, x1 - x0, g.titleW - 4)
  end
  local function seed_group(seed, dock, cmd)
    local gi = #groups + 1
    elastic(seed, 1)
    off[seed] = { gi * 100000 - bbox(seed), 0 }
    settle(seed)
    roads(seed)
    how[seed] = "group"
    local before, firstStub = {}, #stubs + 1
    for aid in pairs(off) do before[aid] = true end
    grow({ seed }, "group")
    local members = {}
    for aid in pairs(off) do if not before[aid] then members[#members + 1] = aid end end
    table.sort(members)
    table.insert(members, 1, seed)
    panel(gi, members, firstStub, names[seed], dock, cmd)
  end
  -- In the index, what nothing on the map leads to: one panel of boxes in rows
  local function unreached(rest)
    local gi = #groups + 1
    local x, y, width = 0, 0, 60
    for _, aid in ipairs(rest) do
      local hw = mini[aid] and mini[aid][1] or 1
      if x > 0 and x + 2 * hw > width then x, y = 0, y - 4 end
      off[aid] = { gi * 100000 + x + hw, y }
      x = x + 2 * hw + 3
    end
    panel(gi, rest, #stubs + 1, "not reached", nil, nil)
    local g = groups[gi]
    g.via = "nothing on the map leads here"
    g.titleW = (#g.title * 2.6 + (#g.via + 1) * 1.8) * 0.6
  end
  while true do
    local seed, dock, cmd
    for _, aid in ipairs(order) do
      if not off[aid] then
        for _, l in ipairs(byArea[aid] or {}) do
          if areaOf[l.b] == aid and off[areaOf[l.a]] then seed, dock, cmd = aid, l.a, l.cmd ; break end
        end
      end
      if seed then break end
    end
    if not seed then
      local rest = {}
      for _, aid in ipairs(order) do
        if not off[aid] and #areaRooms[aid] > 0 then
          if mini[aid] then rest[#rest + 1] = aid elseif not seed then seed = aid end
        end
      end
      if not seed and #rest > 0 then unreached(rest) end
    end
    if not seed then break end
    seed_group(seed, dock, cmd)
  end

  return {
    root = rootId, names = names, base = base, areaNames = areaNames, areaRooms = areaRooms,
    areaOf = areaOf, pos = pos, links = links, off = off, how = how, group = group, groups = groups,
    hubs = hubs, outs = outs, stubs = stubs, mini = mini, index = index,
  }
end

-- A color per area that stays the same between runs
local function hue_color(name)
  local h = 0
  for i = 1, #name do h = (h * 31 + name:byte(i)) % 360 end
  local s, l = 0.55, 0.55
  local c = (1 - math.abs(2 * l - 1)) * s
  local x = c * (1 - math.abs((h / 60) % 2 - 1))
  local m = l - c / 2
  local r, g, b
  if h < 60 then r, g, b = c, x, 0 elseif h < 120 then r, g, b = x, c, 0
  elseif h < 180 then r, g, b = 0, c, x elseif h < 240 then r, g, b = 0, x, c
  elseif h < 300 then r, g, b = x, 0, c else r, g, b = c, 0, x end
  return string.format("#%02x%02x%02x", (r + m) * 255, (g + m) * 255, (b + m) * 255)
end

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

-- The picture's body, without the svg element, and where it lies: width and height in drawing units,
-- and to(x, y) / from(ux, uy) between cells and drawing units
function O.svg_parts(w, cell)
  cell = cell or 6
  local function at(r)
    local o = w.off[w.areaOf[r]]
    return w.pos[r][1] + o[1], w.pos[r][2] + o[2]
  end
  local function colour(aid) return hue_color(w.areaNames[w.base[aid]] or w.names[aid] or "") end
  local x0, y0, x1, y1
  for r in pairs(w.pos) do
    if w.off[w.areaOf[r]] then
      local x, y = at(r)
      local m = w.mini and w.mini[w.areaOf[r]] or { 0, 0 }
      x0, x1 = math.min(x0 or x - m[1], x - m[1]), math.max(x1 or x + m[1], x + m[1])
      y0, y1 = math.min(y0 or y - m[2], y - m[2]), math.max(y1 or y + m[2], y + m[2])
    end
  end
  if not x0 then return nil end
  for _, s in ipairs(w.stubs or {}) do
    x0, x1 = math.min(x0, s.x - 2), math.max(x1, s.x + 2)
    y0, y1 = math.min(y0, s.y - 4), math.max(y1, s.y + 4)
  end
  -- Room for each panel's title
  for _, g in ipairs(w.groups) do
    x1 = math.max(x1, g.x0 - 2 + g.titleW)
    y1 = math.max(y1, g.y1 + 3)
  end
  -- Above everything, the key
  y1 = y1 + 11
  local pad = 4
  local function sx(x) return (x - x0 + pad) * cell end
  local function sy(y) return (y1 - y + pad) * cell end
  local out = {}
  local function add(s) out[#out + 1] = s end
  local W, H = (x1 - x0 + 2 * pad) * cell, (y1 - y0 + 2 * pad) * cell
  add(string.format('<rect width="%d" height="%d" fill="#16181c"/>', W, H))
  local function key(row, swatch, text)
    local y = (row + 1) * cell * 2.4
    add(swatch(cell, y - cell * 0.6))
    add(string.format('<text x="%.1f" y="%.1f" font-family="sans-serif" font-size="%.1f" fill="#c8ccd4">%s</text>',
      cell * 5, y, cell * 1.6, text))
  end
  key(0, function(x, y) return string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#f0e2b6"/>', x + cell * 0.7, y - cell * 0.8, cell * 1.6, cell * 1.6) end,
    "a room of the world map")
  if w.index then
    key(1, function(x, y) return string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#4a6fa5" fill-opacity="0.4" stroke="#4a6fa5" stroke-width="%.1f" rx="%.1f"/>', x, y - cell * 0.8, cell * 3, cell * 1.6, cell * 0.2, cell * 0.4) end,
      "an area: click it to see it whole")
    key(2, function(x, y) return string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#aab2c0" stroke-width="%.1f"/>', x, y, x + cell * 3, y, cell * 0.2) end,
      "a door between them")
  else
    key(1, function(x, y) return string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#ffffff" stroke-width="%.1f"/>', x, y, x + cell * 3, y, cell * 0.35) end,
      "a door, its two rooms side by side as in the game")
    key(2, function(x, y) return string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#7f8aa3" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f"/>', x, y, x + cell * 3, y, cell * 0.2, cell * 0.2, cell * 0.8) end,
      "a door the layout pulled apart: they are joined, the length means nothing")
  end
  key(3, function(x, y) return string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#e0a050" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f"/>', x, y, x + cell * 3, y, cell * 0.3, cell, cell * 0.7) end,
    "a named way: a boat, a portal, a command")
  -- The hubs' own roads, as their spread rooms stand apart
  add(string.format('<g stroke="#4e5360" stroke-width="%.1f">', cell * 0.3))
  local drawn = {}
  for hub in pairs(w.hubs) do
    for _, r in ipairs(w.areaRooms[hub]) do
      for _, x in ipairs(w.outs[r]) do
        local key = math.min(r, x.d) .. "," .. math.max(r, x.d)
        if w.areaOf[x.d] == hub and not x.cmd and not drawn[key] then
          drawn[key] = true
          local ax, ay = at(r)
          local bx, by = at(x.d)
          add(string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f"/>', sx(ax), sy(ay), sx(bx), sy(by)))
        end
      end
    end
  end
  add("</g>")
  -- Links within a group. A door whose two rooms stayed side by side is solid white; one the layout
  -- pulled apart is only a dotted guide, its length meaning nothing; a named way is dashed orange
  -- A long named way across the picture, or a pulled-apart one-way exit out, would only mislead
  local back = {}
  for _, l in ipairs(w.links) do back[l.a .. ">" .. l.b] = true end
  for _, l in ipairs(w.links) do
    local ga, gb = w.group[w.areaOf[l.a]], w.group[w.areaOf[l.b]]
    local ax, ay, bx, by, len
    if ga and ga == gb then
      ax, ay = at(l.a)
      bx, by = at(l.b)
      len = math.max(math.abs(bx - ax), math.abs(by - ay))
      if (l.cmd and len > O.FAR) or (not l.cmd and len > O.LONG and not back[l.b .. ">" .. l.a]) then ga = nil end
    end
    if ga and ga == gb then
      local apart_ = len > O.LONG
      local style
      if l.cmd then
        style = string.format('stroke="#e0a050" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f" opacity="0.8"', cell * 0.3, cell, cell * 0.7)
      elseif w.index then
        style = string.format('stroke="#aab2c0" stroke-width="%.1f" opacity="0.7"', cell * 0.2)
      elseif apart_ then
        style = string.format('stroke="#7f8aa3" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f" opacity="0.55"', cell * 0.2, cell * 0.2, cell * 0.8)
      else
        style = string.format('stroke="#ffffff" stroke-width="%.1f"', cell * 0.35)
      end
      add(string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke-linecap="round" %s/>',
        sx(ax), sy(ay), sx(bx), sy(by), style))
    end
  end
  -- A big area's mark beside its doors, dotted to them; the area itself is in its panel
  for _, s in ipairs(w.stubs or {}) do
    local c = colour(s.aid)
    for _, d in ipairs(s.doors) do
      add(string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%.1f" stroke-dasharray="%.1f,%.1f"/>',
        sx(d[1]), sy(d[2]), sx(s.x), sy(s.y), c, cell * 0.25, cell * 0.4, cell * 0.4))
    end
    add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.35" stroke="%s" stroke-width="%.1f" rx="%.1f"/>',
      sx(s.x - 1), sy(s.y + 1), cell * 2, cell * 2, c, c, cell * 0.25, cell * 0.4))
    add(string.format('<text x="%.1f" y="%.1f" font-family="sans-serif" font-size="%.1f" fill="#ffffff" '
      .. 'stroke="#000000" stroke-width="%.1f" paint-order="stroke" text-anchor="middle">%s &#8599;</text>',
      sx(s.x), sy(s.y + ((s.doors[1] and s.doors[1][2] > s.y) and -2.8 or 1.4)), cell * 2, cell * 0.5, esc(w.names[s.aid])))
  end
  -- Each group's panel, titled with the area it starts from and the way in
  for _, g in ipairs(w.groups) do
    add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="none" stroke="#5a5f6a" stroke-width="1" rx="6"/>',
      sx(g.x0 - 2), sy(g.y1 + 2), (g.x1 - g.x0 + 4) * cell, (g.y1 - g.y0 + 4) * cell))
    add(string.format('<text x="%.1f" y="%.1f" font-family="sans-serif" font-size="%.1f" fill="#ffffff">%s'
      .. '<tspan fill="#9aa0aa" font-size="%.1f"> %s</tspan></text>',
      sx(g.x0 - 2), sy(g.y1 + 3), cell * 2.6, esc(g.title or w.names[g.seed]), cell * 1.8, esc(g.via)))
  end
  -- Hubs last, so their roads show over everything; the root's rooms largest
  local drawOrder, hubOrder = {}, {}
  for aid in pairs(w.areaRooms) do
    if aid == w.root then
    elseif w.hubs[aid] then hubOrder[#hubOrder + 1] = aid
    else drawOrder[#drawOrder + 1] = aid end
  end
  table.sort(drawOrder) ; table.sort(hubOrder)
  for _, aid in ipairs(hubOrder) do drawOrder[#drawOrder + 1] = aid end
  drawOrder[#drawOrder + 1] = w.root
  for _, aid in ipairs(drawOrder) do
    local list = w.areaRooms[aid]
    local m = w.mini and w.mini[aid]
    if w.off[aid] and m then
      local c = colour(aid)
      local cx, cy = w.off[aid][1], w.off[aid][2]
      add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#16181c" rx="%.1f"/>',
        sx(cx - m[1]) + 1, sy(cy + m[2]) + 1, (2 * m[1]) * cell - 2, (2 * m[2]) * cell - 2, cell * 0.5))
      add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" fill-opacity="0.35" stroke="%s" stroke-width="%.1f" rx="%.1f"/>',
        sx(cx - m[1]) + 1, sy(cy + m[2]) + 1, (2 * m[1]) * cell - 2, (2 * m[2]) * cell - 2, c, c, cell * 0.2, cell * 0.5))
      add(string.format('<text x="%.1f" y="%.1f" font-family="sans-serif" font-size="%.1f" fill="#ffffff" text-anchor="middle">%s</text>',
        sx(cx), sy(cy) + cell * 0.5, cell * 1.4, esc(w.names[aid])))
    elseif w.off[aid] then
      local root = aid == w.root
      local color = root and "#f0e2b6" or colour(aid)
      local half = root and 0.8 or 0.4
      add(string.format('<g fill="%s">', color))
      for _, r in ipairs(list) do
        local x, y = at(r)
        add(string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f"/>',
          sx(x) - cell * half, sy(y) - cell * half, cell * half * 2, cell * half * 2))
      end
      add("</g>")
    end
  end
  for aid, list in pairs(w.areaRooms) do
    if w.off[aid] and aid ~= w.root and #list > 0 and not (w.mini and w.mini[aid]) then
      local cx, cy = 0, 0
      for _, r in ipairs(list) do
        local x, y = at(r)
        cx, cy = cx + x, cy + y
      end
      cx, cy = cx / #list, cy / #list
      add(string.format('<text x="%.1f" y="%.1f" font-family="sans-serif" font-size="%.1f" fill="#ffffff" '
        .. 'stroke="#000000" stroke-width="%.1f" paint-order="stroke" text-anchor="middle">%s</text>',
        sx(cx), sy(cy), cell * math.min(3.2, 1.2 + math.sqrt(#list) / 8), cell * 0.5, esc(w.names[aid])))
    end
  end
  return table.concat(out, "\n"), {
    W = W, H = H,
    to = function(x, y) return sx(x), sy(y) end,
    from = function(ux, uy) return ux / cell + x0 - pad, y1 + pad - uy / cell end,
  }
end

-- The world as an SVG: rooms as cells, links door to door (dashed when not by a compass exit), names
function O.svg(w, cell)
  local body, geo = O.svg_parts(w, cell)
  if not body then return nil end
  return string.format('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n',
    geo.W, geo.H, geo.W, geo.H) .. body .. "\n</svg>"
end

local function export_dir()
  local d = getMudletHomeDir() .. "/elro_export"
  if lfs and lfs.mkdir then pcall(lfs.mkdir, d) end
  return d
end

function elro.cmd_overview(arg)
  arg = arg and arg:match("^%s*(.-)%s*$") or ""
  local verb, query = arg:match("^(%a+)%s+(.+)$")
  if arg == "apart" then
    local names = O.apart_names()
    say(#names == 0 and "overview: no area is set apart. 'mapoverview apart <area>' sets one."
      or ("overview: set apart: " .. table.concat(names, ", ") .. ". 'mapoverview join <area>' puts one back."))
    return
  elseif verb == "apart" or verb == "join" then
    local name, changed = O.set_apart(query, verb == "apart")
    if not name then say("overview: " .. changed .. ".") ; return end
    local now = verb == "apart" and "is drawn whole, a group of its own" or "goes where its exits put it"
    say(string.format("overview: %s %s%s.", name, changed and "now " or "already ", now))
  elseif arg ~= "" and arg ~= "index" then
    say("overview: 'mapoverview' writes the picture, 'mapoverview index' the world with every other area as a box; "
      .. "'mapoverview apart <area>' sets an area apart, 'mapoverview join <area>' puts it back, bare 'apart' lists them.")
    return
  end
  local w, err = O.build(nil, arg == "index")
  if not w then say("overview: " .. err .. ".") ; return end
  local mainland = 0
  for aid in pairs(w.areaRooms) do if w.group[aid] == 0 then mainland = mainland + 1 end end
  local path = export_dir() .. "/overview.svg"
  local f = io.open(path, "w")
  if not f then say("overview: cannot write " .. path .. ".") ; return end
  f:write(O.svg(w) or "")
  f:close()
  say(string.format("overview: %d areas on the mainland, %d groups of their own beside it. Written to %s",
    mainland, #w.groups, path))
end
