-- Drawings on the map from lists of shapes, as SVG map labels with callbacks, in a Mudlet that has them.
-- M.add(area, id, { z, tooltip, clickable, menu, shapes, onClick(button), onDoubleClick(button) }), where a
-- shape is { points = {x1, y1, ...}, closed, radius, fill, color, width, dash, dots, text, textColor, under }.
elro = elro or {}
local M = elro.mapdraw or {}
elro.mapdraw = M

M.items = M.items or {}       -- [area] = { [id] = { seq, sig, labels } } for the drawings on the map
M.found = M.found or {}       -- [area] = true once drawings from before a reload are in M.items
M.byLabel = M.byLabel or {}   -- [area] = { [label id] = drawing id }
M.mine = M.mine or {}         -- [area] = { [label] = true } for every label of the mapper's drawings
M.PIXELS_MAX = 2000000        -- the picture kept with a label, for hit tests, stays under this many pixels

function M.native()
  return type(setMapLabelClickCallback) == "function" and type(setMapLabelName) == "function"
end

-- ---- SVG -------------------------------------------------------------------

local function num(v)
  local s = string.format("%.3f", v):gsub("%.?0+$", "")
  return s
end

local function paint(c)
  if not c then return "none", 1 end
  return string.format("rgb(%d,%d,%d)", c[1], c[2], c[3]), (c[4] or 255) / 255
end

