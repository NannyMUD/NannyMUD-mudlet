-- Flags: the name of the area a blue cross-area stub leads to, as a small map label at the
-- stub's tip. On unless 'mapflags off'. Mudlet saves labels with the map, so every flag's text
-- starts with an invisible marker: a sweep finds and deletes all of ours, and nothing else.

elro.flags = elro.flags or {}
local F = elro.flags
F.MARK = "\226\128\139\226\128\140"          -- zero-width space + zero-width non-joiner
F.at = F.at or {}                            -- [room][dir] = { area, label id, rect }
-- a label is a picture drawn at this font and stretched to the map: a big font shrunk stays
-- sharp, a small one enlarged blurs. The zoom (higher is smaller) is corrected by measure.
F.font = F.font or 24
F.zoom = F.zoom or 120
F.chars = F.chars or 12
F.height = F.height or 0.32                  -- a flag's height in map units (a room is 1 apart)
F.stats = F.stats or { tried = 0, made = 0, failed = 0, err = nil }
-- one character's size in map units: Mudlet's own label size does not follow font and zoom
-- alike in every profile, so each flag is read back (measure) and these follow what it says
local function cw() return F.cw or 0.12 end
local function ch() return F.ch or F.height end

-- label `lid`'s drawn width and height, from Mudlet, or nil
local function measure(aid, lid)
  if type(getMapLabel) ~= "function" then return nil end
  local ok, L = pcall(getMapLabel, aid, lid)
  local w = ok and type(L) == "table" and tonumber(L.Width or L.width)
  local h = ok and type(L) == "table" and tonumber(L.Height or L.height)
  if not w or not h or w <= 0 or h <= 0 then return nil end
  return w, h
end

function F.on()
  if F.state == nil then
    local ok, s = pcall(getMapUserData, "elro.flags")
    F.state = not (ok and s == "off")
  end
  return F.state
end

