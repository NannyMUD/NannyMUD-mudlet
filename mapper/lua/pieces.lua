-- Canvas pieces: an area whose rooms are not joined is drawn on several canvases. The main
-- piece keeps the area's name, each other one is "<area>: <room>"; one smaller than area_min is
-- drawn on the canvas it has most ways to. Rooms keep their own area name in `sarea`. Called by
-- recompute_areas, which then moves the rooms.

elro = elro or {}

-- [merged area] = the room the player stood in at mapmerge: the rooms join that room's piece
local function merge_at()
  if elro.mergeAt == nil then elro.mergeAt = elro.kv_load("elro.mergeAt") end
  return elro.mergeAt
end

-- the area a canvas draws: its name without the piece's
function elro.canvas_base(name)
  return name and (string.match(name, "^(.-): ") or name)
end

-- a room's own area name, whatever canvas it is drawn on
function elro.real_area(id)
  local sa = getRoomUserData(id, "sarea")
  if sa and sa ~= "" then return sa end
  return elro.canvas_base(elro.areaName(getRoomArea(id)))
end

-- an area by its own name, whatever maps its rooms are drawn on: its name and its rooms, or nil.
-- part: a part of the name will do, if only one area has it
function elro.rooms_of_area(name, part)
  local want, byArea = name:lower(), {}
  for id in pairs(getRooms() or {}) do
    local a = id ~= elro.OFF_ROOM and id ~= elro.FRONTIER_ROOM and elro.real_area(id)
    if a then
      byArea[a] = byArea[a] or {}
      table.insert(byArea[a], id)
    end
  end
  local exact, hit, many
  for a in pairs(byArea) do
    local l = a:lower()
    if l == want and (not exact or a == name) then exact = a end
    if part and l:find(want, 1, true) then hit, many = a, hit ~= nil end
  end
  if exact then return exact, byArea[exact] end
  if hit and not many then return hit, byArea[hit] end
end

-- ---- the player's own name for a canvas ---------------------------------------
-- [area] = the name its canvas shows. cs_areas and cs_areas_swap translate it back, so only
-- what a player reads has it: the game never says what an island is called.
local function names()
  if elro.canvasName == nil then elro.canvasName = elro.kv_load("elro.canvasName") end
  return elro.canvasName
end

-- Mudlet's name -> id table with each given name turned back into the area's
function elro.areas_by_area(t)
  local out
  for area, given in pairs(names()) do
    if t[given] and not t[area] then
      if not out then out = {} ; for n, a in pairs(t) do out[n] = a end end
      out[area], out[given] = t[given], nil
    end
  end
  return out or t
end

-- the name to create area `name` under; an area of the game's takes its own name back
function elro.new_area_name(name)
  for area, given in pairs(names()) do
    if given == name then
      local aid = elro.cs_areas()[area]
      if aid then setAreaName(aid, area) end
      names()[area] = nil
      elro.kv_save("elro.canvasName", names())
      elro.cs_areas_dirty()
    end
  end
  return names()[name] or name
end

-- what a canvas is called on the map
function elro.area_title(aid)
  local n = elro.areaName(aid)
  return n and (names()[n] or n)
end

-- what to call the place a room is in: the player's name for its canvas, else its own area
function elro.area_label(id)
  return names()[elro.areaName(getRoomArea(id)) or ""] or elro.real_area(id)
end

-- the room's own area, after the player's name for the canvas if it has one
function elro.place_name(id)
  local given = names()[elro.areaName(getRoomArea(id)) or ""]
  return (given and given .. " \194\183 " or "") .. (elro.real_area(id) or "")
end

-- areas that are never merged, renamed or given a map
local function fixed(area)
  return not area or area == "world" or area == "world 2" or area == elro.OFF_AREA
    or area == elro.FRONTIER_AREA or area == elro.COIN_AREA
end

-- hubs: so many areas lead to them that nothing is drawn on their maps unasked, nor listed behind them
elro.HUBS = { antharis = true, brom = true }
function elro.is_hub(area)
  return area == "world" or area == "world 2" or (elro.HUBS[area] == true and elro.nanny())
