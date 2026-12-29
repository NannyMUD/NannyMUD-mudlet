-- Offline checks for lua/mapdraw.lua: the SVG made of shapes, and drawings as labels
package.path = "lua/?.lua;" .. package.path

local fails = 0
local function check(name, ok, detail)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. name .. (detail and (" " .. tostring(detail)) or ""))
end

local labels, nextLabel, calls, reads, written = {}, 0, {}, 0, nil
local function reset()
  labels, nextLabel, calls, reads, written = {}, 0, {}, 0, nil
  if elro then elro.mapdraw.items, elro.mapdraw.found = {}, {} end
end
-- the pictures stay in memory, so two runs at once do not read each other's
local realopen, pictures = io.open, {}
function io.open(path, mode)
  if not path:find("%.svg$") then return realopen(path, mode) end
  if mode == "w" then pictures[path] = "" elseif not pictures[path] then return nil end
  return { write = function(_, d) pictures[path] = pictures[path] .. d end, read = function() return pictures[path] end, close = function() end }
end
function getMudletHomeDir() return "home" end
function createMapImageLabel(aid, path, x, y, z, w, h, zoom, onTop, temporary)
  local f = io.open(path)
  written = f:read("*a")
  f:close()
  local id = nextLabel
  nextLabel = nextLabel + 1
  labels[id] = { aid = aid, X = x, Y = y, Z = z, Width = w, Height = h, Text = "", onTop = onTop, Temporary = temporary, svg = written }
  return id
end
function getMapLabel(aid, id) reads = reads + 1 return labels[id] end
function getAreaTable() return { here = 5 } end
function getMapLabels(aid)
  local t = {}
  for id in pairs(labels) do t[id] = "" end
  return t
end
function deleteMapLabel(aid, id) labels[id] = nil end
function setMapLabelName(aid, id, name)
  for other, l in pairs(labels) do
    if other ~= id and l.Name == name then return nil, "taken" end
  end
  labels[id].Name = name
  return true
end
function getMapLabelId(aid, name)
  for id, l in pairs(labels) do
    if l.Name == name then return id end
  end