local function is_ours(text) return type(text) == "string" and text:sub(1, #F.MARK) == F.MARK end

local function delete(aid, lid)
  if type(deleteMapLabel) == "function" then pcall(deleteMapLabel, aid, lid) end
end

-- every flag in every area, including ones left in the map file by an earlier session
function F.sweep()
  F.at, F.cells = {}, {}
  if type(getMapLabels) ~= "function" or type(getAreaTable) ~= "function" then return 0 end
  local n = 0
  for _, aid in pairs(getAreaTable() or {}) do
    local ok, ls = pcall(getMapLabels, aid)
    if ok and type(ls) == "table" then
      for lid, text in pairs(ls) do
        if is_ours(text) then delete(aid, lid) ; n = n + 1 end
      end
    end
  end
  return n
end

-- the flags of these rooms, before they are drawn again
function F.clear(roomMap)
  F.cells = {}                               -- rooms may have moved: occupancy is read afresh
  local there = {}
  for r in pairs(roomMap) do
    for _, L in pairs(F.at[r] or {}) do
      -- a flag deleted by hand frees its number, which a label of the player's may have now
      if not there[L[1]] then
        local ok, ls = pcall(getMapLabels, L[1])
        there[L[1]] = ok and type(ls) == "table" and ls or {}
      end
      if is_ours(there[L[1]][L[2]]) then delete(L[1], L[2]) end
    end
    F.at[r] = nil
  end
end

-- another map is loaded, which has its own flags and setting
function F.forget() F.at, F.cells, F.g, F.r, F.state = {}, {}, nil, nil, nil end

-- the cells of an area holding a room, read once per drawing
local function cells(aid)
  local c = F.cells[aid]
  if c then return c end
  c = {}
  for _, r in ipairs(elro.cs_area_rooms(aid)) do
    local x, y, z = getRoomCoordinates(r)
    if x then c[math.floor(x + 0.5) .. ":" .. math.floor(y + 0.5) .. ":" .. (z or 0)] = true end
  end
  F.cells[aid] = c
  return c
end

-- how much a label's rectangle (x0, y0 top-left; y grows up) covers: rooms count double,
-- other flags once
local function cover(aid, z, x0, y0, w, h)
  local c = cells(aid)
  local R = 0.35                             -- a room's drawn radius, about
  local n = 0
  for gx = math.floor(x0 - R + 0.5), math.floor(x0 + w + R + 0.5) do
    for gy = math.floor(y0 - h - R + 0.5), math.floor(y0 + R + 0.5) do
      if c[gx .. ":" .. gy .. ":" .. z]
         and gx + R > x0 and gx - R < x0 + w and gy + R > y0 - h and gy - R < y0 then
        n = n + 2
      end
    end
  end
  -- a margin: the drawn text runs a little past the size Mudlet reports
  local M = 0.1
  for _, byDir in pairs(F.at) do
    for _, L in pairs(byDir) do
      local q = L[3]
      if L[1] == aid and q[5] == z and q[1] - M < x0 + w and q[1] + q[3] + M > x0
         and q[2] - q[4] - M < y0 and q[2] + M > y0 - h then
        n = n + 1
      end
    end
  end
  return n
end

-- whether a flag with this name already stands within two cells of the tip
local function said_nearby(aid, z, name, hx, hy)
  for _, byDir in pairs(F.at) do
    for _, L in pairs(byDir) do
      local q = L[3]
      if L[1] == aid and q[5] == z and q[6] == name
         and math.abs(q[1] + q[3] / 2 - hx) <= 2 and math.abs(q[2] - q[4] / 2 - hy) <= 2 then
        return true
      end
    end
  end
  return false
end

-- where a flag may go, best first: past the tip along the stub, then beside the stub
local function spots(del, hx, hy, w, h, g)
  local dx, dy = del[1], del[2]
  local out = {}
  local function at(x, y) out[#out + 1] = { x, y } end
  local ax = dx > 0 and hx + g or dx < 0 and hx - w - g or hx - w / 2
  local ay = dy > 0 and hy + h + g or dy < 0 and hy - g or hy + h / 2
  at(ax, ay)
  if dy == 0 then
    at(ax, hy + h + g) ; at(ax, hy - g)                          -- above, below
  elseif dx == 0 then
    at(hx + g, ay) ; at(hx - w - g, ay)                          -- right, left
  else
    at(ax, hy + h / 2) ; at(hx - w / 2, ay)
  end
  -- the same again half a cell further out, for a crowded spot
  local n = #out
  for i = 1, n do out[#out + 1] = { out[i][1] + dx * 0.5, out[i][2] + dy * 0.5 } end
  return out
end

-- a flag for the stub of `room` going `d` (delta del) to `dest`; the stub tip is (hx, hy)
-- a client that draws area boxes itself gets those instead of labels
function F.native() return elro.transitions ~= nil and elro.transitions.native() end

function F.add(room, d, del, dest, hx, hy, z)
  if not F.on() or F.native() or type(createMapLabel) ~= "function" then return end
  F.stats.tried = F.stats.tried + 1
  local name = elro.area_label and elro.area_label(dest)
  if not name or name == "" then F.stats.failed = F.stats.failed + 1 ; F.stats.err = "no area name" return end
  if #name > F.chars then name = name:sub(1, F.chars - 1) .. "." end
  local aid = getRoomArea(room)
  if said_nearby(aid, z, name, hx, hy) then F.stats.shared = (F.stats.shared or 0) + 1 return end
  local w, h, pick, ok, lid
  for try = 1, 3 do
    w, h = #name * cw(), ch()
    -- the spot covering least, the first of equals
    local best
    for _, s in ipairs(spots(del, hx, hy, w, h, 0.05)) do
      local n = cover(aid, z, s[1], s[2], w, h)
      if not best or n < best then best, pick = n, s end
      if n == 0 then break end
    end
    ok, lid = pcall(createMapLabel, aid, F.MARK .. name, pick[1], pick[2], z,
                    255, 255, 255, 40, 90, 170, F.zoom, F.font, true, false)
    if not ok or lid == nil or (tonumber(lid) or 0) < 0 then
      F.stats.failed = F.stats.failed + 1 ; F.stats.err = tostring(lid)
      return
    end
    -- the real size: a wrong height corrects the zoom, a wrong guess places it again
    local mw, mh = measure(aid, lid)
    if not mw then break end
    local scale = F.height / mh
    if math.abs(scale - 1) > 0.15 then F.zoom = math.max(10, math.min(400, F.zoom / scale)) end
    F.cw, F.ch = mw / #name * scale, mh * scale
    local good = math.abs(scale - 1) <= 0.15 and math.abs(mw - w) <= 0.15 * w + 0.05
                 and math.abs(mh - h) <= 0.15 * h + 0.05
    if good or try == 3 then w, h = mw, mh ; break end
    delete(aid, lid)
  end
  F.stats.made = F.stats.made + 1
  F.at[room] = F.at[room] or {}
  local old = F.at[room][d]
  if old then delete(old[1], old[2]) end
  F.at[room][d] = { aid, lid, { pick[1], pick[2], w, h, z, name } }
  if F.add_tag then F.add_tag(room, d, dest, F.at[room][d][3]) end
  if F.add_nested then F.add_nested(room, d, dest, F.at[room][d][3]) end
end

-- Areas by the areas their exits lead into: [a][b] = the room b is first entered at from a.
-- Read from the whole map, kept a few seconds: a drawing asks for it once per arrow
F.NEST = F.NEST or 5
function F.graph()
  local now = os.time()
  if F.g and now - (F.gAt or 0) < 10 then return F.g end
  local g = {}
  local function add(a, to)
    if to == elro.OFF_ROOM or to == elro.FRONTIER_ROOM or not roomExists(to) then return end
    local b = getRoomArea(to)
    if not b or b == a then return end
    g[a] = g[a] or {}
    if not g[a][b] or to < g[a][b] then g[a][b] = to end
  end
  for r in pairs(elro.cs_all_rooms()) do
    local a = getRoomArea(r)
    for _, to in pairs(getRoomExits(r) or {}) do add(a, to) end
    for _, s in ipairs(elro.special_list(r)) do add(a, s.to) end
  end
  F.g, F.gAt, F.r = g, now, {}
  return g
end

local function world_id() return (getAreaTable() or {})["world"] end

-- The areas the rooms joined to `entry` inside its own area lead into: [area] = the room first
-- entered there. Only those rooms: a piece of the same area elsewhere (a room of it inside
-- another land) is not reached this way. Kept with the graph
local function reach(entry)
  F.r = (F.g and F.r) or {}
  if F.r[entry] then return F.r[entry] end
  local a = getRoomArea(entry)
  local seen, stack, out = { [entry] = true }, { entry }, {}
  local function step(to)
    if to == elro.OFF_ROOM or to == elro.FRONTIER_ROOM or not roomExists(to) then return end
    local b = getRoomArea(to)
    if b == a then
      if not seen[to] then seen[to] = true ; stack[#stack + 1] = to end
    elseif b and (not out[b] or to < out[b]) then
      out[b] = to
    end
  end
  while #stack > 0 do
    local r = table.remove(stack)
    for _, to in pairs(getRoomExits(r) or {}) do step(to) end
    for _, s in ipairs(elro.special_list(r)) do step(s.to) end
  end
  F.r[entry] = out
  return out
end

-- The areas behind the room `entry`, never back into the world: those its part of its area
-- leads into, and with depth 2 theirs too. Each { aid, entry room, through (area), depth }
function F.behind(entry, depth)
  F.graph()
  local root = world_id()
  local seen, out, ring = { [getRoomArea(entry)] = true, [root or -1] = true }, {}, { entry }
  for d = 1, depth or 1 do
    local nextRing = {}
    for _, e in ipairs(ring) do
      local kids = {}
      for b, to in pairs(reach(e)) do kids[#kids + 1] = { b, to } end
      table.sort(kids, function(x, y) return (elro.areaName(x[1]) or "") < (elro.areaName(y[1]) or "") end)
      for _, k in ipairs(kids) do
        if not seen[k[1]] then
          seen[k[1]] = true
          out[#out + 1] = { aid = k[1], entry = k[2], through = getRoomArea(e), depth = d }
          nextRing[#nextRing + 1] = k[2]
        end
      end
    end
    ring = nextRing
  end
  return out
end

-- Under a world arrow's flag, the areas only reached through the one it leads to
local function add_nested(room, d, dest, rect)
  local root = world_id()
  if not root or getRoomArea(room) ~= root then return end
  local direct = F.graph()[root] or {}
  local aid, z, n = getRoomArea(room), rect[5], 0
  for _, b in ipairs(F.behind(dest, 1)) do
    if not direct[b.aid] and n < F.NEST then
      n = n + 1
      local name = "> " .. (elro.area_title(b.aid) or "?")
      if #name > F.chars + 4 then name = name:sub(1, F.chars + 3) .. "." end
      local w, h = #name * cw(), ch()
      local x, y = rect[1] + 0.15, rect[2] - rect[4] * n * 1.05
      if cover(aid, z, x, y, w, h) > 0 then y = rect[2] + rect[4] * n * 1.05 end
      local ok, lid = pcall(createMapLabel, aid, F.MARK .. name, x, y, z,
                            220, 225, 235, 25, 45, 90, F.zoom, F.font, true, false)
      if ok and lid and (tonumber(lid) or 0) >= 0 then
        F.at[room][d .. ">" .. n] = { aid, lid, { x, y, w, h, z, name } }
      end
    end
  end
end
F.add_nested = add_nested

-- under a flag, what a new player finds in that area, in the legend's colour
function F.add_tag(room, d, dest, rect)
  local tag = elro.starter and elro.starter.flag and elro.starter.flag(getRoomArea(dest))
  if not tag then return end
  local aid, z = getRoomArea(room), rect[5]
  local w, h = #tag.text * cw(), ch()
  local x, y = rect[1], rect[2] + rect[4] * 1.05
  if cover(aid, z, x, y, w, h) > 0 then y = rect[2] - rect[4] * 1.05 end
  local ok, lid = pcall(createMapLabel, aid, F.MARK .. tag.text, x, y, z,
                        0, 0, 0, tag.col[1], tag.col[2], tag.col[3], F.zoom, F.font, true, false)
  if ok and lid and (tonumber(lid) or 0) >= 0 then
    F.at[room][d .. "+"] = { aid, lid, { x, y, w, h, z, tag.text } }
  end
end

-- A click on a room with ways to other areas: each area, and those behind it, as links to walk there
function elro.list_behind(room)
  if not room or not roomExists(room) then return end
  local here = getRoomArea(room)
  local firsts, seen = {}, {}
  local function add(dir, to)
    if to == elro.OFF_ROOM or to == elro.FRONTIER_ROOM or not roomExists(to) then return end
    local a = getRoomArea(to)
    if a == here or seen[a] then return end
    seen[a] = true
    firsts[#firsts + 1] = { aid = a, entry = to, dir = dir }
  end
  for dir, to in pairs(getRoomExits(room) or {}) do add(dir, to) end
  for _, s in ipairs(elro.special_list(room)) do add(s.cmd, s.to) end
  if #firsts == 0 then return end
  table.sort(firsts, function(x, y) return (elro.areaName(x.aid) or "") < (elro.areaName(y.aid) or "") end)
  local function link(aid, entry)
    local name = elro.area_title(aid) or "?"
    cechoLink("<cyan>" .. name .. "<reset>", "elro.gotoRoom(" .. entry .. ")", "walk to " .. name, true)
  end
  cecho("\n<green>[elro]: from here:<reset>")
  for _, f in ipairs(firsts) do
    cecho("\n  " .. f.dir .. " \226\134\146 ")
    link(f.aid, f.entry)
    local behind = f.aid ~= world_id() and F.behind(f.entry, 2) or {}
    local shown = 0
    for _, b in ipairs(behind) do
      if shown < 12 then
        cecho(shown == 0 and "<grey>, behind it: <reset>" or "<grey>, <reset>")
        if b.depth == 2 then cecho("<grey>" .. (elro.area_title(b.through) or "?") .. " \226\134\146 <reset>") end
        link(b.aid, b.entry)
        shown = shown + 1
      end
    end
    if #behind > shown then cecho(string.format("<grey> and %d more<reset>", #behind - shown)) end
  end
  cecho("\n")
end

-- every room's flags again, after a sweep or the switch
function F.redraw_all()
  F.g, F.r = nil, nil
  F.sweep()
  F.stats = { tried = 0, made = 0, failed = 0, err = nil }
  if F.native() then elro.transitions.refresh() end
  if F.on() and not F.native() and elro.draw_area_stubs then
    local all = {}
    for id in pairs(elro.cs_all_rooms()) do all[id] = true end
    elro.draw_area_stubs(all)
  end
  if type(updateMap) == "function" then pcall(updateMap) end
end

function elro.cmd_flags(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    local s = F.stats
    cecho(string.format("\n<green>[elro]: area flags %s. 'mapflags %s' to change it.\n<reset>",
      F.on() and "on" or "off", F.on() and "off" or "on"))
    cecho(string.format("<grey>  last drawing: %d arrow(s), %d flag(s) made, %d left out as a nearby flag says it, %d failed%s<reset>\n",
      s.tried, s.made, s.shared or 0, s.failed, s.err and (" (" .. s.err .. ")") or ""))
    cecho(string.format("<grey>  size: %.2f high, %.2f a letter (zoom %.0f, font %d)%s<reset>\n",
      ch(), cw(), F.zoom, F.font, F.cw and "" or ", not measured yet"))
    return
  end
  F.state = arg == "on"
  pcall(setMapUserData, "elro.flags", arg)
  F.redraw_all()
  if type(saveMap) == "function" then pcall(saveMap) end
  if F.state and F.native() then
    cecho("\n<green>[elro]: area transitions ON: each way out of an area shows a box for the area it leads to, and the areas behind it. Click a box to view it, double-click to walk there, right-click for a menu.\n<reset>")
  else
    cecho(F.state and "\n<green>[elro]: area flags ON: each blue arrow out of an area carries the name of the area it leads to.\n<reset>"
          or "\n<green>[elro]: area flags OFF. Click a room to see where its arrows lead.\n<reset>")
  end
end

-- once the map is loaded: clear what an earlier session left, and draw them again if on
if type(tempTimer) == "function" then tempTimer(3, function() F.state = nil ; F.redraw_all() end) end
