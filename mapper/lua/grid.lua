-- Grids tied together by their diagonals have one shape at any size, so the walk puts such a grid down
-- as one piece, at a spacing of one, when it reaches the first room of it.

elro = elro or {}
local TUNE = elro.TUNE or error("grid.lua: lua/tune.lua must be loaded first")
local each_exit = elro.exits or error("grid.lua: lua/core.lua must be loaded first")
local ekey = (elro.k or error("grid.lua: lua/keys.lua must be loaded first")).edge

-- the grids of a graph: rooms joined by triangles of two straight exits and a diagonal that share a side.
-- Each is { n, at = { [room] = {x, y} }, list = rooms in order }
function elro.grid_pieces(adj, DELTA)
  local rooms = {}
  for r in pairs(adj) do rooms[#rooms + 1] = r end
  table.sort(rooms)
  local function way(a, b)
    for d, x in each_exit(adj[a]) do
      local de = DELTA[d]
      if x == b and de and (de[1] ~= 0 or de[2] ~= 0) then return de end
    end
  end
  -- the triangles, by the diagonal a-c and the corner b
  local tris, bySide = {}, {}
  local function side(a, b, t)
    local k = a < b and a .. ":" .. b or b .. ":" .. a
    bySide[k] = bySide[k] or {}
    table.insert(bySide[k], t)
  end
  for _, a in ipairs(rooms) do
    for d, c in each_exit(adj[a]) do
      local de = DELTA[d]
      if de and de[1] ~= 0 and de[2] ~= 0 and a < c and adj[c] then
        for d1, b in each_exit(adj[a]) do
          local e1 = DELTA[d1]
          if e1 and (e1[1] == 0) ~= (e1[2] == 0) and b ~= c and adj[b] then
            local e2 = way(b, c)
            if e2 and e1[1] + e2[1] == de[1] and e1[2] + e2[2] == de[2] then
              local t = { a = a, b = b, c = c, ab = e1, ac = de }
              tris[#tris + 1] = t
              side(a, b, t) ; side(b, c, t) ; side(a, c, t)
            end
          end
        end
      end
    end
  end
  local out, seen = {}, {}
  for _, t0 in ipairs(tris) do
    if not seen[t0] then
      seen[t0] = true
      local at, list, stack, fits, triN = { [t0.a] = { 0, 0 } }, { t0.a }, { t0 }, true, 0
      local function put(r, x, y)
        local p = at[r]
        if not p then at[r] = { x, y } ; list[#list + 1] = r
        elseif p[1] ~= x or p[2] ~= y then fits = false end
      end
      while #stack > 0 do
        local t = table.remove(stack)
        triN = triN + 1
        -- the triangle shares two rooms with the piece, and its shape places all three
        local ox, oy
        for _, k in ipairs({ { t.a, 0, 0 }, { t.b, t.ab[1], t.ab[2] }, { t.c, t.ac[1], t.ac[2] } }) do
          if at[k[1]] and not ox then ox, oy = at[k[1]][1] - k[2], at[k[1]][2] - k[3] end
        end
        put(t.a, ox, oy) ; put(t.b, ox + t.ab[1], oy + t.ab[2]) ; put(t.c, ox + t.ac[1], oy + t.ac[2])
        for _, s in ipairs({ { t.a, t.b }, { t.b, t.c }, { t.a, t.c } }) do
          local k = s[1] < s[2] and s[1] .. ":" .. s[2] or s[2] .. ":" .. s[1]
          for _, u in ipairs(bySide[k]) do
            if not seen[u] then seen[u] = true ; stack[#stack + 1] = u end
          end
        end
      end
      table.sort(list)
      -- one room to a cell, every exit inside it true, and none out of it into a cell of the grid
      local cell = {}
      for _, r in ipairs(list) do
        local k = at[r][1] .. ":" .. at[r][2]
        if cell[k] then fits = false end
        cell[k] = r
      end
      if fits and #list >= TUNE.gridRooms then
        for _, r in ipairs(list) do
          for d, x in each_exit(adj[r]) do
            local de, p = DELTA[d], at[r]
            if de and (de[1] ~= 0 or de[2] ~= 0) then
              if at[x] then
                local dx, dy = at[x][1] - p[1], at[x][2] - p[2]
                local n = math.max(math.abs(dx), math.abs(dy))
                if dx ~= de[1] * n or dy ~= de[2] * n then fits = false end
              elseif cell[(p[1] + de[1]) .. ":" .. (p[2] + de[2])] then fits = false end
            end
          end
        end
        if fits then out[#out + 1] = { at = at, list = list, n = #list } end
      end
    end
  end
  return out
end

-- the grid each room of the walk belongs to, worked out once
function elro.grids_by_room(W, adj, DELTA)
  if not W.gridOf then
    W.gridOf = {}
    for _, G in ipairs(TUNE.gridRooms > 0 and elro.grid_pieces(adj, DELTA) or {}) do
      for _, r in ipairs(G.list) do W.gridOf[r] = W.gridOf[r] or G end
    end
  end
  return W.gridOf
end

-- Room v is in place: put the rest of its grid down around it, if it lands on nothing. True when it did.
function elro.place_grid(W, v)
  local G = elro.grids_by_room(W, W.adj, W.DELTA)[v]
  if not G or G.done then return false end
  G.done = true
  local coord, placed, pedges, seenPE = W.coord, W.placed, W.pedges, W.seenPE
  local ox, oy = coord[v][1] - G.at[v][1], coord[v][2] - G.at[v][2]
  local new = {}
  for _, r in ipairs(G.list) do
    if not placed[r] then new[#new + 1] = r
    elseif coord[r][1] ~= ox + G.at[r][1] or coord[r][2] ~= oy + G.at[r][2] then return false end
  end
  local pe0 = #pedges
  for _, r in ipairs(new) do
    coord[r] = { ox + G.at[r][1], oy + G.at[r][2] } ; placed[r] = true
    elro._walkN = elro._walkN + 1 ; elro._walkOrder[r] = elro._walkN
    W.add_edges(r)
  end
  elro._bfGen = (elro._bfGen or 0) + 1
  W.rebuild_occ()
  -- what touches only the grid itself is its own shape (crossed diagonals)
  local function own(r) return r == nil or G.at[r] ~= nil end
  local bad = false
  for _, r in ipairs(new) do
    local w, ce = W.first_crossing_v(r)
    local w2, on = W.edge_over_room_v(r)
    local e = W.room_on_pedge_v(r)
    if W.cell_overlap(r) or (ce and not (own(w) and own(ce.u) and own(ce.v)))
       or (on and not (own(w2) and own(on))) or (e and not (own(e.u) and own(e.v))) then bad = true ; break end
  end
  if bad then
    for i = #pedges, pe0 + 1, -1 do
      seenPE[ekey(pedges[i].u, pedges[i].v)] = nil
      pedges[i] = nil
    end
    for _, r in ipairs(new) do coord[r] = nil ; placed[r] = nil end
    elro._bfGen = (elro._bfGen or 0) + 1
    W.rebuild_occ()
    return false
  end
  for _, r in ipairs(new) do W.branchOf[r], W.parentOf[r] = W.branchOf[v], v end
  elro._gridN = (elro._gridN or 0) + 1
  elro.step_snap(coord, "walk: grid of " .. G.n .. " rooms placed as one piece around " .. v, v)
  -- an exit from the grid to a room already in place closes a loop
  for _, r in ipairs(new) do
    for d, w in each_exit(W.adj[r]) do
      local de = W.DELTA[d]
      if not G.at[w] and placed[w] and de and (de[1] ~= 0 or de[2] ~= 0) then
        local k = ekey(r, w)
        if not W.eqwReconciled[k] then
          W.eqwReconciled[k] = true
          W.eqw_close(r, w, { de[1], de[2] })
        end
      end
    end
  end
  W.rebuild_occ()
  return true
end
