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
T.items = T.items or {}  -- [area] = { [id] = { area, entry } }
T.laid = T.laid or {}    -- [area] = the signature its boxes were made for
T.sent = T.sent or {}    -- [area] = the drawing ids sent there; other scripts' drawings are left alone
T.uses = T.uses or {}    -- [area] = { [menu] = true } for the menus its boxes open

function T.drop(aid)
  for _, id in ipairs(T.sent[aid] or {}) do elro.mapdraw.remove(aid, id) end
  -- also boxes drawn before the script was reloaded, which T.sent no longer lists
  elro.mapdraw.sweep(aid, "^t%d+$")
  T.sent[aid] = nil
  T.uses[aid] = nil
end
-- an earlier version filtered rooms in Mudlet; lift what it left in this session
for aid in pairs(type(setMapAreaPart) == "function" and T.part or {}) do setMapAreaPart(aid, nil) end
T.part = nil

local DIRS = {
  north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 },
  northeast = { 0.7071, 0.7071 }, northwest = { -0.7071, 0.7071 },
  southeast = { 0.7071, -0.7071 }, southwest = { -0.7071, -0.7071 },
}

function T.native() return elro.mapdraw.native() end

local function on()
  return T.native() and elro.flags and elro.flags.on and elro.flags.on()
end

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

