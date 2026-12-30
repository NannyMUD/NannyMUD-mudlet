-- Areas with ways between them in both directions drawn on one canvas by themselves, up to autoMergeMax rooms.
-- elro.autoHost = { [area] = the area it is drawn with }, kept in the map, read by resolve_area
-- after the player's merges and the hints. Decided in auto_update, at every recompute_areas.

elro = elro or {}

elro.autoMergeMax = 500
local SLACK = 1.2        -- a map growing past the limit by this much is divided again
local KEY = "elro.autoHost"
local NONE = {}

-- On unless the player said otherwise; in other games off, since only NannyMUD's hubs are known.
function elro.auto_on()
  if elro.autoChoice == nil then
    local ok, s = pcall(getMapUserData, "elro.automerge")
    elro.autoChoice = ok and (s == "on" or s == "off") and s or ""
  end
  if elro.autoChoice == "" then return elro.nanny() end
  return elro.autoChoice == "on"
end

-- the joins in force
function elro.auto_hosts()
  if elro.autoLive == nil then
    if elro.autoHost == nil then elro.autoHost = elro.kv_load(KEY) end
    elro.autoLive = elro.auto_on() and elro.autoHost or NONE
  end
  return elro.autoLive
end

-- an area that may share a map: no hub, no canvas of the mapper's own, not taken out by the player
function elro.auto_joinable(a)
  return not elro.is_hub(a) and a ~= elro.OFF_AREA and a ~= elro.FRONTIER_AREA and a ~= elro.COIN_AREA
    and not elro.is_maze_area(a) and not elro.hint_pinned(a)
end

-- Loose slices of a hub drawn on the map of a neighbour: one with ways in both directions, larger than the
-- slice, the smallest joined map first. Hubs and other slices take none in, so no chain can form.
-- Called by split_pieces; `slices` = its pieces with their canvas `name`, `host` = [room] = canvas.
function elro.host_slices(slices, eff, host, recs, ways, find, areaNames)
  if #slices == 0 or not elro.auto_on() then return end
  table.sort(slices, function(a, b) return a.key < b.key end)
  local mine, size, moved = {}, {}, {}
  for _, p in ipairs(slices) do mine[p.key] = p ; p.out, p.back = {}, {} end
  local function on(id) return host[id] or eff[id] end
  local function way(a, b)
    if not (recs[a] and recs[b]) then return end
    local p, q = mine[find(a)], mine[find(b)]
    if p and not q then p.out[on(b)] = true end
    if q and not p then q.back[on(a)] = true end
  end
  for id, rec in pairs(recs) do
    size[on(id)] = (size[on(id)] or 0) + 1
    for _, v in pairs(rec.ex) do way(id, v) end
  end
  for _, w in ipairs(ways) do way(w[1], w[2]) end
  for _, p in ipairs(slices) do
    -- the map it is on already keeps it, with some slack
    local now = areaNames[recs[p.key].area]
    local best
    for c in pairs(p.out) do
      local n, k = size[c], c == now and SLACK or 1
      if p.back[c] and elro.auto_joinable(elro.canvas_base(c)) and p.n < n * k and p.n + n <= elro.autoMergeMax * k
        and (not best or c == now or (best ~= now and (n < size[best] or (n == size[best] and c < best)))) then best = c end
    end
    if best then
      size[best], moved[p.name] = size[best] + p.n, best
      for _, id in ipairs(p.rooms) do host[id] = best end
    end
  end
  -- a room or two drawn on a slice go along with it
  for id, c in pairs(host) do host[id] = moved[c] or c end
end