-- without control characters and broken letters: one of either and Mudlet draws nothing of the picture
local function clean(s)
  s = s:gsub("%c", " ")
  return (s:gsub("[\128-\255]+", function(run)
    local out, i = {}, 1
    while i <= #run do
      local b = run:byte(i)
      local n = b >= 240 and b < 245 and 4 or b >= 224 and b < 240 and 3 or b >= 194 and b < 224 and 2 or 0
      local letter = run:sub(i, i + n - 1)
      if n > 0 and #letter == n and letter:find("^.[\128-\191]+$") then
        out[#out + 1] = letter
        i = i + n
      else i = i + 1 end
    end
    return table.concat(out)
  end))
end

local function escape(s)
  return (clean(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

-- the corners of a closed loop, rounded by up to r: where each curve starts, bends to and ends.
-- to(x, y) gives the picture's coordinates
local function corners(pts, r, to)
  local n = #pts / 2
  local function v(i)
    i = (i - 1) % n + 1
    return pts[2 * i - 1], pts[2 * i]
  end
  local d = {}
  for i = 1, n do
    local x, y = v(i)
    local px, py = v(i - 1)
    local nx, ny = v(i + 1)
    local l1, l2 = math.sqrt((px - x) ^ 2 + (py - y) ^ 2), math.sqrt((nx - x) ^ 2 + (ny - y) ^ 2)
    local rr = math.min(r, l1 / 2, l2 / 2)
    local ax, ay = to(x + (px - x) / math.max(l1, 1e-9) * rr, y + (py - y) / math.max(l1, 1e-9) * rr)
    local bx, by = to(x + (nx - x) / math.max(l2, 1e-9) * rr, y + (ny - y) / math.max(l2, 1e-9) * rr)
    local cx, cy = to(x, y)
    d[i] = { ax, ay, cx, cy, bx, by }
  end
  return d
end

local function rounded(loop)
  local d = {}
  for i, c in ipairs(loop) do
    d[#d + 1] = (i == 1 and "M" or "L") .. num(c[1]) .. " " .. num(c[2])
    d[#d + 1] = "Q" .. num(c[3]) .. " " .. num(c[4]) .. " " .. num(c[5]) .. " " .. num(c[6])
  end
  return table.concat(d, " ") .. " Z"
end

-- the same loop as points, its curves in short straight steps
local function flat(loop)
  local out = {}
  for _, c in ipairs(loop) do
    for i = 0, 8 do
      local t = i / 8
      local a, b, e = (1 - t) ^ 2, 2 * t * (1 - t), t ^ 2
      out[#out + 1] = a * c[1] + b * c[3] + e * c[5]
      out[#out + 1] = a * c[2] + b * c[4] + e * c[6]
    end
  end
  out[#out + 1], out[#out + 2] = out[1], out[2]
  return out
end

-- a line through points as path data of separate dashes: Mudlet keeps no SVG that has stroke-dasharray.
-- In steps from point to point, since a large map's borders are thousands of dashes
local function dashes(pts, on, off)
  local out, px, py = {}, 0, 0
  local function go(draw, x, y)
    x, y = math.floor(x * 10 + 0.5), math.floor(y * 10 + 0.5)
    local dx, dy = x - px, y - py
    px, py = x, y
    if not draw then out[#out + 1] = "m" .. num(dx / 10) .. " " .. num(dy / 10)
    elseif dx ~= 0 and dy ~= 0 then out[#out + 1] = "l" .. num(dx / 10) .. " " .. num(dy / 10)
    elseif dx ~= 0 then out[#out + 1] = "h" .. num(dx / 10)
    elseif dy ~= 0 then out[#out + 1] = "v" .. num(dy / 10) end
  end
  local draw, left = true, on
  go(false, pts[1], pts[2])
  for i = 3, #pts - 1, 2 do
    local x, y, x2, y2 = pts[i - 2], pts[i - 1], pts[i], pts[i + 1]
    local len, at = math.sqrt((x2 - x) ^ 2 + (y2 - y) ^ 2), 0
    while at + left <= len and len > 0 do
      at = at + left
      go(draw, x + (x2 - x) * at / len, y + (y2 - y) * at / len)
      draw = not draw
      left = draw and on or off
    end
    left = left - (len - at)
    if draw then go(true, x2, y2) end
  end
  return table.concat(out)
end

-- what the shapes take up on the map, strokes included: left, right, bottom, top
function M.bounds(shapes, into)
  local box = into or { math.huge, -math.huge, math.huge, -math.huge }
  for _, s in ipairs(shapes) do
    local pad = (s.width or 0.05) + 0.02
    for i = 1, #s.points - 1, 2 do
      box[1], box[2] = math.min(box[1], s.points[i] - pad), math.max(box[2], s.points[i] + pad)
      box[3], box[4] = math.min(box[3], s.points[i + 1] - pad), math.max(box[4], s.points[i + 1] + pad)
    end
  end
  return box
end

-- the shape as it is drawn under the pointer: gold strokes twice as wide, fills lighter
function M.lit(s)
  local c = {}
  for k, v in pairs(s) do c[k] = v end
  if (s.width or 0.05) > 0 then
    c.width, c.color = (s.width or 0.05) * 2, { 255, 225, 140, 255 }
  end
  if s.fill then
    local f = s.fill
    local function up(v) return math.floor(v + (255 - v) * 0.3) end
    c.fill = { up(f[1]), up(f[2]), up(f[3]), f[4] }
  end
  return c
end

-- the shapes as one SVG document, and where it goes on the map: its left, top, width and height. Given
-- bounds, it spans those, so two pictures of one drawing line up.
function M.svg(shapes, bounds)
  local box = bounds or M.bounds(shapes)
  local l, r, b, t = box[1], box[2], box[3], box[4]
  if #shapes == 0 or l == math.huge then return nil end
  local w, h = r - l, t - b
  -- the picture counts in hundredths of a room: Qt rounds a font size under one unit up
  local U = 100
  local function to(x, y) return (x - l) * U, (t - y) * U end
  local out = { string.format('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %s %s">', num(w * U), num(h * U)) }
  for _, s in ipairs(shapes) do
    local width = (s.width or 0.05) * U
    local stroke, strokeOpacity = paint(width > 0 and s.color or nil)
    local fill, fillOpacity = paint(s.closed and s.fill or nil)
    local broken = (s.dots or s.dash) and width > 0
    local inside = string.format('fill="%s" fill-opacity="%s"', fill, num(fillOpacity))
    local line = string.format('stroke="%s" stroke-opacity="%s" stroke-width="%s" stroke-linejoin="round"', stroke, num(strokeOpacity), num(width))
    local pts
    if s.closed then
      local loop = corners(s.points, s.radius or 0, to)
      if not broken then out[#out + 1] = string.format('<path d="%s" %s %s/>', rounded(loop), inside, line)
      elseif fill ~= "none" then out[#out + 1] = string.format('<path d="%s" %s/>', rounded(loop), inside) end
      pts = broken and flat(loop)
    else
      pts = {}
      for i = 1, #s.points - 1, 2 do pts[i], pts[i + 1] = to(s.points[i], s.points[i + 1]) end
      if not broken then
        local p = {}
        for i = 1, #pts, 2 do p[#p + 1] = num(pts[i]) .. "," .. num(pts[i + 1]) end
        out[#out + 1] = string.format('<polyline points="%s" %s %s/>', table.concat(p, " "), inside, line)
      end
    end
    if broken and stroke ~= "none" then
      out[#out + 1] = string.format('<path d="%s" fill="none" %s/>', dashes(pts, (s.dots and 1 or 4) * width, 2 * width), line)
    end
    if s.text and s.text ~= "" then
      -- as large as the shape's height allows, shrunk to its width
      local sl, sr, sb, st = math.huge, -math.huge, math.huge, -math.huge
      for i = 1, #s.points - 1, 2 do
        sl, sr = math.min(sl, s.points[i]), math.max(sr, s.points[i])
        sb, st = math.min(sb, s.points[i + 1]), math.max(st, s.points[i + 1])
      end
      local bw, bh = sr - sl, st - sb
      local size = math.min(bh * 0.6, (bw - 0.4 * bh) / math.max(1, #s.text * 0.55)) * U
      if size > 0 then
        local cx, cy = to((sl + sr) / 2, (sb + st) / 2)
        local tc, to_ = paint(s.textColor or { 255, 255, 255 })
        out[#out + 1] = string.format('<text x="%s" y="%s" font-family="sans-serif" font-size="%s" text-anchor="middle" fill="%s" fill-opacity="%s">%s</text>',
          num(cx), num(cy + size * 0.35), num(size), tc, num(to_), escape(s.text))
      end
    end
  end
  out[#out + 1] = "</svg>"
  return table.concat(out, "\n"), l, t, w, h
end

-- ---- labels ----------------------------------------------------------------

-- the name of a drawing's label below or over the rooms, which finds it again after a reload or an edit
function M.name(id, side) return "elro:" .. id .. ":" .. side end

local function write(doc, file)
  local path = getMudletHomeDir() .. "/" .. file
  local f = io.open(path, "w")
  if not f then return nil end
  f:write(doc)
  f:close()
  return path
end

-- what a drawing puts on the map: its pictures, under the rooms before over them, and a signature that
-- two alike share
local function prepare(id, spec)
  local sides = { under = {}, over = {} }
  for _, s in ipairs(spec.shapes or {}) do
    if #s.points >= 4 then table.insert(s.under and sides.under or sides.over, s) end
  end
  local slots, sig = {}, { spec.z or 0, spec.tooltip or "", tostring(spec.clickable or false), spec.menu or "" }
  for _, side in ipairs({ "under", "over" }) do
    local shapes = sides[side]
    if #shapes > 0 then
      -- a clickable drawing is lit under the pointer, as a whole only where it is one label
      local lit
      if spec.clickable and (side == "over" or #sides.over == 0) then
        lit = {}
        for i, s in ipairs(shapes) do lit[i] = M.lit(s) end
      end
      local bounds = M.bounds(shapes)
      if lit then M.bounds(lit, bounds) end
      local doc, x, y, w, h = M.svg(shapes, bounds)
      if doc then
        slots[#slots + 1] = { doc = doc, x = x, y = y, z = spec.z or 0, w = w, h = h, onTop = side == "over",
          name = M.name(id, side), lit = lit, bounds = bounds,
          zoom = math.max(1, math.min(32, math.sqrt(M.PIXELS_MAX / math.max(w * h, 1e-9)))) }
        sig[#sig + 1] = table.concat({ side, x, y, w, h, doc }, " ")
      end
    end
  end
  return slots, table.concat(sig, "\n")
end

-- one picture as a label; `tiny`: a speck that only takes a number
local function make(aid, s, path, tiny)
  local id = createMapImageLabel(aid, path, s.x, s.y, s.z, tiny and 0.1 or s.w, tiny and 0.1 or s.h, tiny and 1 or s.zoom, s.onTop, true)
  return type(id) == "number" and id >= 0 and id or nil
end

local function light(aid, id, s)
  local hoverPath = s.lit and write((M.svg(s.lit, s.bounds)), "elro_mapdraw_lit.svg")
  if hoverPath then setMapLabelHoverImage(aid, id, hoverPath) end
end

local function made(aid, id, s)
  M.mine[aid] = M.mine[aid] or {}
  M.mine[aid][id] = true
  setMapLabelName(aid, id, s.name)
end

-- the picture over every other of the mapper's
local function make_last(aid, s)
  local path = write(s.doc, "elro_mapdraw.svg")
  local id = path and make(aid, s, path)
  if not id then return nil end
  -- Mudlet gives a label the lowest free number and draws higher ones over it: numbers freed below
  -- the mapper's others are filled until this one lies over them
  M.mine[aid] = M.mine[aid] or {}
  local top, fill, there = -1, {}, getMapLabels(aid) or {}
  for lab in pairs(M.mine[aid]) do
    if there[lab] then top = math.max(top, lab) else M.mine[aid][lab] = nil end
  end
  if id < top then
    -- the picture itself comes last; specks fill the numbers
    deleteMapLabel(aid, id)
    repeat
      id = make(aid, s, path, true)
      fill[#fill + 1] = id
    until not id or id >= top - 1 or #fill >= 1000
    id = make(aid, s, path)
  end
  for _, f in ipairs(fill) do deleteMapLabel(aid, f) end
  if id then made(aid, id, s) light(aid, id, s) end
  return id
end

-- the drawing is on the map with these labels: the ones over the rooms take the mouse where there are
-- any, else the ones under them
local function finish(aid, id, spec, sig, seq, labels)
  M.items[aid] = M.items[aid] or {}
  M.items[aid][id] = { seq = seq, sig = sig, labels = labels }
  M.byLabel[aid] = M.byLabel[aid] or {}
  local lab = labels[#labels]
  if not lab then return end
  M.byLabel[aid][lab] = id
  if spec.tooltip then setMapLabelToolTip(aid, lab, spec.tooltip) end
  if spec.clickable then
    setMapLabelCursor(aid, lab, "PointingHand")
    if spec.onClick then
      setMapLabelClickCallback(aid, lab, function(event) spec.onClick(event.button) end)
    end
    if spec.onDoubleClick then
      setMapLabelDoubleClickCallback(aid, lab, function(event) spec.onDoubleClick(event.button) end)
    end
    if spec.menu then setMapLabelMenu(aid, lab, spec.menu) end
  end
end

local function next_seq() M.seq = (M.seq or 0) + 1 return M.seq end
local function noted(aid) return M.round and M.round.aid == aid and M.round or nil end

function M.add(aid, id, spec)
  local r = noted(aid)
  if r then r.items[id] = { seq = next_seq(), spec = spec } return end
  M.remove(aid, id)
  if not M.native() then return end
  local slots, sig = prepare(id, spec)
  local labels = {}
  for _, s in ipairs(slots) do labels[#labels + 1] = make_last(aid, s) end
  finish(aid, id, spec, sig, next_seq(), labels)
end

-- labels are found by name, so also ones drawn before a reload, wherever the map editor moved them
function M.remove(aid, id)
  local r = noted(aid)
  if r then r.items[id] = nil return end
  if not M.native() then return end
  if M.items[aid] then M.items[aid][id] = nil end
  for _, side in ipairs({ "under", "over" }) do
    local lab = getMapLabelId(aid, M.name(id, side))
    if lab then
      if M.byLabel[aid] then M.byLabel[aid][lab] = nil end
      if M.mine[aid] then M.mine[aid][lab] = nil end
      deleteMapLabel(aid, lab)
    end
  end
end

-- lists the drawings already on the map, once per area, as reading a label's name encodes its whole picture
local function find(aid)
  if M.found[aid] then return end
  M.found[aid] = true
  M.items[aid] = M.items[aid] or {}
  for lab, text in pairs(getMapLabels(aid) or {}) do
    local t = text == "" and getMapLabel(aid, lab)
    local id = type(t) == "table" and t.Name and t.Name:match("^elro:(.+):[a-z]+$")
    if id then
      M.items[aid][id] = { seq = lab - 1e9 }
      M.mine[aid] = M.mine[aid] or {}
      M.mine[aid][lab] = true
    end
  end
end

-- removes every drawing in the area whose id matches the pattern, also ones from before a reload
function M.sweep(aid, pattern)
  if not M.native() then return end
  find(aid)
  local ids, r = {}, noted(aid)
  for id in pairs(r and r.items or M.items[aid]) do
    if id:match(pattern) then ids[#ids + 1] = id end
  end
  for _, id in ipairs(ids) do M.remove(aid, id) end
end

function M.sweep_all(pattern)
  if not M.native() then return end
  for _, aid in pairs(getAreaTable() or {}) do M.sweep(aid, pattern) end
end

-- ---- rounds ----------------------------------------------------------------
-- While M.round is a round of an area, its adds, removes and sweeps are only noted there. M.commit then
-- changes the drawings that came out different and leaves the others on the map.
function M.begin(aid)
  M.unfill(aid)
  find(aid)
  local r = { aid = aid, items = {} }
  for id, d in pairs(M.items[aid]) do r.items[id] = d end
  return r
end

-- Labels nobody sees that hold the free numbers below where a round is at, so what it makes next lies over
-- what it has done; they go at its end, or when it is given up.
M.BLANK = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><rect width="1" height="1" fill-opacity="0"/></svg>'
M.fill = M.fill or {}         -- [area] = their numbers
function M.unfill(aid)
  for _, f in ipairs(M.fill[aid] or {}) do deleteMapLabel(aid, f) end
  M.fill[aid] = nil
end

-- tick() is called between drawings, and may let the game go on
function M.commit(r, tick)
  local aid = r.aid
  local list = {}
  for id, d in pairs(r.items) do list[#list + 1] = { id = id, d = d } end
  table.sort(list, function(a, b) return a.d.seq < b.d.seq end)
  local gone = {}
  for id in pairs(M.items[aid] or {}) do if not r.items[id] then gone[#gone + 1] = id end end
  for _, id in ipairs(gone) do M.remove(aid, id) tick() end
  -- the ones that stay: alike, and still over those before them
  local there, last = getMapLabels(aid) or {}, -1
  for _, e in ipairs(list) do
    local now = (M.items[aid] or {})[e.id]
    if e.d.spec then e.slots, e.sig = prepare(e.id, e.d.spec) end
    local ok = now and now.labels and (not e.d.spec or now.sig == e.sig and #now.labels == #e.slots)
    local at = last
    for _, lab in ipairs(ok and now.labels or {}) do
      if there[lab] and lab > at then at = lab else ok = false end
    end
    if ok then e.keep, last = now.labels, at end
    tick()
  end
  local at, unlit = -1, {}
  for i, e in ipairs(list) do
    if e.keep then
      M.items[aid][e.id].seq = e.d.seq
      at = e.keep[#e.keep] or at
    elseif e.d.spec then
      M.remove(aid, e.id)
      local labels, lit = {}, false
      for _, s in ipairs(e.slots) do
        -- the next one that stays has to lie over this; with no number free between, it is made again
        there = getMapLabels(aid) or {}
        local free = at + 1
        while there[free] do free = free + 1 end
        for j = i + 1, #list do
          local k = list[j]
          if k.keep and #k.keep > 0 then
            if k.keep[1] > free then break end
            if k.d.spec then k.keep = nil M.remove(aid, k.id)
              free = at + 1
              there = getMapLabels(aid) or {}
              while there[free] do free = free + 1 end
            else break end
          end
        end
        local blank
        for n = 0, free - 1 do
          if not there[n] then
            blank = blank or write(M.BLANK, "elro_mapdraw.svg")
            M.fill[aid] = M.fill[aid] or {}
            table.insert(M.fill[aid], blank and make(aid, s, blank, true))
          end
        end
        local path = write(s.doc, "elro_mapdraw.svg")
        local id = path and make(aid, s, path)
        if id then made(aid, id, s) labels[#labels + 1], at = id, id end
        if id and s.lit then lit = true unlit[#unlit + 1] = { e, id, s } end
      end
      finish(aid, e.id, e.d.spec, not lit and e.sig or nil, e.d.seq, labels)
      tick()
    end
  end
  M.unfill(aid)
  -- how they look under the pointer comes last; until it has that a drawing has no signature, so a round
  -- given up before makes the next one make it again
  for _, u in ipairs(unlit) do
    tick()
    light(aid, u[2], u[3])
    M.items[aid][u[1].id].sig = u[1].sig
  end
end


-- another map is loaded: this one's drawings went with it
function M.forget() M.items, M.found, M.byLabel, M.mine, M.fill = {}, {}, {}, {}, {} end

-- the area and drawing id a menu entry's event names by its area and label
function M.menu_target(a, b)
  local aid = tonumber(a)
  return aid, (M.byLabel[aid] or {})[tonumber(b)]
end
