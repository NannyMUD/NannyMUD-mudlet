-- Drawings on the map from lists of shapes, as SVG map labels with callbacks, in a Mudlet that has them.
-- M.add(area, id, { z, tooltip, clickable, menu, shapes, onClick(button), onDoubleClick(button) }), where a
-- shape is { points = {x1, y1, ...}, closed, radius, fill, color, width, dash, text, textColor, under }.
elro = elro or {}
local M = elro.mapdraw or {}
elro.mapdraw = M

M.items = M.items or {}       -- [area] = { [id] = true } for the drawings on the map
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

-- a closed loop with its corners rounded by up to r, as path data; to(x, y) gives the picture's coordinates
local function rounded(pts, r, to)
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
    d[#d + 1] = (i == 1 and "M" or "L") .. num(ax) .. " " .. num(ay)
    d[#d + 1] = "Q" .. num(cx) .. " " .. num(cy) .. " " .. num(bx) .. " " .. num(by)
  end
  return table.concat(d, " ") .. " Z"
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
    local style = string.format('fill="%s" fill-opacity="%s" stroke="%s" stroke-opacity="%s" stroke-width="%s" stroke-linejoin="round"',
      fill, num(fillOpacity), stroke, num(strokeOpacity), num(width))
    if s.dash then style = style .. string.format(' stroke-dasharray="%s %s"', num(4 * width), num(2 * width)) end
    if s.closed then
      out[#out + 1] = string.format('<path d="%s" %s/>', rounded(s.points, s.radius or 0, to), style)
    else
      local p = {}
      for i = 1, #s.points - 1, 2 do
        local x, y = to(s.points[i], s.points[i + 1])
        p[#p + 1] = num(x) .. "," .. num(y)
      end
      out[#out + 1] = string.format('<polyline points="%s" %s/>', table.concat(p, " "), style)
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

-- lit: the shapes drawn lit while the pointer is over the label, over the same bounds
local function svg_label(aid, z, shapes, onTop, name, lit)
  local bounds = M.bounds(shapes)
  if lit then M.bounds(lit, bounds) end
  local doc, x, y, w, h = M.svg(shapes, bounds)
  local path = doc and write(doc, "elro_mapdraw.svg")
  if not path then return nil end
  local zoom = math.max(1, math.min(32, math.sqrt(M.PIXELS_MAX / math.max(w * h, 1e-9))))
  local function make() return createMapImageLabel(aid, path, x, y, z, w, h, zoom, onTop, true) end
  local id = make()
  if type(id) ~= "number" or id < 0 then return nil end
  -- Mudlet gives a label the lowest free number and draws higher ones over it: numbers freed below
  -- the mapper's others are filled until this one lies over them
  M.mine[aid] = M.mine[aid] or {}
  local top, fill, there = -1, {}, getMapLabels(aid) or {}
  for lab in pairs(M.mine[aid]) do
    if there[lab] then top = math.max(top, lab) else M.mine[aid][lab] = nil end
  end
  if id >= 0 and id < top then
    -- the picture itself comes last; one of a few pixels fills the numbers
    deleteMapLabel(aid, id)
    repeat
      id = createMapImageLabel(aid, path, x, y, z, 0.1, 0.1, 1, onTop, true)
      fill[#fill + 1] = id
    until id < 0 or id >= top - 1 or #fill >= 1000
    id = make()
  end
  for _, f in ipairs(fill) do deleteMapLabel(aid, f) end
  if id < 0 then return nil end
  M.mine[aid][id] = true
  setMapLabelName(aid, id, name)
  local hoverPath = lit and write((M.svg(lit, bounds)), "elro_mapdraw_lit.svg")
  if hoverPath then setMapLabelHoverImage(aid, id, hoverPath) end
  return id
end

function M.add(aid, id, spec)
  M.remove(aid, id)
  if not M.native() then return end
  local under, over = {}, {}
  for _, s in ipairs(spec.shapes or {}) do
    if #s.points >= 4 then table.insert(s.under and under or over, s) end
  end
  -- a clickable drawing is lit under the pointer, as a whole only where it is one label
  local function lit(shapes)
    if not spec.clickable then return nil end
    local out = {}
    for i, s in ipairs(shapes) do out[i] = M.lit(s) end
    return out
  end
  local lower = svg_label(aid, spec.z or 0, under, false, M.name(id, "under"), #over == 0 and lit(under) or nil)
  local upper = svg_label(aid, spec.z or 0, over, true, M.name(id, "over"), lit(over))
  M.items[aid] = M.items[aid] or {}
  M.items[aid][id] = true
  M.byLabel[aid] = M.byLabel[aid] or {}
  -- the shapes over the rooms take the mouse where there are any, else the ones under them
  local lab = upper or lower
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

-- labels are found by name, so also ones drawn before a reload, wherever the map editor moved them
function M.remove(aid, id)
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
      M.items[aid][id] = true
      M.mine[aid] = M.mine[aid] or {}
      M.mine[aid][lab] = true
    end
  end
end

-- removes every drawing in the area whose id matches the pattern, also ones from before a reload
function M.sweep(aid, pattern)
  if not M.native() then return end
  find(aid)
  local ids = {}
  for id in pairs(M.items[aid]) do
    if id:match(pattern) then ids[#ids + 1] = id end
  end
  for _, id in ipairs(ids) do M.remove(aid, id) end
end

function M.sweep_all(pattern)
  if not M.native() then return end
  for _, aid in pairs(getAreaTable() or {}) do M.sweep(aid, pattern) end
end

-- another map is loaded: this one's drawings went with it
function M.forget() M.items, M.found, M.byLabel, M.mine = {}, {}, {}, {} end

-- the area and drawing id a menu entry's event names by its area and label
function M.menu_target(a, b)
  local aid = tonumber(a)
  return aid, (M.byLabel[aid] or {})[tonumber(b)]
end