-- the rooms on each canvas, and the pairs of areas with ways in both directions, as they are
-- without the automatic joins
local function measure(rooms)
  local base, size, out, ok, links, known = {}, {}, {}, {}, {}, {}
  elro.autoLive = NONE
  for id, rec in pairs(rooms) do
    -- most rooms have no hint of their own, so their area says it all
    local plain, sa = (rec.mh or "") == "", rec.sarea
    local a = plain and known[sa] or elro.resolve_area(sa, rec.mh)
    if plain then known[sa] = a end
    if ok[a] == nil then ok[a] = elro.auto_joinable(a) end
    if ok[a] then base[id] = a end
  end
  elro.autoLive = nil
  local root = {}
  for _, a in pairs(base) do
    local r = root[a] or elro.resolve_area(a)
    root[a], size[r] = r, (size[r] or 0) + 1
  end
  local function link(a, b)
    a, b = base[a], base[b]
    if a and b and a ~= b then out[a] = out[a] or {} ; out[a][b] = true end
  end
  for id, rec in pairs(rooms) do
    if base[id] then for _, v in pairs(rec.ex) do link(id, v) end end
  end
  for _, w in ipairs(elro.recorded_ways()) do link(w[1], w[2]) end
  for a, t in pairs(out) do
    for b in pairs(t) do if a < b and out[b] and out[b][a] then links[#links + 1] = { a, b } end end
  end
  return size, links
end

-- takes out what no longer holds, and every join of a map that lost an area
local function prune(auto, own)
  local merge = elro.merge or NONE
  local broken = {}
  for a, h in pairs(auto) do
    local root = elro.resolve_area(a)
    if elro.hint_pinned(a) or elro.hint_pinned(h) then broken[root] = true end
    if merge[a] or not own[a] or not own[h] or elro.hint_for(a) or elro.is_hub(root) then broken[a] = true end
    -- a merge the player made can close a circle
    local at, seen = h, { [a] = true }
    while at and not seen[at] do seen[at] = true ; at = merge[at] or auto[at] end
    if at then broken[a] = true end
  end
  if next(broken) == nil then return end
  local out = {}
  for a in pairs(auto) do
    if broken[a] or broken[elro.resolve_area(a)] then out[#out + 1] = a end
  end
  for _, a in ipairs(out) do auto[a] = nil end
end

local function drop_group(auto, root)
  local out = {}
  for a in pairs(auto) do if elro.resolve_area(a) == root then out[#out + 1] = a end end
  for _, a in ipairs(out) do auto[a] = nil end
  return #out > 0
end

-- drops the maps whose areas the ways no longer hold together
local function drop_unlinked(auto, links)
  local up, gone = {}, {}
  local function find(a) while up[a] do a = up[a] end return a end
  for _, l in ipairs(links) do
    local a, b = find(l[1]), find(l[2])
    if a ~= b then up[a] = b end
  end
  for a, h in pairs(auto) do
    if find(a) ~= find(h) then gone[elro.resolve_area(a)] = true end
  end
  for r in pairs(gone) do drop_group(auto, r) end
  return next(gone) ~= nil
end

local function say_joined(new)
  if #new == 0 or (elro.guide and elro.guide.quiet()) then return end
  table.sort(new)
  local msg = #new <= 3 and table.concat(new, ", ") .. " (joined by itself; 'mapunmerge <area>' takes it out)."
    or #new .. " areas are now drawn together with one they lead to. 'mapmerges' lists them, 'mapautomerge off' undoes it."
  -- after the relayout this runs in
  if type(tempTimer) == "function" then
    tempTimer(0, function() cecho("\n<cyan>[elro]: " .. msg .. "\n<reset>") end)
  end
end

function elro.auto_update()
  elro.autoLive = nil
  if not elro.auto_on() then return end
  if elro.autoHost == nil then elro.autoHost = elro.kv_load(KEY) end
  if not elro.hints_loaded then elro.load_hints() end
  if elro.canvasName == nil then elro.canvasName = elro.kv_load("elro.canvasName") end
  local before, auto = {}, elro.autoHost
  for a, h in pairs(auto) do before[a] = h end

  local rooms, own = {}, {}
  for id in pairs(elro.cs_all_rooms()) do
    local rec = elro.cs_room(id)
    if rec and (rec.sarea or "") ~= "" and (rec.adopt or "") == "" and (rec.fold or "") == ""
       and id ~= elro.OFF_ROOM and id ~= elro.FRONTIER_ROOM then
      rooms[id] = rec
      own[rec.sarea] = true
      -- a merge or a hint may name a map no room has as its own area
      own[elro.hint_for(rec.sarea, rec.mh) or rec.sarea] = true
      if elro.merge[rec.sarea] then own[elro.merge[rec.sarea]] = true end
    end
  end
  prune(auto, own)
  local size, links = measure(rooms)
  local over = drop_unlinked(auto, links)
  for a, n in pairs(size) do
    if n > elro.autoMergeMax * SLACK and drop_group(auto, a) then over = true end
  end
  if over then size, links = measure(rooms) end

  -- the pair that makes the smallest map first
  local pairsOf, to = {}, {}
  for _, l in ipairs(links) do
    local a, b = elro.resolve_area(l[1]), elro.resolve_area(l[2])
    if a ~= b then pairsOf[#pairsOf + 1] = a < b and { a, b } or { b, a } end
  end
  table.sort(pairsOf, function(p, q) return p[1] < q[1] or (p[1] == q[1] and p[2] < q[2]) end)
  local function root(a) while to[a] do a = to[a] end return a end
  local named = elro.canvasName
  while true do
    local best, x, y
    for _, p in ipairs(pairsOf) do
      local a, b = root(p[1]), root(p[2])
      local n = a ~= b and size[a] + size[b]
      if n and n <= elro.autoMergeMax and not (named[a] and named[b]) and (not best or n < best) then
        best, x, y = n, a, b
      end
    end
    if not best then break end
    -- the larger keeps its map, or the one the player named
    if named[x] or (not named[y] and (size[x] > size[y] or (size[x] == size[y] and x < y))) then x, y = y, x end
    to[x], auto[x], size[y] = y, y, best
  end

  local new, changed = {}, false
  for a, h in pairs(auto) do
    if before[a] ~= h then changed = true end
    if not before[a] then new[#new + 1] = "'" .. a .. "' is drawn with '" .. elro.resolve_area(a) .. "'" end
  end
  for a in pairs(before) do if not auto[a] then changed = true end end
  if changed then elro.kv_save(KEY, auto) end
  say_joined(new)
end

-- mapautomerge [on|off]
function elro.cmd_automerge(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    local n = 0
    for _ in pairs(elro.auto_hosts()) do n = n + 1 end
    cecho(string.format("\n<green>[elro]: areas that lead to each other share a map: %s. 'mapautomerge %s' to change it.\n<reset>",
      elro.auto_on() and "on, " .. n .. " joined" or "off", elro.auto_on() and "off" or "on"))
    return
  end
  elro.autoChoice, elro.autoLive = arg, nil
  pcall(setMapUserData, "elro.automerge", arg)
  cecho(arg == "on" and "\n<green>[elro]: areas that lead to each other share a map, up to " .. elro.autoMergeMax .. " rooms.\n<reset>"
    or "\n<green>[elro]: each area has its own map again, except those you merged.\n<reset>")
  elro.flush_dirty()
end
