-- The legend pane: the map's colours in a column on the right of the map pane, with an X.
-- On by default; closing it is remembered until 'maplegend pane' brings it back.

elro.legendPane = elro.legendPane or {}
local L = elro.legendPane
L.FONT_MIN = 5
L.TAB_W, L.TAB_H = 60, 20
-- the biggest font: two steps under the main window's, which the player chose to be readable
local function font_max()
  local ok, f = pcall(getFontSize, "main")
  if not ok or type(f) ~= "number" then f = 10 end
  return math.max(L.FONT_MIN + 1, math.min(14, f - 2))
end
L.FULL_MIN = 6                               -- below this the compact form reads better
-- the pane's own wording: short, and nothing where the name says it already
L.SHORT = {
  heal = "healing", shop = "buy and sell", landmark = "key place", newbie = "newbie area",
  track = "path, trail", sea = "open sea", waterfilled = "under water", water = "water in room",
  waterside = "by water", urban = "town, city", square = "town square", cultivated = "farmland",
  indoors = "no detail", outdoors = "no detail",
}
L.SKIP = { MAZES = true }                    -- groups left out of the pane to save room

-- a letter's size in the pane's own font: a size alone is measured in Mudlet's default one
local function cell(fs)
  local ok, cw, ch
  local okF, font = pcall(getFont, L.console and "elroLegendConsole" or "main")
  if okF and type(font) == "string" and font ~= "" then ok, cw, ch = pcall(calcFontSize, fs, font) end
  if not ok or type(cw) ~= "number" or cw <= 0 then ok, cw, ch = pcall(calcFontSize, fs) end
  if not ok or type(cw) ~= "number" or cw <= 0 then return 7, 14 end
  return cw, ch
