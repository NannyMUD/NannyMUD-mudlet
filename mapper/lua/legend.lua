-- The legend pane: the map's colours in a column on the right of the map pane, with an X.
-- On by default; closing it is remembered until 'maplegend pane' brings it back.

elro.legendPane = elro.legendPane or {}
local L = elro.legendPane
L.FONT_MIN = 5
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

local function cell(fs)
  local ok, cw, ch = pcall(calcFontSize, fs)
  if not ok or type(cw) ~= "number" or cw <= 0 then return 7, 14 end
  return cw, ch
end
local lines
-- wide enough for the longest line of that form in this font
local function width(fs, form)
  local n = 0
  for _, l in ipairs(lines(form)) do n = math.max(n, #(l:gsub("<[^>]*>", ""))) end
  return math.ceil(n * cell(fs)) + 30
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
  local out = { "<0,255,255>What the colours mean<r>" }
  for _, col in ipairs(elro.legend_groups()) do
    for _, g in ipairs(col) do
      if not L.SKIP[g.title] then
        if full then out[#out + 1] = "" end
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

L.TAB_H = 20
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

local function fill()
  local c = L.console
  if not c then return end
  L.lines = lines(L._form)
  c:clear()
  if L.tab == "marks" then fill_marks(c) else c:decho(table.concat(L.lines, "\n")) end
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

local function build()
  if L.box or not elro.miniBox or type(Geyser) ~= "table" then return L.box ~= nil end
  local w = width(font_max())
  local ok = pcall(function()
    L.box = Geyser.Container:new({ name = "elroLegendBox", x = -w, y = 0, width = w, height = "100%" }, elro.miniBox)
    L.tabL = {}
    for i, t in ipairs({ { "colours", "Colours" }, { "marks", "Marks" } }) do
      local l = Geyser.Label:new({ name = "elroLegendTab" .. i, x = (i - 1) * 64 + 2, y = 1, width = 62, height = L.TAB_H - 2 }, L.box)
      l:echo(t[2])
      l:setClickCallback(function() L.show_tab(t[1]) end)
      L.tabL[t[1]] = l
    end
    style_tabs()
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
  L._font, L._form = fs, form
  local w = width(fs, form)
  pcall(function()
    L.console:setFontSize(fs)
    L.box:move(-w, 0) ; L.box:resize(w, "100%")
  end)
  if refill then fill() end
  narrow_map(w)
end

-- show it when the map is up, unless the player closed it
function L.refresh()
  if L.is_closed() or not elro.miniBox or elro.miniBox.hidden then
    if L.box then pcall(function() L.box:hide() end) end
    narrow_map(nil)
    return
  end
  if not build() then return end
  fit()
  narrow_map(width(L._font or font_max(), L._form))
  pcall(function() L.box:show() ; L.box:raise() end)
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

-- a mapupdate: a pane from before the tabs is built again; any other keeps its widgets
if L.box and not L.tabL then pcall(function() L.box:hide() end) ; L.box = nil end
if L.box then fill() end
if type(tempTimer) == "function" then tempTimer(2, function() L.refresh() end) end
