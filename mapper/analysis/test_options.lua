-- Offline checks for the Options tab in lua/legend.lua: each box shows its state and runs its command
local text, links = "", {}
local function widget()
  return setmetatable({}, { __index = function(_, k)
    if k == "get_width" or k == "get_height" then return function() return 600 end end
    if k == "clear" then return function() text, links = "", {} end end
    if k == "cecho" or k == "echo" or k == "decho" then
      return function(_, s) text = text .. s:gsub("<[%a_]+>", "") end
    end
    if k == "cechoLink" then
      return function(_, s, f, tip)
        s = s:gsub("<[%a_]+>", "")
        text = text .. s
        links[#links + 1] = { s, f, tip }
      end
    end
    return function() end
  end })
end
local class = { new = function() return widget() end }
Geyser = { Container = class, Label = class, MiniConsole = class }
function getMudletHomeDir() return os.getenv("TEMP") or "." end
function cecho() end

local timers = {}
function tempTimer(_, f) timers[#timers + 1] = f end
local native, conf, ran = false, { showUpperLowerLevels = false, mapStitchAreas = false }, nil
local nanny = true
function getConfig(k) return conf[k] end
local st = { starter = true, flags = true, regions = true, floors = true, mobs = true, descs = true, auto = true, follow = true, doors = true }
elro = {
  miniBox = widget(), terrainOn = true, glyphs = true, prompts = true,
  legend_groups = function() return {} end,
  mapdraw = { native = function() return native end },
  starter = { words_on = function() return st.starter end },
  prompts_on = function() return elro.prompts end,
  nanny = function() return nanny end,
  auto_on = function() return st.auto end,
}
for _, k in ipairs({ "flags", "regions", "floors", "mobs", "descs", "follow", "doors" }) do elro[k] = { on = function() return st[k] end } end
elro.legendPane = { _closed = false }
elro.miniBox.hidden = false
dofile("lua/legend.lua")
local L = elro.legendPane
local function set(t, k) return function(a) ran = a t[k] = a == "on" end end
local fns = {
  cmd_terrain = set(elro, "terrainOn"), cmd_glyphs = set(elro, "glyphs"), cmd_landmarks = set(st, "starter"),
  cmd_flags = set(st, "flags"), cmd_borders = set(st, "regions"), cmd_floors = set(st, "floors"),
  cmd_automerge = set(st, "auto"), cmd_follow = set(st, "follow"), cmd_doors = set(st, "doors"),
  cmd_mobs = set(st, "mobs"), cmd_descs = set(st, "descs"), cmd_prompts = set(elro, "prompts"),
  cmd_mapecho = set(elro, "mapEcho"), cmd_levels = set(conf, "showUpperLowerLevels"), cmd_stitch = set(conf, "mapStitchAreas"),
  cmd_stubs = function(a) ran = a if a == "edges" or a == "classic" then elro.stubMode = a else elro.stubsShown = a == "on" end end,
  vert_report = function(a) ran = a elro.vertPack, elro.vertStack = a ~= "off", a == "stack" end,
}
for k, f in pairs(fns) do elro[k] = f end
for _, f in ipairs(timers) do f() end

local fails = 0
local function check(name, ok, detail)
  if not ok then fails = fails + 1 end
  print((ok and "ok   " or "FAIL ") .. name .. (detail and (" " .. detail) or ""))
end
local rows, picks = {}, {}
for _, g in ipairs(L.OPTIONS) do
  for k = 2, #g do rows[#rows + 1] = g[k] if g[k].pick then picks[#picks + 1] = #rows end end
end

L.show_tab("options")
local waiting = 0
for i, l in ipairs(links) do
  if l[3]:find("newer version of Mudlet", 1, true) then waiting = waiting + 1 l[2]() end
end
check("two rows wait for a newer Mudlet, and say so when pointed at", #links == #rows and waiting == 2 and ran == nil and text:find("newer Mudlet", 1, true) ~= nil, waiting .. " of " .. #rows)
native = true
L.show_tab("options")
check("a newer Mudlet has them all", #links == #rows and not text:find("newer Mudlet", 1, true))
local bad = {}
for i, row in ipairs(rows) do
  if not elro[L.RUN[row[2]:match("^%S+")]] then bad[#bad + 1] = row[2] end
  if not row.pick then
    local before = links[i][1]
    links[i][2]()
    local mid = links[i][1]
    links[i][2]()
    if before:sub(1, 3) == mid:sub(1, 3) or links[i][1] ~= before then bad[#bad + 1] = before end
  end
end
check("each click turns its box, and the next turns it back", #bad == 0, table.concat(bad, ","))
bad = {}
for n = #picks, 1, -1 do
  local i = picks[n]
  links[i][2]()
  if links[i][1]:sub(1, 3) ~= "(o)" then bad[#bad + 1] = rows[i][2] end
  ran = nil
  links[i][2]()
  if ran then bad[#bad + 1] = rows[i][2] .. " again" end
end
check("a choice is marked, and clicking it again runs nothing", #bad == 0, table.concat(bad, ","))
nanny = false
L.show_tab("options")
check("another game has no rows for what only NannyMUD has", #links == #rows - 5 and not text:find("Monsters", 1, true) and not text:find("KEPT", 1, true))
nanny = true
L.show_tab("options")
elro.vertPack = false
L.options_changed()
check("with mapvert off neither floor choice is marked", not L.OPTIONS[2][2][3]() and not L.OPTIONS[2][3][3]())
elro.terrainOn = false
L.options_changed()
check("a typed command shows in the box", links[1][1]:sub(1, 3) == "[ ]", links[1][1])
L.show_tab("colours")
local had = text
L.options_changed()
check("other tabs are left alone", text == had)

-- the text's size: 40 lines, a default font with high lines and the player's with lower ones
local rows40, size, drawn = {}, nil, 0
for i = 1, 35 do rows40[i] = { name = "r" .. i, col = { 0, 0, 0 }, fg = "255,255,255" } end
elro.legend_groups = function() return { { { title = "LAND", rows = rows40 } } } end
function getFontSize() return 14 end
function getFont() return "Low" end
function calcFontSize(a, font)
  if type(a) == "string" then return size, size + 3 + drawn end      -- as the pane draws it
  return a, font == "Low" and a + 3 or a + 6
end
L.console.setFontSize = function(_, s) size = s end
local height = 500
L._font, L._fitH = nil, nil
elro.miniBox.get_height = function() return height end
L.refresh()
check("the size is measured in the pane's own font", size == 8 and L._font == 8, tostring(size))
height = 700 L.refresh()
check("a higher pane: bigger text", size == 12, tostring(size))
height = 500 L.refresh()
check("...and back", size == 8, tostring(size))
height = 700 L.refresh()
drawn, height = 1, 500
L.refresh()
check("lines drawn higher than measured: one size down", size == 7 and L._font == 7, tostring(size))

print(fails == 0 and "all passed" or (fails .. " failed"))
os.exit(fails == 0 and 0 or 1)