end
local lines
-- wide enough for the longest line of that form in this font
local function width(fs, form)
  local n = 0
  for _, l in ipairs(lines(form)) do n = math.max(n, #(l:gsub("<[^>]*>", ""))) end
  return math.max(L.TAB_W * 3 + 24, math.ceil(n * cell(fs)) + 30)     -- never under the tabs and the X
end

-- a mapupdate keeps the pane built by the version before: size it again on the next refresh
L._font, L._form, L._narrowW, L._fitH = nil, nil, nil, nil

-- the map gives up the pane's width, so its own bar along the bottom stays clear
local function narrow_map(w)
  if not elro.miniMap or L._narrowW == w then return end
  L._narrowW = w
  pcall(function()
    elro.miniMap:resize(w and ("100%-" .. w .. "px") or "100%", "100%")
    elro.miniMap:reposition()
  end)
end

local function closed_marker() return getMudletHomeDir() .. "/elro_export/.legend_closed" end
function L.is_closed()
  if L._closed == nil then
    local f = io.open(closed_marker(), "r")
    L._closed = f ~= nil
    if f then f:close() end
  end
  return L._closed
end
local function remember(closed)
  L._closed = closed
  if lfs and lfs.mkdir then pcall(lfs.mkdir, getMudletHomeDir() .. "/elro_export") end
  if closed then
    local f = io.open(closed_marker(), "w")
    if f then f:write(os.date()) ; f:close() end
  else
    pcall(os.remove, closed_marker())
  end
end

-- the legend as decho lines: "full" gives each colour a row and its meaning, "compact" two
-- colours to a row with no meanings and no blank lines, for a short pane
local function swatch(r) return string.format("<%s:%d,%d,%d> %-11s <r>", r.fg, r.col[1], r.col[2], r.col[3], r.name) end
function lines(form)
  local full = form ~= "compact"
  local out = {}
  for _, col in ipairs(elro.legend_groups()) do
    for _, g in ipairs(col) do
      if not L.SKIP[g.title] then
        if full and #out > 0 then out[#out + 1] = "" end
        out[#out + 1] = "<0,200,200>" .. g.title .. "<r>"
        if full then
          for _, r in ipairs(g.rows) do out[#out + 1] = swatch(r) .. (L.SHORT[r.name] and (" " .. L.SHORT[r.name]) or "") end
        else
          for i = 1, #g.rows, 2 do
            out[#out + 1] = swatch(g.rows[i]) .. (g.rows[i + 1] and (" " .. swatch(g.rows[i + 1])) or "")
          end
        end
      end
    end
  end
  if full then
    out[#out + 1] = ""
    out[#out + 1] = "<160,160,160>Click a room for its notes.<r>"
    out[#out + 1] = "<160,160,160>Blue arrow: another area.<r>"
  end
  out[#out + 1] = "<160,160,160>'maplegend' says more.<r>"
  return out
end

-- the biggest font, full form first, at which every line fits the pane's height
local function fit_form(h)
  for _, try in ipairs({ { "full", L.FULL_MIN }, { "compact", L.FONT_MIN } }) do
    local n = #lines(try[1])
    for fs = font_max(), math.min(try[2], font_max()), -1 do
      local _, ch = cell(fs)
      if n * ch + 8 <= h then return try[1], fs end
    end
  end
  return "compact", L.FONT_MIN
end

L.tab = L.tab or "colours"

-- the Marks tab: every mark, its name walks there, x forgets it
local function fill_marks(c)
  local rows = {}
  for id in pairs(elro.cs_all_rooms()) do
    if roomExists(id) then
      for _, m in ipairs(elro.mark_names(id)) do rows[#rows + 1] = { m, id } end
    end
  end
  table.sort(rows, function(a, b) return a[1] < b[1] end)
  local cw = cell(L._font or font_max())
  local room = math.max(8, math.floor(((L.box and L.box:get_width() or 160) - 16) / cw) - 15)
  c:cechoLink("<yellow>+ Mark this room<reset>", function() elro.mark_prompt() end, "Give the room you stand in a name", true)
  c:echo("\n\n")
  for _, r in ipairs(rows) do
    local name, id = r[1], r[2]
    c:cechoLink(string.format("<cyan>%-11s<reset>", name), function() elro.cmd_return(name) end,
      "Walk to " .. (getRoomName(id) or name), true)
    local rn = (getRoomName(id) or "?"):gsub("^[Tt]he%s+", ""):gsub("^[Aa]n?%s+", "")
    if #rn > room then rn = rn:sub(1, room - 1) .. "." end
    c:echo(" " .. rn .. string.rep(" ", room - #rn) .. " ")
    c:cechoLink("<grey>x<reset>", function() elro.cmd_unmark(name) end, "Forget the mark '" .. name .. "'", true)
    c:echo("\n")
  end
  if #rows == 0 then c:cecho("<grey>No marks yet.<reset>\n") end
  c:cecho("\n<grey>Typing a mark's name walks there.<reset>")
end

-- the Options tab, in groups. A row is { text, command, on(), needs() }: a box that runs the command
-- with on or off, or with `pick` one of several choices, whose command is run as it stands
local function drawn() return elro.mapdraw and elro.mapdraw.native() end
local function config(key)
  return function()
    local ok, v = pcall(getConfig, key)
    return ok and v == true
  end
end
local function has_config(key)
  return function()
    local ok, v = pcall(getConfig, key)
    return ok and v ~= nil
  end
end
local function vert(mode)
  return function()
    if not elro.vertpack_loaded and elro.load_vertpack then elro.load_vertpack() end
    if elro.vertPack == false then return mode == "off" end
    return (elro.vertStack and "stack" or "on") == mode
  end
end
local function stubs(mode)
  return function()
    if not elro.stubshow_loaded and elro.load_stubshow then elro.load_stubshow() end
    return (elro.stubMode or "classic") == mode
  end
end
L.RUN = {
  mapterrain = "cmd_terrain", mapglyphs = "cmd_glyphs", mapstubs = "cmd_stubs", maplandmarks = "cmd_landmarks",
  mapflags = "cmd_flags", mapborders = "cmd_borders", mapfloors = "cmd_floors", maplevels = "cmd_levels",
  mapvert = "vert_report", mapmobs = "cmd_mobs", mapdesc = "cmd_descs", mapprompts = "cmd_prompts",
  mapecho = "cmd_mapecho", mapstitch = "cmd_stitch", mapautomerge = "cmd_automerge", mapfollow = "cmd_follow",
  mapdoors = "cmd_doors",
}
L.OPTIONS = {
  { "ON THE MAP",
    { "Terrain colours", "mapterrain", function() return elro.terrainOn end },
    { "Room letters", "mapglyphs", function() return elro.glyphs end },
    { "Unexplored exits", "mapstubs", function() stubs("edges")() return elro.stubsShown ~= false end },
    { "Landmark names", "maplandmarks", function() return elro.starter.words_on() end, nanny = true },
    { "Ways to other areas", "mapflags", function() return elro.flags.on() end },
    { "Area borders", "mapborders", function() return elro.regions.on() end, drawn },
    { "Floor patches", "mapfloors", function() return elro.floors.on() end, drawn },
    { "Join small areas", "mapautomerge", function() return elro.auto_on() end },
    { "Levels above, below", "maplevels", config("showUpperLowerLevels"), has_config("showUpperLowerLevels") },
    { "Neighbours in 3D", "mapstitch", config("mapStitchAreas"), has_config("mapStitchAreas") } },
  { "FLOORS",
    { "Side by side", "mapvert on", vert("on"), pick = true },
    { "On own levels, for 3D", "mapvert stack", vert("stack"), pick = true } },
  { "UNEXPLORED EXITS AS",
    { "Mudlet's stubs", "mapstubs classic", stubs("classic"), pick = true },
    { "Short lines", "mapstubs edges", stubs("edges"), pick = true } },
  { "KEPT FOR EACH ROOM", nanny = true,
    { "Monsters seen", "mapmobs", function() return elro.mobs.on() end, nanny = true },
    { "Description", "mapdesc", function() return elro.descs.on() end, nanny = true } },
  { "IN THE GAME WINDOW",
    { "Only last prompt", "mapprompts", function() return elro.prompts_on() end },
    { "Report map redraws", "mapecho", function() return elro.mapEcho == true end },
    { "Open closed doors", "mapdoors", function() return elro.doors.on() end, nanny = true },
    { "Keep up with leader", "mapfollow", function() return elro.follow.on() end, nanny = true } },
}

-- runs what a row stands for; a choice already made does nothing
function L.switch(row)
  local cmd, arg = row[2]:match("^(%S+)%s*(.*)$")
  local on = row[3]()
  if row.pick and on then return end
  elro[L.RUN[cmd]](row.pick and arg or (on and "off" or "on"))
  L.options_changed()
end

local function fill_options(c)
  local greyed
  -- rows of what only NannyMUD has are left out elsewhere
  local function here(t) return not t.nanny or elro.nanny() end
  for i, g in ipairs(L.OPTIONS) do
    if here(g) then
      if i > 1 and L._form ~= "compact" then c:echo("\n") end
      c:decho("<0,200,200>" .. g[1] .. "<r>\n")
    end
    for k = 2, #g do
      local row = g[k]
      if not here(row) then
      elseif row[4] and not row[4]() then
        greyed = true
        -- a link only for its tooltip
        c:cechoLink("<dim_grey>[ ] " .. row[1] .. "<reset>", function() end, "Needs a newer version of Mudlet than this one", true)
        c:echo("\n")
      else
        local on = row[3]()
        local box = row.pick and (on and "(o)" or "( )") or (on and "[x]" or "[ ]")
        c:cechoLink((on and "<green>" or "<grey>") .. box .. (on and "<white> " or " ") .. row[1] .. "<reset>",
          function() L.switch(row) end, row[2] .. (row.pick and "" or on and " off" or " on"), true)
        c:echo("\n")
      end
    end
  end
  if greyed then c:cecho("\n<grey>Dim: needs a newer Mudlet.<reset>") end
end

local function fill()
  local c = L.console
  if not c then return end
  L.lines = lines(L._form)
  c:clear()
  if L.tab == "marks" then fill_marks(c)
  elseif L.tab == "options" then fill_options(c)
  else c:decho(table.concat(L.lines, "\n")) end
end

local TAB_CSS = "color: %s; background-color: %s; border-radius: 3px; qproperty-alignment: AlignCenter;"
local function style_tabs()
  for key, l in pairs(L.tabL or {}) do
    local on = key == L.tab
    pcall(function() l:setStyleSheet(string.format(TAB_CSS, on and "white" or "#a0a0a0", on and "rgba(70,70,90,230)" or "rgba(30,30,38,220)")) end)
  end
end
function L.show_tab(key)
  L.tab = key
  style_tabs()
  fill()
end

-- the tabs along the top; a pane kept from before a mapupdate gets the ones it lacks
local function make_tabs()
  for i, t in ipairs({ { "colours", "Colours" }, { "options", "Options" }, { "marks", "Marks" } }) do
    local l = L.tabL[t[1]]
    if not l then
      l = Geyser.Label:new({ name = "elroLegendTab_" .. t[1], x = 0, y = 1, width = L.TAB_W - 2, height = L.TAB_H - 2 }, L.box)
      L.tabL[t[1]] = l
    end
    l:move((i - 1) * L.TAB_W + 2, 1)
    l:resize(L.TAB_W - 2, L.TAB_H - 2)
    l:echo(t[2])
    l:setClickCallback(function() L.show_tab(t[1]) end)
  end
  style_tabs()
end

local function build()
  if L.box or not elro.miniBox or type(Geyser) ~= "table" then return L.box ~= nil end
  local w = width(font_max())
  local ok = pcall(function()
    L.box = Geyser.Container:new({ name = "elroLegendBox", x = -w, y = 0, width = w, height = "100%" }, elro.miniBox)
    L.tabL = {}
    make_tabs()
    L.console = Geyser.MiniConsole:new({
      name = "elroLegendConsole", x = 0, y = L.TAB_H, width = "100%", height = "100%-" .. L.TAB_H .. "px",
      fontSize = font_max(), color = "black", scrollBar = false, autoWrap = false,
    }, L.box)
    pcall(function() L.console:setColor(12, 12, 16, 225) end)
    L.close = Geyser.Label:new({ name = "elroLegendClose", x = -20, y = 1, width = 18, height = L.TAB_H - 2 }, L.box)
    L.close:setStyleSheet("background-color: rgba(60,60,70,200); color: white; border-radius: 4px; qproperty-alignment: AlignCenter;")
    L.close:echo("&#215;")
    L.close:setClickCallback(function() L.hide(true) end)
  end)
  if not ok then L.box = nil return false end
  fill()
  return true
end

-- font and width for the pane's height now; only touches the widgets when they change
local function fit()
  local h = 0
  pcall(function() h = elro.miniBox:get_height() end)
  if h <= 0 or h == L._fitH then return end
  L._fitH = h
  local form, fs = fit_form(h - L.TAB_H)
  if fs == L._font and form == L._form then return end
  local refill = form ~= L._form
  pcall(function() L.console:setFontSize(fs) end)
  -- the pane may draw its lines a little higher than measured
  local n = #lines(form)
  while fs > L.FONT_MIN do
    local ok, _, ch = pcall(calcFontSize, "elroLegendConsole")
    if not ok or type(ch) ~= "number" or n * ch + 8 <= h - L.TAB_H then break end
    fs = fs - 1
    pcall(function() L.console:setFontSize(fs) end)
  end
  L._font, L._form = fs, form
  local w = width(fs, form)
  pcall(function()
    L.box:move(-w, 0) ; L.box:resize(w, "100%")
  end)
  if refill then fill() end
  narrow_map(w)
end

-- show it when the map is up, unless the player closed it
function L.refresh()
  if (elro.guide and elro.guide.bare()) or L.is_closed() or not elro.miniBox or elro.miniBox.hidden then
    if L.box then pcall(function() L.box:hide() end) end
    narrow_map(nil)
    return
  end
  if not build() then return end
  fit()
  narrow_map(width(L._font or font_max(), L._form))
  -- its parts too: raising a container raises only itself
  pcall(function() L.box:show() ; L.box:raiseAll() end)
  pcall(function() L.close:raise() end)
end

function L.hide(byPlayer)
  if byPlayer then
    remember(true)
    cecho("\n<green>[elro]: legend closed. 'maplegend pane' brings it back.\n<reset>")
  end
  if L.box then pcall(function() L.box:hide() end) end
  narrow_map(nil)
end

function L.open()
  remember(false)
  if L.box then L._fitH = nil ; fill() end
  L.refresh()
end

function elro.cmd_legend(arg)
  arg = (arg or ""):lower()
  if arg == "pane" then
    if L.is_closed() then
      L.open()
      cecho("\n<green>[elro]: legend shown beside the map. Its X closes it.\n<reset>")
    else
      L.hide(true)
    end
    return
  end
  elro.map_legend()
end

-- the map's right-click menu
if type(addMapEvent) == "function" and type(registerAnonymousEventHandler) == "function" then
  pcall(addMapEvent, "elro_legend", "elroMapLegend", "", "Legend (mapper)")
  if L._menuHandler and type(killAnonymousEventHandler) == "function" then pcall(killAnonymousEventHandler, L._menuHandler) end
  L._menuHandler = registerAnonymousEventHandler("elroMapLegend", function() elro.cmd_legend("pane") end)
end

-- marks added, renamed or dropped
function L.marks_changed() if L.box and L.tab == "marks" then fill() end end
-- an option changed, by a click or its command
function L.options_changed() if L.box and L.tab == "options" then fill() end end

-- a mapupdate: a pane from before the tabs is built again; any other keeps its widgets
if L.box and not L.tabL then pcall(function() L.box:hide() end) ; L.box = nil end
if L.box then pcall(make_tabs) end
-- once the modules after this one are loaded
if L.box and type(tempTimer) == "function" then tempTimer(0, function() fill() end) end
if type(tempTimer) == "function" then tempTimer(2, function() L.refresh() end) end