end
local function setter(name)
  return function(aid, id, value) calls[#calls + 1] = { name, id, value } labels[id][name] = value end
end
setMapLabelClickCallback = setter("click")
setMapLabelDoubleClickCallback = setter("double")
setMapLabelToolTip = setter("tooltip")
setMapLabelCursor = setter("cursor")
setMapLabelMenu = setter("menu")
function setMapLabelHoverImage(aid, id, path)
  local f = io.open(path)
  labels[id].hover = f:read("*a")
  f:close()
end

elro = {}
dofile("lua/mapdraw.lua")
local M = elro.mapdraw

-- ---- SVG ----
local doc, l, t, w, h = M.svg({
  { points = { 0, 0, 2, 0, 2, 1, 0, 1 }, closed = true, radius = 0.25, fill = { 10, 20, 30, 51 }, color = { 200, 100, 50 }, width = 0.1, text = "A & <B>" },
  { points = { 0, 0, -1, -1 }, dash = true, width = 0.05, color = { 1, 2, 3 } },
})
check("bounds take the strokes in", math.abs(l - (-1.07)) < 1e-9 and math.abs(t - 1.12) < 1e-9, l .. " " .. t)
check("size", math.abs(w - 3.19) < 1e-9 and math.abs(h - 2.19) < 1e-9, w .. " " .. h)
check("viewBox in hundredths of a room", doc:find('viewBox="0 0 319 219"', 1, true) ~= nil)
check("font size in hundredths of a room", doc:find('font-size="41.558"', 1, true) ~= nil, doc:match('font%-size="[^"]*"'))
check("rounded corners as curves", select(2, doc:gsub(" Q", "")) == 4)
check("fill and its opacity", doc:find('fill="rgb(10,20,30)" fill-opacity="0.2"', 1, true) ~= nil)
check("a line has no fill", M.svg({ { points = { 0, 0, -1, -1 }, width = 0.05 } }):find('<polyline points="107,7 7,107" fill="none"', 1, true) ~= nil)
local path = doc:match('<path d="(m[^"]*)" fill="none" stroke="rgb%(1,2,3%)"')
check("no dash style, which Mudlet refuses", not doc:find("dasharray", 1, true))
check("dashes scale with the line: 20 on, 10 off", path and path:find("^m107 112l%-14.1 14.1m%-7.1 7.1l") ~= nil, path)
check("text escaped", doc:find(">A &amp; &lt;B&gt;</text>", 1, true) ~= nil)
check("no shapes, no document", M.svg({}) == nil)

-- ---- labels ----
reset()
local clicked, menuSeen
M.add(5, "box", {
  z = 2, clickable = true, menu = "m", tooltip = "tip",
  shapes = {
    { points = { 0, 0, 3, 0 }, under = true },
    { points = { 3, -1, 5, -1, 5, 1, 3, 1 }, closed = true, fill = { 1, 1, 1 } },
  },
  onClick = function(button) clicked = button end,
})
check("one label under the rooms, one over them", labels[0] and not labels[0].onTop and labels[1] and labels[1].onTop)
check("temporary, on the level asked", labels[0].Temporary and labels[1].Z == 2)
check("the label over the rooms takes the mouse", labels[1].click and labels[1].tooltip == "tip" and labels[1].menu == "m"
  and labels[1].cursor == "PointingHand" and not labels[0].click)
check("the clickable label is lit under the pointer, the other not", labels[1].hover and not labels[0].hover)
check("lit over the same bounds, in gold", labels[1].hover:match('viewBox="[^"]*"') == labels[1].svg:match('viewBox="[^"]*"')
  and labels[1].hover:find('stroke="rgb(255,225,140)"', 1, true) ~= nil, labels[1].hover:match('viewBox="[^"]*"'))
labels[1].click({ button = "LeftButton" })
check("its click reaches the drawing", clicked == "LeftButton")
local aid, id = M.menu_target(5, 1)
check("a menu entry's label is the drawing", aid == 5 and id == "box", tostring(aid) .. " " .. tostring(id))

-- the map editor may move a label; drawn again, it still goes
labels[1].X, labels[1].Y = labels[1].X + 3, labels[1].Y - 2
M.add(5, "box", { z = 2, shapes = { { points = { 0, 0, 1, 1 } } } })
check("drawn again, the old labels go, also one moved", not labels[0] and not labels[1] and labels[2])

check("labels named after the drawing", labels[2].Name == "elro:box:over")

-- a label the map editor deleted, whose id another label then took, is left alone
labels[2] = { X = 99, Y = 99, Text = "a note" }
M.remove(5, "box")
check("another's label at a reused id stays", labels[2] and labels[2].X == 99)

-- after a reload the drawings are forgotten but their labels are still on the map
reset()
M.add(5, "t1", { z = 0, shapes = { { points = { 0, 0, 1, 1 } } } })
M.add(5, "t2", { z = 0, shapes = { { points = { 0, 0, 1, 1 } } } })
M.add(5, "region:a:0", { z = 0, shapes = { { points = { 0, 0, 1, 1 } } } })
M.items, M.found = {}, {}
M.add(5, "t1", { z = 0, shapes = { { points = { 0, 0, 2, 2 } } } })
check("drawn again after a reload, the old label goes", not labels[0] and labels[3] and labels[3].Name == "elro:t1:over")
M.sweep(5, "^t%d+$")
check("a sweep takes what a pattern names and leaves the rest", not labels[1] and not labels[3] and labels[2])
local before = reads
M.sweep(5, "^t%d+$")
check("a second sweep reads no label again", before > 0 and reads == before, reads)
M.sweep_all("^region:")
check("a sweep of every area", next(labels) == nil)

-- a box and its line under the rooms are one label, lit whole
reset()
M.add(5, "box", { z = 0, clickable = true, shapes = {
  { points = { 0, 0, 3, 0 }, under = true },
  { points = { 3, -1, 5, -1, 5, 1, 3, 1 }, closed = true, under = true, fill = { 100, 100, 100 } },
} })
check("one label, lit whole", labels[0] and not labels[1] and labels[0].hover and labels[0].click == nil
  and labels[0].cursor == "PointingHand" and select(2, labels[0].hover:gsub("rgb%(255,225,140%)", "")) == 2)

-- ---- area boxes over area outlines ----
reset()
function getAreaRooms() return { 1, 2 } end
function getRoomCoordinates(id) return id * 5, 0, 0 end
function getRoomExits() return {} end
function getRoomArea() return 5 end
function roomExists() return true end
function getMapUserData() return "on" end
elro.real_area = function(id) return "area" .. id end
elro.is_hub = function() return false end
dofile("lua/transitions.lua")
elro.kv_load, elro.kv_save = function() return {} end, function() end
dofile("lua/regions.lua")
local T, R = elro.transitions, elro.regions
T.layout = function(area)
  if T.laid[area] then return end
  T.laid[area] = 2
  T.sent[area] = { "t1" }
  M.add(area, "t1", { z = 0, shapes = { { points = { 0, 0, 1, 1 }, under = true } } })
end
T.layout(5)
R.show(5)
local box, outlines, top = getMapLabelId(5, "elro:t1:under"), 0, -1
for lab, l in pairs(labels) do
  if l.Name:match("^elro:region:") then outlines, top = outlines + 1, math.max(top, lab) end
end
check("outlines drawn after a box still lie under it", box and outlines > 0 and box > top, tostring(box) .. " " .. top)

-- after a profile reset the scripts know of nothing, and 'off' still clears the map
M.items, M.found, T.sent, R.auto, R.drawn, R.laid = {}, {}, {}, {}, {}, {}
R.state = false
R.clear_all()
check("borders off after a reset", getMapLabelId(5, "elro:t1:under") and #(function()
  local left = {}
  for _, l in pairs(labels) do if l.Name:match("^elro:region:") then left[#left + 1] = l end end
  return left
end)() == 0)
T.clear_all()
check("boxes off after a reset", next(labels) == nil)

-- ---- a number freed below, as Mudlet numbers labels: the lowest free one ----
reset()
local create = createMapImageLabel
createMapImageLabel = function(...)
  nextLabel = 0
  while labels[nextLabel] do nextLabel = nextLabel + 1 end
  return create(...)
end
local square = { { points = { 0, 0, 1, 1 }, under = true } }
labels[0] = { aid = 5, Name = "someone else's", Text = "x" }
M.add(5, "region:a", { z = 0, shapes = square })
M.add(5, "region:b", { z = 0, shapes = square })
labels[0] = nil
M.add(5, "t1", { z = 0, shapes = square })
local n = 0
for _ in pairs(labels) do n = n + 1 end
check("a drawing lies over the earlier ones though a lower number is free",
  getMapLabelId(5, "elro:t1:under") > getMapLabelId(5, "elro:region:b:under") and n == 3, n)
labels = {}
M.add(5, "t2", { z = 0, shapes = square })
check("labels gone with their map hold no numbers", getMapLabelId(5, "elro:t2:under") == 0)
createMapImageLabel = create

-- ---- a Mudlet without label callbacks ----
setMapLabelClickCallback = nil
reset()
M.add(7, "o", { z = 0, shapes = { { points = { 0, 0, 1, 1 } } } })
M.remove(7, "o")
M.sweep(7, "o")
check("without label callbacks, nothing is drawn", not M.native() and next(labels) == nil)

-- text Mudlet's SVG reader would refuse: half a letter, a single old-style byte, a control character
for text, want in pairs({ ["sm\195\182rg\195"] = "sm\195\182rg", ["r\228ksm"] = "rksm", ["a\27b"] = "a b", ["\226\134\146 x"] = "\226\134\146 x" }) do
  local doc = elro.mapdraw.svg({ { closed = true, points = { 0, 0, 4, 0, 4, 1, 0, 1 }, text = text } })
  check("text made readable", doc:match(">([^<]*)</text>") == want, doc:match(">([^<]*)</text>"))
end
-- ---- rounds: only what came out different is made again ----
do
  setMapLabelClickCallback = setter("click")
  reset() ; M.forget()
  local creates = 0
  function createMapImageLabel(aid, path, x, y, z, w, h, zoom, onTop)
    local id = 0
    while labels[id] do id = id + 1 end
    labels[id] = { X = x, Y = y, onTop = onTop } ; creates = creates + 1
    return id
  end
  local function spec(n) return { z = 0, shapes = { { points = { n, 0, n + 1, 1 }, under = true } } } end
  local function order()
    local at, out = {}, {}
    for id in pairs(labels) do at[#at + 1] = id end
    table.sort(at)
    for i, id in ipairs(at) do out[i] = tostring(labels[id].Name) end
    return table.concat(out, " ")
  end
  local function round(want)
    local r = M.begin(5)
    M.round = r
    M.sweep(5, "^d")
    for _, w in ipairs(want) do M.add(5, "d" .. w[1], spec(w[2])) end
    M.round = nil
    M.commit(r, function() end)
    local out = {}
    for i, w in ipairs(want) do out[i] = "elro:d" .. w[1] .. ":under" end
    return table.concat(out, " ")
  end
  local first = { { 1, 1 }, { 2, 2 }, { 3, 3 }, { 4, 4 } }
  check("a round puts its drawings on in order", round(first) == order(), order())
  creates = 0
  round(first)
  check("the same again makes nothing", creates == 0, creates)
  first[2][2] = 7
  check("one changed is made again in its place", round(first) == order() and creates == 1, creates .. ": " .. order())
  math.randomseed(3)
  local bad = 0
  for _ = 1, 300 do
    local want, used = {}, {}
    for _ = 1, math.random(0, 9) do
      local n = math.random(1, 12)
      if not used[n] then used[n] = true want[#want + 1] = { n, math.random(1, 2) } end
    end
    if round(want) ~= order() then bad = bad + 1 end
  end
  check("any round after any other leaves its drawings in order and nothing else", bad == 0, bad)
  -- a round cut short before the lit pictures: the next one makes the drawing again, with its picture
  M.forget() reset()
  local lit = { z = 0, clickable = true, shapes = { { points = { 0, 0, 1, 1 }, under = true } } }
  local function once(tick)
    local r = M.begin(5)
    M.round = r
    M.add(5, "lit", lit)
    M.round = nil
    return pcall(M.commit, r, tick)
  end
  local function hovers() local n = 0 for _, l in pairs(labels) do if l.hover then n = n + 1 end end return n end
  once(function() if next(labels) then error("stop") end end)
  M.items[5].lit.sig = nil
  once(function() end)
  check("a drawing left without its lit picture gets it in the next round", hovers() == 1, hovers())
  M.forget()
end


print(fails == 0 and "all mapdraw checks pass" or (fails .. " mapdraw checks FAILED"))
os.exit(fails == 0 and 0 or 1)