function T.layout(aid)
  if not on() then return end
  local rooms = area_rooms(aid)
  if T.laid[aid] == #rooms then return end
  T.laid[aid] = #rooms
  T.drop(aid)
  T.items[aid] = {}

  -- what of the shown area is drawn, by level, for the free-space test
  local occ = {}
  for _, id in ipairs(rooms) do
    local x, y, z = xyz(id)
    occ[z] = occ[z] or {}
    occ[z][x .. "," .. y] = true
  end
  local placed = {}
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
  -- the free spot nearest the next cell out along the exit, avoiding spots back past the anchor
  local function place(w, h, ax, ay, dx, dy, z)
    dx, dy = norm(dx, dy)
    if len(dx, dy) < 1e-9 then dx, dy = away(ax, ay, z) end
    if len(dx, dy) < 1e-9 then dx, dy = 0, 1 end
    local reach = math.abs(dx) * w / 2 + math.abs(dy) * h / 2
    local m = math.max(math.abs(dx), math.abs(dy))
    local step = 1 + math.max(0, reach - 0.5)
    local ix, iy = ax + dx / m * step, ay + dy / m * step
    local best, bx, by = math.huge, ix, iy
    local r = 0
    while r <= T.SEARCH and r < best do
      local n = r == 0 and 1 or math.ceil(2 * math.pi * r / 0.5)
      for i = 0, n - 1 do
        local a = 2 * math.pi * i / n
        local cx, cy = ix + math.cos(a) * r, iy + math.sin(a) * r
        local along = (cx - ax) * dx + (cy - ay) * dy
        local cost = r + (along < reach and 3 or 0)
        if cost < best and free(cx, cy, w, h, z) then best, bx, by = cost, cx, cy end
      end
      r = r + 0.5
    end
    return bx, by
  end

  local home = world_id()
  -- first level: a box per canvas entered and per cluster of its doors
  local items, shown, byKey = {}, {}, {}
  for _, id in ipairs(rooms) do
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

  -- second level: what each first box's canvas leads to, nearest its entry first
  local more = {}
  local firsts = #items
  for p = 1, firsts do
    local par = items[p]
    if par.area ~= home then
      local ex, ey = xyz(par.entry)
      local found, list = {}, {}
      for _, id in ipairs(area_rooms(par.area)) do
        for _, w in ipairs(ways(id)) do
          if roomExists(w.to) and not skip(w.to) then
            local b = getRoomArea(w.to)
            if b ~= aid and b ~= par.area and b ~= home and not shown[b] and not found[b] then
              local vx, vy = xyz(id)
              found[b] = true
              list[#list + 1] = { area = b, entry = w.to, depth = 2, parent = p,
                via = id, vdx = w.dx, vdy = w.dy, dist = len(vx - ex, vy - ey) }
            end
          end
        end
      end
      table.sort(list, function(a, b) if a.dist ~= b.dist then return a.dist < b.dist end return a.entry < b.entry end)
      for i, c in ipairs(list) do
        if i <= T.MAX_CHILDREN then
          shown[c.area] = true
          items[#items + 1] = c
        end
      end
      if #list > T.MAX_CHILDREN then more[p] = #list - T.MAX_CHILDREN end
    end
  end

  -- place and send them: the lines under the rooms, so they start inside the door, and the box over them
  local n = 0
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
      shapes[#shapes + 1] = { points = l, under = true, width = 0.05, dash = b.depth > 1,
        color = b.depth == 1 and { 150, 175, 220, 200 } or { 120, 135, 170, 170 } }
    end
    local l, r, bt, t = b.x - b.w / 2, b.x + b.w / 2, b.y - b.h / 2, b.y + b.h / 2
    -- under the rooms with its lines, so the box and its lines are one picture that lights up as one
    shapes[#shapes + 1] = { closed = true, under = true, points = { l, bt, r, bt, r, t, l, t }, radius = b.h * 0.25,
      fill = fill, color = border, width = 0.04, text = b.text, textColor = text }
    local menu
    if not b.more then
      menu = b.depth == 1 and elro.can_merge(it.entry, it.doors[1].room) and T.MENU_MERGE or T.MENU
      T.menu(menu)
      T.uses[aid] = T.uses[aid] or {}
      T.uses[aid][menu] = true
    end
    T.sent[aid] = T.sent[aid] or {}
    table.insert(T.sent[aid], id)
    elro.mapdraw.add(aid, id, {
      z = b.z, clickable = true, menu = menu, shapes = shapes,
      tooltip = b.more and (b.more .. " more areas behind this one")
        or (name .. (b.tip and ("\n" .. b.tip) or "") .. "\nClick to view, double-click to walk there, right-click for more"),
      onClick = function(button) T.clicked(aid, id, button) end,
      onDoubleClick = function(button) T.double_clicked(aid, id, button) end,
    })
    if not b.more then T.items[aid][id] = { area = it.area, entry = it.entry, name = name, door = it.doors and it.doors[1] and it.doors[1].room } end
  end

  for i, it in ipairs(items) do
    local isHome = it.area == home
    -- the entry room's own area: a canvas may hold several
    local name = isHome and elro.area_title(home) or elro.area_label(it.entry) or "?"
    local tag = it.depth == 1 and not isHome and elro.starter and elro.starter.flag and elro.starter.flag(it.area)
    local w, h = box_size(name, it.depth, isHome)
    local b = { text = name, tip = tag and tag.tip, depth = it.depth, home = isHome, col = colour_of(it.entry), w = w, h = h }
    local lines = {}
    if it.depth == 1 then
      local sx, sy, cnt = 0, 0, 0
      b.z = it.doors[1].z
      for _, d in ipairs(it.doors) do
        if d.z == b.z then sx, sy, cnt = sx + d.x, sy + d.y, cnt + 1 end
      end
      b.x, b.y = place(w, h, sx / cnt, sy / cnt, it.dx, it.dy, b.z)
      for _, d in ipairs(it.doors) do
        if d.z == b.z then
          if len(d.dx, d.dy) > 1e-9 then
            local bx, by = d.x + d.dx * T.EXIT_LEG, d.y + d.dy * T.EXIT_LEG
            local tx, ty = edge_towards(b, bx, by)
            lines[#lines + 1] = { d.x, d.y, bx, by, tx, ty }
          else
            local tx, ty = edge_towards(b, d.x, d.y)
            lines[#lines + 1] = { d.x, d.y, tx, ty }
          end
        end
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
      b.x, b.y = place(w, h, ax, ay, dx, dy, b.z)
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
      tb.x, tb.y = place(tw, th, ax, ay, dx, dy, b.z)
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
      mb.x, mb.y = place(mw, mh, ax, ay, 0, -1, mb.z)
      placed[#placed + 1] = mb
      local tx, ty = edge_towards(mb, ax, ay)
      send(it, mb, { { ax, ay, tx, ty } })
    end
  end
  T.prune_menus()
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
  for aid in pairs(T.sent) do T.drop(aid) end
  -- also boxes from before a profile reset, in areas not shown since
  if not on() then elro.mapdraw.sweep_all("^t%d+$") end
  drop_menus()
  T.items, T.laid = {}, {}
end

-- after the switch or a map change: start again from the area the player is in
-- the player's room, if it is in `aid` (any area when nil)
local function me(aid)
  local id = elro.here and elro.here()
  if id and (aid == nil or getRoomArea(id) == aid) then return id end
end

function T.refresh()
  T.clear_all()
  local id = me()
  if on() and id then T.layout(getRoomArea(id)) end
  -- the area on screen may be another one
  if on() and T.shown and #area_rooms(T.shown) > 0 then T.layout(T.shown) end
end

-- the player moved: the boxes of their area, made again if it grew
function T.on_room()
  local id = me()
  if not on() or not id then return end
  T.layout(getRoomArea(id))
end

T.at = T.at or {}            -- [area] = the room it was last viewed at
T.back, T.fwd = T.back or {}, T.fwd or {}

local function view(entry)
  T.at[getRoomArea(entry)] = entry
  T.layout(getRoomArea(entry))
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
      if on() and aid then T.layout(aid) end
    end),
    registerAnonymousEventHandler("gmcp.Room.Info", function()
      if on() then tempTimer(0, T.on_room) end
    end),
  }
end
