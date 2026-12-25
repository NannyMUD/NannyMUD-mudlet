-- Coordinates the game sends for its rooms: kept as sent, and used as the layout of each floor. Only
-- where whole pieces go is decided here and by the floor packer (vert.lua).
elro = elro or {}

local each_exit = elro.exits or error("coords.lua: lua/core.lua must be loaded first")

-- "area,x,y,level[,building]" as { x, y, z, frame }; two rooms compare only within one frame
function elro.given_parse(s)
  if type(s) ~= "string" then return nil end
  local area, x, y, z, rest = s:match("^%s*([^,]+),(-?%d+),(-?%d+),(-?%d+)(.*)$")
  if not area then return nil end
  return { tonumber(x), tonumber(y), tonumber(z), area .. ":" .. (rest:match("^,([^,]+)") or "0") }
end

-- stores what the game sent for the room; true if it is new or changed
function elro.given_store(id, g)
  local s = table.concat(g, ",")
  if getRoomUserData(id, "given") == s then return false end
  setRoomUserData(id, "given", s)
  return true
end

function elro.given_of(id)
  local x, y, z, frame = (getRoomUserData(id, "given") or ""):match("^(-?%d+),(-?%d+),(-?%d+),(.+)$")
  if x then return { tonumber(x), tonumber(y), tonumber(z), frame } end
end

-- The way out of the room before that leads here, for a game that does not name the move: the
-- command typed if it fits, else the first that does. nil for a jump
function elro.move_dir(ways, id)
  local fit = {}
  for d, to in pairs(ways or {}) do if to == id then fit[#fit + 1] = d end end
  table.sort(fit)
  for _, d in ipairs(fit) do if elro.dir_sent(d) then return d end end
  return fit[1]
end

local function sign(v) return v > 0 and 1 or v < 0 and -1 or 0 end
local function cell(x, y) return x .. "," .. y end

-- one floor's rooms from their own coordinates: { room = { x, y } } and the frame and level they are
-- in, or nil when the game gave none of them any. Rooms whose coordinates do not fit the exit to them
-- start a piece of their own; a piece without coordinates, or on taken cells, goes beside its exit
local function floor_layout(comp, adj)
  local given, any, inComp, near = {}, false, {}, {}
  comp = { unpack(comp) }
  table.sort(comp)
  for _, r in ipairs(comp) do
    inComp[r], near[r] = true, {}
    given[r] = not elro.is_maze_vertex(r) and elro.given_of(r) or nil
    any = any or given[r] ~= nil
  end
  if not any then return nil end
  for _, r in ipairs(comp) do
    for d, to in each_exit(adj[r]) do
      local del = elro.delta[d]
      if del and inComp[to] and to ~= r then
        table.insert(near[r], { to, del[1], del[2] })
        table.insert(near[to], { r, -del[1], -del[2] })
      end
    end
  end
  local function key(g) return g[4] .. "/" .. g[3] end
  local function fits(a, b, dx, dy)
    local p, q = given[a], given[b]
    return p and q and key(p) == key(q) and sign(q[1] - p[1]) == dx and sign(q[2] - p[2]) == dy
  end
  local pieceOf, pieces = {}, {}
  for _, s in ipairs(comp) do
    if not pieceOf[s] then
      local own = {}
      local p = { rooms = { s }, at = { [s] = given[s] or { 0, 0 } }, key = given[s] and key(given[s]) }
      own[cell(p.at[s][1], p.at[s][2])] = true
      pieceOf[s] = p
      pieces[#pieces + 1] = p
      local head = 1
      while p.rooms[head] do
        local u = p.rooms[head]
        head = head + 1
        for _, n in ipairs(near[u]) do
          local v = n[1]
          if not pieceOf[v] and fits(u, v, n[2], n[3]) then
            local k = cell(given[v][1], given[v][2])
            if not own[k] then
              own[k], pieceOf[v], p.at[v] = true, p, given[v]
              p.rooms[#p.rooms + 1] = v
            end
          end
        end
      end
    end
  end
  table.sort(pieces, function(a, b)
    if (a.key ~= nil) ~= (b.key ~= nil) then return a.key ~= nil end
    if #a.rooms ~= #b.rooms then return #a.rooms > #b.rooms end
    return a.rooms[1] < b.rooms[1]
  end)
  local lc, taken, queue = {}, {}, {}
  local base = pieces[1]
  local function free(p, dx, dy)
    for _, r in ipairs(p.rooms) do
      if taken[cell(p.at[r][1] + dx, p.at[r][2] + dy)] then return false end
    end
    return true
  end
  local function put(p, dx, dy)
    p.done = true
    for _, r in ipairs(p.rooms) do
      lc[r] = { p.at[r][1] + dx, p.at[r][2] + dy }
      taken[cell(lc[r][1], lc[r][2])] = true
      queue[#queue + 1] = r
    end
  end
  for _, p in ipairs(pieces) do
    if p.key == base.key and free(p, 0, 0) then put(p, 0, 0) end
  end
  local head = 1
  while queue[head] do
    local u = queue[head]
    head = head + 1
    for _, n in ipairs(near[u]) do
      local v = n[1]
      local p = pieceOf[v]
      local k = 1
      while not p.done do
        local dx, dy = lc[u][1] + n[2] * k - p.at[v][1], lc[u][2] + n[3] * k - p.at[v][2]
        if free(p, dx, dy) then put(p, dx, dy) end
        k = k + 1
      end
    end
  end
  return lc, base.key
end

-- lays out every component the game gave coordinates for: layouts by component, nil if there are
-- none. Components on one floor of one frame become one, so they keep their places to each other
function elro.given_layouts(comps, adj)
  local lcs, byKey, any, i = {}, {}, false, 1
  while comps[i] do
    elro.bg_tick("given")
    local lc, key = floor_layout(comps[i], adj)
    local host
    if lc then
      any = true
      byKey[key] = byKey[key] or {}
      for _, h in ipairs(byKey[key]) do
        local clear = true
        for _, p in pairs(lc) do if h.cells[cell(p[1], p[2])] then clear = false break end end
        if clear then host = h break end
      end
      local into = host or { at = i, cells = {} }
      for _, p in pairs(lc) do into.cells[cell(p[1], p[2])] = true end
      if not host then table.insert(byKey[key], into) end
    end
    if host then
      for _, r in ipairs(comps[i]) do
        table.insert(comps[host.at], r)
        lcs[host.at][r] = lc[r]
      end
      table.remove(comps, i)
    else
      lcs[i] = lc or false
      i = i + 1
    end
  end
  return any and lcs or nil
end