end

-- mapname [name]: name the canvas the player stands on; bare, take the name away
function elro.cmd_name(arg)
  arg = (arg or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  local cur = elro.current and roomExists(elro.current) and getRoomArea(elro.current)
  local area = cur and elro.areaName(cur)
  if not area then
    cecho("\n<red>[elro]: can't tell which area you're in; move once first.\n<reset>") return
  end
  if fixed(area) then
    cecho("\n<yellow>[elro]: '" .. area .. "' keeps its name.\n<reset>") return
  end
  local had = names()[area]
  if arg == "" and not had then
    cecho("\n<cyan>[elro]: this map is '" .. area .. "'. 'mapname <name>' gives it a name of your own.\n<reset>") return
  end
  local to = (arg == "" or arg == area) and area or arg
  if to ~= area and to ~= had and (elro.cs_areas()[to] or (getAreaTable() or {})[to]) then
    cecho("\n<yellow>[elro]: there is already a map named '" .. to .. "'.\n<reset>") return
  end
  names()[area] = to ~= area and to or nil
  elro.kv_save("elro.canvasName", names())
  setAreaName(cur, to)
  elro.cs_areas_dirty()
  elro.redraw_round()
  if elro.dock_title then elro.dock_title() end
  updateMap()
  cecho("\n<green>[elro]: the map of '" .. area .. "' is now named '" .. to .. "'." ..
        (to ~= area and " 'mapname' alone takes the name away." or "") .. "\n<reset>")
end

-- mapmerge <area>: draw an area on the canvas the player stands on, or the one room `at` is on
function elro.cmd_merge(src, at)
  local redraws = at ~= nil             -- from the menu, which redraws at once
  if elro.merge == nil then elro.load_merge() end
  src = (src or ""):gsub("^%s+", ""):gsub("%s+$", "")
  for area, given in pairs(names()) do if given == src then src = area end end
  at = at or elro.current
  local cur = at and roomExists(at) and getRoomArea(at)
  local into = cur and elro.canvas_base(elro.areaName(cur))
  if not into then
    cecho("\n<red>[elro]: can't tell which area you're in; move once first.\n<reset>") return
  end
  if elro.canvas_base(src) ~= src then
    cecho("\n<yellow>[elro]: '" .. src .. "' is a piece of '" .. elro.canvas_base(src) ..
          "' that nothing on the map joins to it; it goes back by itself once a way is walked. " ..
          "'mapsteal <room,...>' draws single rooms here.\n<reset>") return
  end
  local real = elro.rooms_of_area(src)
  if not real then
    cecho("\n<yellow>[elro]: no area named '" .. src .. "' on your map.\n<reset>") return
  end
  src = real
  if src == into then
    cecho("\n<red>[elro]: can't merge an area into itself.\n<reset>") return
  end
  elro.merge[src] = into
  merge_at()[src] = tostring(at)
  elro.save_merge()
  elro.kv_save("elro.mergeAt", elro.mergeAt)
  -- no relayout here: rebuilding a big merged area is slow, so it waits for the next one
  local areas = elro.cs_areas()
  if areas[src] then elro.dirty[areas[src]] = true end
  elro.dirty[cur] = true
  cecho("\n<green>[elro]: merged '" .. src .. "' into '" .. into .. "'" ..
        (redraws and ". To undo it, right-click one of its rooms and pick 'Give area its own map'."
         or " (marked dirty; run 'maprelayout this' to rebuild).") .. "\n<reset>")
end

-- ---- merging from the map's menus ----------------------------------------------
-- the area a label into room `entry` could merge into the canvas of room `at`, or nil. Not the
-- world either way: one click would redraw all of it.
function elro.can_merge(entry, at)
  -- a piece merges as its area: the merge brings the pieces a way joins to that map
  local src = elro.canvas_base(elro.areaName(getRoomArea(entry)))
  local into = elro.canvas_base(elro.areaName(getRoomArea(at)))
  if fixed(src) or fixed(into) or elro.is_hub(src) or elro.is_hub(into) or src == into then return nil end
  -- merged there already: what is still apart is a piece no way joins to that map
  if elro.merge == nil then elro.load_merge() end
  if elro.merge[src] == into then return nil end
  return src
end

local function stay_at(id)
  local me = elro.current
  local away = not (me and roomExists(me)) or getRoomArea(me) ~= getRoomArea(id)
  elro._stayAt = away and elro.transitions and elro.transitions.native() and id or nil
end

function elro.merge_label(entry, at)
  local src = roomExists(entry) and roomExists(at) and elro.can_merge(entry, at)
  if not src then return end
  elro.cmd_merge(src, at)
  stay_at(at)
  elro.flush_dirty()
end

-- the area of room `id` gets its own canvas, whoever drew it on this one: the player's merge, a
-- server hint, its island, or being too small for one. A stolen room goes back alone.
function elro.unmerge_room(id)
  local sa, canvas = elro.real_area(id), elro.canvas_base(elro.areaName(getRoomArea(id)))
  local function say(m) cecho("\n<yellow>[elro]: " .. m .. "\n<reset>") end
  if (getRoomUserData(id, "adopt") or "") ~= "" then elro.unsteal_rooms(tostring(id)) return end
  if (getRoomUserData(id, "fold") or "") ~= "" then
    say("this room is in a map made by mapfold; 'mapunfold' undoes that.") return
  end
  if sa == canvas then
    local seen, others = {}, {}
    for _, r in ipairs(elro.cs_area_rooms(getRoomArea(id))) do
      local a = elro.real_area(r)
      if a ~= sa and not fixed(a) and not seen[a] then seen[a] = true ; others[#others + 1] = a end
    end
    table.sort(others)
    say("this is '" .. sa .. "' on its own map." .. (#others > 0 and
        " Also drawn here: " .. table.concat(others, ", ") .. "; pick a room of one to take it out." or "")) return
  end
  if fixed(sa) or elro.is_hub(sa) then say("this room is '" .. sa .. "', drawn here because it belongs with what is around it.") return end
  if not (elro.islands and elro.islands[sa]) and (getRoomUserData(id, "host") or "") ~= "" then
    say("this is a loose room or two of '" .. sa .. "', too few for a map.") return
  end
  if elro.merge == nil then elro.load_merge() end
  if elro.merge[sa] then
    elro.merge[sa] = nil ; elro.save_merge()
    merge_at()[sa] = nil ; elro.kv_save("elro.mergeAt", elro.mergeAt)
  end
  -- pinned, or a hint or its island would draw it here again
  if not elro.hints_loaded then elro.load_hints() end
  elro.hintIgnore[sa] = "1"
  stay_at(id)
  elro.hints_changed("'" .. sa .. "' has its own map again, apart from '" .. canvas .. "'.")
end

if type(addMapEvent) == "function" and type(registerAnonymousEventHandler) == "function" then
  pcall(addMapEvent, "elro_unmerge", "elroMapUnmerge", "", "Give area its own map (mapper)")
  if elro._mapUnmergeH then pcall(killAnonymousEventHandler, elro._mapUnmergeH) end
  elro._mapUnmergeH = registerAnonymousEventHandler("elroMapUnmerge", function()
    local ids = elro.sel_rooms()
    if not ids then return end
    if #ids ~= 1 then cecho("\n<yellow>[elro]: select exactly one room.\n<reset>") return end
    elro.unmerge_room(ids[1])
  end)
end

-- the recorded ways as { from, to }; read once for a whole recompute_areas, which sets and clears elro.waysNow
function elro.recorded_ways()
  if elro.waysNow then return elro.waysNow end
  if elro.smap == nil then elro.load_smap() end
  local out = {}
  for k in pairs(elro.smap or {}) do
    local a, b = k:match("^(%d+):(%d+)$")
    if a then out[#out + 1] = { tonumber(a), tonumber(b) } end
  end
  return out
end

-- a set of rooms joined pairwise; the lowest id is a group's root, in whatever order they come
local function joiner()
  local parent = {}
  local function find(a)
    while parent[a] do
      local p = parent[a]
      if parent[p] then parent[a] = parent[p] end
      a = p
    end
    return a
  end
  return find, function(a, b)
    -- most exits join two rooms already joined
    local pa, pb = parent[a], parent[b]
    if pa == b or pb == a or (pa and pa == pb) then return end
    a, b = find(a), find(b)
    if a < b then parent[b] = a elseif b < a then parent[a] = b end
  end
end

-- ---- islands -----------------------------------------------------------------
-- Rooms only a boat reaches, of several areas and not too many, are drawn together, on the
-- canvas of the area with most rooms there.
elro.ISLAND_MAX = 250

-- rooms walked into with 'enter ship' and the like, with no compass way out
local function boats(recs)
  local out = {}
  for k, cmd in pairs(elro.smap or {}) do
    local last = string.lower(cmd):match("([^;]*)$")
    local kind = last:match("^%s*enter (%a+)%s*$") or last:match("^%s*board (%a+)%s*$")
    if kind == "ship" or kind == "boat" or kind == "ferry" then
      local b = tonumber(k:match(":(%d+)$"))
      if b and recs[b] and next(recs[b].ex) == nil then out[b] = true end
    end
  end
  return out
end

-- Rewrites `eff` for the rooms of each island and returns [room] = the host area, for `host`.
-- elro.islands = { [area] = the area it is drawn with }, for mapmerges and mapunmerge.
function elro.join_islands(eff, placed, recs, joined)
  local hosted = {}
  elro.islands = {}
  if elro.splitPieces == false then return hosted end
  if elro.smap == nil then elro.load_smap() end
  local boat = boats(recs)
  if next(boat) == nil then return hosted end
  -- rooms an automatic join placed go along with the island
  local function free(id) return not placed[id] or (joined and joined[id]) end
  local function real(id)
    return recs[id] and not boat[id] and id ~= elro.OFF_ROOM and id ~= elro.FRONTIER_ROOM
  end
  local find, join = joiner()
  for id, rec in pairs(recs) do
    if real(id) then
      for _, v in pairs(rec.ex) do if real(v) then join(id, v) end end
    end
  end
  local docks = {}
  for _, w in ipairs(elro.recorded_ways()) do
    local a, b = w[1], w[2]
    if a and real(a) and real(b) then join(a, b)
    elseif a and boat[a] and real(b) then docks[b] = true
    elseif a and boat[b] and real(a) then docks[a] = true end
  end

  local groups = {}
  for id, rec in pairs(recs) do
    if real(id) then
      local r = find(id)
      local g = groups[r] or { key = r, n = 0, world = 0, rooms = {} }
      groups[r] = g
      g.n = g.n + 1 ; g.rooms[g.n] = id
      if rec.sarea == "world" then g.world = g.world + 1 end
      if docks[id] then g.dock = true end
    end
  end
  -- the mainland may be as small on a new map: never the largest group, nor the most of the world
  local big, home
  for _, g in pairs(groups) do
    if not big or g.n > big.n or (g.n == big.n and g.key < big.key) then big = g end
    if not home or g.world > home.world or (g.world == home.world and g.key < home.key) then home = g end
  end
  for _, g in pairs(groups) do
    -- a little more once drawn together, so one more room does not take it apart
    if g.dock and g ~= big and g ~= home and g.n <= elro.ISLAND_MAX * 1.2 then
      local count, areas, was = {}, 0, false
      for _, id in ipairs(g.rooms) do
        local a = eff[id]
        if free(id) and not elro.hint_pinned(a) then
          if not count[a] then areas = areas + 1 end
          count[a] = (count[a] or 0) + 1
          if recs[id].host ~= "" then was = true end
        end
      end
      local to
      for a, n in pairs(count) do
        -- an area whose canvas the player named stays the host when another outgrows it
        local named, best = names()[a] ~= nil, to and names()[to] ~= nil
        if a ~= "world" and (not to or (named and not best)
           or (named == best and (n > count[to] or (n == count[to] and a < to)))) then to = a end
      end
      -- an island led by a hub is left apart: each of its areas keeps its own map
      if to and elro.is_hub(to) then to = nil end
      if to and areas > 1 and (was or g.n <= elro.ISLAND_MAX) then
        for _, id in ipairs(g.rooms) do
          local a = eff[id]
          if free(id) and count[a] and a ~= to then
            eff[id], hosted[id] = to, to
            if a ~= "world" then elro.islands[a] = to end
          end
        end
      end
    end
  end
  return hosted
end

local function piece_label(id)
  local n = tostring(getRoomName(id) or ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if n == "" then n = "room " .. id end
  return #n > 32 and n:sub(1, 31) .. "." or n
end

-- `eff`: [room] = area it is drawn with, rewritten to the canvas name for every piece but the
-- main one. `placed`: [room] = true where the player or the server chose that area; such a room
-- stays with the main piece, or with the room it was merged or stolen to. `host` is what
-- join_islands returned.
function elro.split_pieces(eff, placed, recs, areaNames, host)
  if elro.splitPieces == false then return end
  local find, join = joiner()
  local ways = elro.recorded_ways()
  for id, rec in pairs(recs) do
    local e = eff[id]
    for _, v in pairs(rec.ex) do
      if eff[v] == e then join(id, v) end
    end
  end
  if elro.smap == nil then elro.load_smap() end
  for _, w in ipairs(ways) do
    local a, b = w[1], w[2]
    if a and b and eff[a] and eff[a] == eff[b] then join(a, b) end
  end

  -- a merge carries the merged area's pieces a way joins to the host's map, or its biggest
  -- piece when no way does; any other piece keeps the area's own map
  local merged = {}                      -- [room] = its area, for rooms a merge placed
  for id in pairs(placed) do
    local rec = recs[id]
    if rec.adopt == "" and rec.fold == ""
      and (elro.merge and elro.merge[rec.sarea] or elro.auto_hosts()[rec.sarea]) then merged[id] = rec.sarea end
  end
  local mfind, mjoin = joiner()
  for id, sa in pairs(merged) do
    for _, v in pairs(recs[id].ex) do
      if merged[v] == sa then mjoin(id, v) end
    end
  end
  for _, w in ipairs(ways) do
    local a, b = w[1], w[2]
    if a and b and merged[a] and merged[a] == merged[b] then mjoin(a, b) end
  end
  local msize, mmain = {}, {}            -- [root] = rooms, [area] = the root of its biggest piece
  for id in pairs(merged) do
    local r = mfind(id)
    msize[r] = (msize[r] or 0) + 1
  end
  for id, sa in pairs(merged) do
    local r, m = mfind(id), mmain[sa]
    if not m or msize[r] > msize[m] or (msize[r] == msize[m] and r < m) then mmain[sa] = r end
  end
  local touch, touches = {}, {}          -- [root] = a way joins it to the host, [area] = one of its pieces does
  local function way(a, b)
    if merged[a] and eff[b] == eff[a] and merged[b] ~= merged[a] then
      touch[mfind(a)] = true
      touches[merged[a]] = true
    end
  end
  for id in pairs(merged) do
    for _, v in pairs(recs[id].ex) do way(id, v) end
  end
  for id, rec in pairs(recs) do
    if not merged[id] then
      for _, v in pairs(rec.ex) do way(v, id) end
    end
  end
  for _, w in ipairs(ways) do
    local a, b = w[1], w[2]
    if a and b then way(a, b) way(b, a) end
  end
  local apart = {}                       -- [room] = its area: merged, but left on the area's own map
  for id, sa in pairs(merged) do
    local r = mfind(id)
    if touches[sa] and not touch[r] or not touches[sa] and r ~= mmain[sa] then apart[id] = sa end
  end

  local loose = {}                       -- [root] = true: placed rooms with no room to go to
  for id in pairs(placed) do
    -- a piece a way joins needs no tie to the room merged from
    if not apart[id] and not (merged[id] and touches[merged[id]]) then
      local at
      if recs[id].adopt ~= "" then at = tonumber(getRoomUserData(id, "adoptAt"))
      elseif merged[id] then at = tonumber(merge_at()[recs[id].sarea]) end
      if at and eff[at] == eff[id] then join(id, at) else loose[id] = true end
    end
  end

  local pieces, at = {}, {}              -- [area] = its pieces, [root] = the piece
  for id in pairs(recs) do
    local r = find(id)
    local p = at[r]
    if not p then
      p = { key = r, n = 0, own = 0, rooms = {} } ; at[r] = p
      pieces[eff[id]] = pieces[eff[id]] or {}
      table.insert(pieces[eff[id]], p)
    end
    p.n = p.n + 1 ; p.rooms[p.n] = id
    if not placed[id] then p.own = p.own + 1 end
    if loose[id] then p.loose = true end
  end

  local small = {}                       -- [root] = { [canvas] = ways to it }
  local slices = {}                      -- a hub's pieces with a canvas of their own
  for area, list in pairs(pieces) do
    if #list > 1 then
      table.sort(list, function(a, b)
        if a.own ~= b.own then return a.own > b.own end
        if a.n ~= b.n then return a.n > b.n end
        return a.key < b.key
      end)
      table.remove(list, 1)
      table.sort(list, function(a, b) return a.key < b.key end)
      local taken = {}
      for _, p in ipairs(list) do
        if not p.loose then
          -- the name it already has, so growing by a lower room does not rename it
          local name, from
          -- a merged area's piece left behind keeps the area's own name, as if never merged
          local src = apart[p.rooms[1]]
          for _, id in ipairs(p.rooms) do
            if apart[id] ~= src then src = nil break end
          end
          if src then
            name, from = taken[src] and src .. ": " .. piece_label(p.key) or src, p.key
          end
          for _, id in ipairs(p.rooms) do
            local n = areaNames[recs[id].area]
            if n and n ~= area and not taken[n] and elro.canvas_base(n) == area and (not from or id < from) then
              name, from = n, id
            end
          end
          if not name then
            name = area .. ": " .. piece_label(p.key)
            local used = taken[name] or elro.cs_areas()[name]
            if used then name = name .. " " .. p.key end
          end
          taken[name] = true
          for _, id in ipairs(p.rooms) do eff[id] = name end
          if p.n < elro.area_min then small[p.key] = {}
          elseif elro.is_hub(area) and p.own == p.n and not names()[name] then
            p.name = name ; slices[#slices + 1] = p
          end
        end
      end
    end
  end

  -- `host`: the area whose canvas a small piece is drawn on, kept on the room for onRoom
  local function way(a, b)
    if not (recs[a] and recs[b]) then return end
    local ra, rb = find(a), find(b)
    if ra == rb then return end
    local function vote(r, other, otherRoot)
      if small[r] and not small[otherRoot] and recs[other].fold == ""
         and other ~= elro.OFF_ROOM and other ~= elro.FRONTIER_ROOM then
        local c = eff[other]
        small[r][c] = (small[r][c] or 0) + 1
      end
    end
    vote(ra, b, rb) ; vote(rb, a, ra)
  end
  if next(small) then
    for id, rec in pairs(recs) do
      for _, v in pairs(rec.ex) do way(id, v) end
    end
    for _, w in ipairs(ways) do way(w[1], w[2]) end
  end
  host = host or {}
  for r, votes in pairs(small) do
    local best
    for c, n in pairs(votes) do
      if not best or n > votes[best] or (n == votes[best] and c < best) then best = c end
    end
    if best then
      for _, id in ipairs(at[r].rooms) do host[id] = best end
    end
  end
  elro.host_slices(slices, eff, host, recs, ways, find, areaNames)
  for id, rec in pairs(recs) do
    local h = host[id]
    if h then eff[id] = h end
    h = elro.canvas_base(h) or ""
    if (rec.host or "") ~= h then setRoomUserData(id, "host", h) ; rec.host = h end
  end
end
