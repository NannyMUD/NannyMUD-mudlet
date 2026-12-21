-- banner.lua: a strip at the top of the main window for the room you are in, from Room.Info:
-- the area and room name over a colour for the kind of place, a chip per special terrain and
-- a button per exit.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.banner = N.banner or {}
local B = N.banner
B.H = 72                                    -- the strip's height, px: room for the compass rose

-- Tooltips in the Tab hint's dark look. Qt styles a widget's tooltip from a QToolTip rule in
-- that widget's own sheet, so each label carries it; no app-wide sheet is touched.
N.TIP_CSS = " QToolTip{ background-color: #16131f; color: #d2dbea; border: 1px solid #4a4466;"
  .. " padding: 4px 6px; font-size: 9pt; opacity: 235; }"

-- a label's tooltip, its sheet given the QToolTip rule once
function N.tip(l, text)
  if not l then return end
  pcall(function()
    local css = l.stylesheet
    if type(css) == "string" and not css:find("QToolTip", 1, true) then
      -- bare declarations and a rule cannot share a sheet: Qt drops it all
      if not css:find("{", 1, true) then css = "QLabel{ " .. css .. " }" end
      l:setStyleSheet(css .. N.TIP_CSS)
    end
    l:setToolTip(text or "")
  end)
end

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function home() return getMudletHomeDir() end
local function file() return home() .. "/nanny_banner.txt" end
if B.on == nil then
  local fh = io.open(file(), "r")
  B.on = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end

-- on the tall strip the compass exits form a rose
B.ROSE = { northwest = { 0, 0 }, north = { 1, 0 }, northeast = { 2, 0 }, west = { 0, 1 }, east = { 2, 1 },
           southwest = { 0, 2 }, south = { 1, 2 }, southeast = { 2, 2 } }

-- the background colour for each environment, left to right
B.ENV = {
  forest = { "#0f3d1e", "#1f5f2e" }, jungle = { "#0b4a2a", "#2e7d32" }, swamp = { "#2f3a1c", "#4a5a2a" },
  desert = { "#7a5a22", "#b08c48" }, beach = { "#1f5f7a", "#b09858" }, sand = { "#6a5028", "#9a7c48" },
  sea = { "#0a2a5a", "#1a4f8a" }, lake = { "#123a6a", "#2a6aa0" }, river = { "#0f4a6a", "#2a7aa0" },
  water = { "#123a6a", "#2a6aa0" }, waterfilled = { "#062040", "#0d3a6a" }, waterside = { "#1f4a5a", "#3a6a5a" },
  cave = { "#16161b", "#36313c" }, underground = { "#1f1a14", "#3d3326" },
  mountain = { "#2f3a4a", "#5a6a7a" }, cliffs = { "#34343a", "#62626a" }, hills = { "#3a4a2a", "#6a7a3a" },
  meadow = { "#2f5a22", "#5a8a32" }, plain = { "#4a4a22", "#7a7a32" }, grass = { "#2a5220", "#4f7f2c" },
  garden = { "#2a5a3a", "#6a4060" }, cultivated = { "#42521c", "#6a6a26" },
  urban = { "#24243a", "#46465c" }, square = { "#363046", "#5a5070" },
  road = { "#3a2c1c", "#624c32" }, track = { "#362c1e", "#54452e" }, bridge = { "#3a3020", "#2a4a6a" },
  ice = { "#244460", "#6a90b0" }, snow = { "#3e4e64", "#8aa0b8" }, mud = { "#36281a", "#544024" },
  indoors = { "#2a1f1a", "#4a362a" }, outdoors = { "#1a2a3a", "#2a4060" },
}
B.DEFAULT = { "#1c1a26", "#2d2840" }

-- a chip per terrain, with the word on hover
B.CHIP = {
  heal = "💗", shop = "🛒", holy = "✨", unholy = "💀",
  road = "🛤️", track = "👣", bridge = "🌉",
  sea = "🌊", lake = "💧", river = "🏞️", waterfilled = "🫧", water = "💧", waterside = "🪷",
  cave = "🕳️", underground = "⛏️", mountain = "⛰️", cliffs = "🏔️", swamp = "🐸", jungle = "🌴",
  forest = "🌲", desert = "🏜️", hills = "🌄", beach = "🏖️", meadow = "🌼", plain = "🌾",
  urban = "🏙️", square = "⛲", garden = "🌷", cultivated = "🌱",
  ice = "🧊", snow = "❄️", mud = "🟫", sand = "⏳", grass = "🌿",
  indoors = "🏠", outdoors = "☀️",
}
-- the chips shown: what the colour cannot tell
B.FLAG = { heal = true, shop = true, holy = true, unholy = true }
-- the edge under the strip for a special place, in the mapper's colours and rank order; the
-- mapper's own table wins when it is loaded
B.EDGE = { heal = "#ff5f8c", shop = "#96f53c", holy = "#e1d7f5", unholy = "#782d55" }
B.EDGE_ORDER = { "heal", "shop", "holy", "unholy" }

function B.edge_of(terrain)
  local m = rawget(_G, "elro") and type(elro.terrain) == "table" and elro.terrain
  for _, t in ipairs(B.EDGE_ORDER) do
    if B.has(terrain, t) then
      local col = m and type(m[t]) == "table" and m[t].col
      if type(col) == "table" and #col == 3 then
        return string.format("#%02x%02x%02x", col[1], col[2], col[3])
      end
      return B.EDGE[t]
    end
  end
end

B.ORDER = { north = 1, northeast = 2, east = 3, southeast = 4, south = 5, southwest = 6, west = 7,
            northwest = 8, up = 9, down = 10, ["in"] = 11, out = 12 }
B.SHORT = { north = "N", northeast = "NE", east = "E", southeast = "SE", south = "S",
            southwest = "SW", west = "W", northwest = "NW", up = "Up", down = "Down" }

function B.has(terrain, word)
  for _, t in ipairs(type(terrain) == "table" and terrain or {}) do if t == word then return true end end
  return false
end

-- ---- colour and motion ----
local function rgb(h) return { tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) } end
local function hex(c) return string.format("#%02x%02x%02x", c[1], c[2], c[3]) end
local function mix(a, b, t)
  local x, y = rgb(a), rgb(b)
  return hex({ math.floor(x[1] + (y[1] - x[1]) * t + 0.5), math.floor(x[2] + (y[2] - x[2]) * t + 0.5),
               math.floor(x[3] + (y[3] - x[3]) * t + 0.5) })
end

B.tw = B.tw or {}
-- run fn(t) for t from 0 to 1 over ms milliseconds; a new tween under the same key replaces the old
local function tween(key, ms, fn)
  if B.tw[key] then pcall(killTimer, B.tw[key]) ; B.tw[key] = nil end
  if type(tempTimer) ~= "function" then fn(1) return end
  local steps, i = math.max(1, math.floor(ms / 30)), 0
  B.tw[key] = tempTimer(0.03, function()
    i = i + 1
    local t = math.min(1, i / steps)
    pcall(fn, t)
    if i >= steps and B.tw[key] then pcall(killTimer, B.tw[key]) ; B.tw[key] = nil end
  end, true)
end
local function ease(t) return 1 - (1 - t) * (1 - t) * (1 - t) end

-- ---- widgets ----
local function edge_css(edge)
  return " border-bottom: 2px solid " .. (edge or "rgba(255,255,255,0.12)") .. ";"
end
local function css_bg(c, edge)
  return string.format("background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 %s, stop:1 %s);",
    c[1], c[2]) .. edge_css(edge)
end
local EXIT_CSS = {
  [false] = "QLabel{ background-color: rgba(0,0,0,0.45); color: #f0f0f0; font-weight: bold; font-size: 9pt;"
    .. " border: 1px solid rgba(255,255,255,0.28); border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(255,255,255,0.22); border: 1px solid #ffffff; }",
  [true] = "QLabel{ background-color: rgba(60,40,0,0.55); color: #ffd870; font-weight: bold; font-size: 9pt;"
    .. " border: 1px solid #e8b840; border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(255,200,80,0.30); border: 1px solid #ffe8a0; }",
  -- into another area: the blue of the map's area arrows
  away = "QLabel{ background-color: rgba(10,30,70,0.60); color: #c8d8ff; font-weight: bold; font-size: 9pt;"
    .. " border: 1px solid #8caaff; border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(140,170,255,0.30); border: 1px solid #dde6ff; }",
  -- a place in the rose with no exit
  none = "QLabel{ background-color: rgba(0,0,0,0.22); border: 1px solid rgba(255,255,255,0.08); border-radius: 4px; }",
  -- an exit the room does not list, known from the map: the mapper's purple
  special = "QLabel{ background-color: rgba(50,20,75,0.60); color: #e2ccff; font-weight: bold; font-size: 9pt;"
    .. " border: 1px solid #a070e0; border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(195,110,255,0.30); border: 1px solid #f0e0ff; }",
  -- a hidden way the mapper noted and the player has not kept: the purple, dashed
  maybe = "QLabel{ background-color: rgba(50,20,75,0.30); color: #c8b0e8; font-weight: bold; font-size: 9pt;"
    .. " border: 1px dashed #a070e0; border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(195,110,255,0.30); border: 1px dashed #f0e0ff; }",
  -- a hidden way that came in here, waiting to be kept: teal, dashed
  came = "QLabel{ background-color: rgba(10,60,60,0.40); color: #a8eee2; font-weight: bold; font-size: 9pt;"
    .. " border: 1px dashed #3fc4b0; border-radius: 4px; qproperty-alignment: AlignCenter; }"
    .. " QLabel::hover{ background-color: rgba(80,220,200,0.30); border: 1px dashed #d8fff8; }",
}
local CAPTION_CSS = "QLabel{ background-color: rgba(10,30,70,0.55); color: #c8d8ff; font-weight: bold; font-size: 8pt;"
  .. " border-radius: 3px; padding: 0 4px; qproperty-alignment: 'AlignVCenter | AlignRight'; }"
  .. " QLabel::hover{ background-color: rgba(140,170,255,0.30); color: #ffffff; }" .. N.TIP_CSS
for k, v in pairs(EXIT_CSS) do EXIT_CSS[k] = v .. N.TIP_CSS end

-- drawn bottom to top: background, the title, then chips and buttons
-- A widget left by an older copy of this file is kept (an update reloads it mid-session), so
-- each one is made only when missing, and those that belong on top are raised again.
local function build()
  if B.box and B.title then return end
  local older = B.box ~= nil
  B.box = B.box or Geyser.Container:new({ name = "NBB_box", x = 0, y = 0, width = 100, height = B.H })
  B.bg = B.bg or Geyser.Label:new({ name = "NBB_bg", x = 0, y = 0, width = "100%", height = "100%" }, B.box)
  if not B.title then
    B.title = Geyser.Label:new({ name = "NBB_title", x = 12, y = 0, width = 300, height = B.H }, B.box)
    B.title:setStyleSheet("background-color: rgba(0,0,0,0);")
  end
  B.chips, B.exits = B.chips or {}, B.exits or {}
  if older then
    for _, l in ipairs({ B.title, unpack(B.chips) }) do pcall(function() l:raise() end) end
    for _, l in ipairs(B.exits) do pcall(function() l:raise() end) end
  end
  B.cur = B.cur or { c = B.DEFAULT }
  B.bg:setStyleSheet(css_bg(B.cur.c))
end

local function pool(list, prefix, i)
  if not list[i] then
    list[i] = Geyser.Label:new({ name = prefix .. i, x = 0, y = 0, width = 24, height = 24 }, B.box)
    list[i]:setStyleSheet("background-color: rgba(0,0,0,0); font-size: 14pt; qproperty-alignment: AlignCenter;")
  end
  return list[i]
end

local function esc(s) return (tostring(s or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

-- the parts that can be left out; the room's name always shows, and the latency has its own file
local function parts_file() return home() .. "/nanny_banner_parts.lua" end
if B.parts == nil then
  B.parts = {}
  if type(table.load) == "function" then pcall(table.load, parts_file(), B.parts) end
end
B.PART_NAMES = { time = "clock", ping = "latency", chips = "terrain chips", marks = "marks", notes = "notes", mobs = "monsters",
                 fullnotes = "notes in full", buttons = "exit buttons" }
B.PART_ORDER = { "time", "ping", "chips", "marks", "notes", "fullnotes", "mobs", "buttons" }
B.NAME_ROOM = 220   -- px the room's name keeps when the notes are shown in full
-- on from the start, but for the exit buttons (while the strip has the rose they would repeat
-- it) and the notes in full
function B.part_on(p)
  if p == "ping" then return B.ping_on and true or false end
  if p == "buttons" or p == "fullnotes" then return B.parts[p] == true end
  return B.parts[p] ~= false
end

-- the vitals strip has the rose, and with it the room's exits
function B.strip_rose()
  local S = N.strip
  return type(S) == "table" and S.rose and S.style == "strip" or false
end

-- where the compass rose is: "strip", "banner" or "off"
function B.rose_where()
  if B.strip_rose() then return "strip" end
  return B.parts.rose ~= false and "banner" or "off"
end

-- put the rose in one place, or none; the strip's own choice is its file, the banner's is here
function B.set_rose(where)
  B.parts.rose = where == "banner"
  if type(table.save) == "function" then pcall(table.save, parts_file(), B.parts) end
  local S = N.strip
  if type(S) == "table" and S.set_card then S.set_card("rose", where == "strip") end
  if where == "strip" and type(S) == "table" and S.style ~= "strip" and S.cmd then S.cmd("strip") end
  B.relayout()
end

-- thin, one line, unless the banner draws the rose
B.THIN_H = 30
function B.thin()
  return B.rose_where() ~= "banner"
end

local function draw_title()
  local r = B.room or {}
  local area = tostring(r.area or ""):upper()
  if B.thin() then
    B.title:echo(string.format(
      "<span style='font-family: Georgia, serif; font-size: 12pt; font-weight: bold; color: #ffffff;'>%s</span>"
      .. "<span style='font-size: 10pt; color: rgba(255,255,255,0.85);'>&nbsp;&nbsp;%s</span>%s",
      esc(area ~= "" and area or "?"), esc(r.name or ""),
      r.num and r.num > 0 and ("<span style='font-size: 9pt; color: rgba(255,255,255,0.45);'> &#183; " .. r.num .. "</span>") or ""))
    return
  end
  B.title:echo(string.format(
    "<div style='font-family: Georgia, serif; font-size: 14pt; font-weight: bold; color: #ffffff;'>%s</div>"
    .. "<div style='font-size: 9pt; color: rgba(255,255,255,0.82);'>%s%s</div>",
    esc(area ~= "" and area or "?"), esc(r.name or ""),
    r.num and r.num > 0 and ("<span style='color: rgba(255,255,255,0.45);'> &#183; " .. r.num .. "</span>") or ""))
end

-- the settings cog in the far right corner; returns the x left of it
B.COG_W = 22
B.COG_CSS = "QLabel { background-color: rgba(0,0,0,0); color: rgba(255,255,255,0.55); font-size: 13pt;"
  .. " qproperty-alignment: AlignCenter; border-radius: 4px; }"
  .. " QLabel:hover { background-color: rgba(255,255,255,0.16); color: #ffffff; }"
function B.fit_cog(x, h)
  if not B.cog then
    B.cog = Geyser.Label:new({ name = "NBB_cog", x = 0, y = 0, width = B.COG_W, height = B.COG_W }, B.box)
    B.cog:setStyleSheet(B.COG_CSS)
    B.cog:echo("⚙")
    B.cog:setClickCallback(function() if N.settings then N.settings.open() end end)
    N.tip(B.cog, "Settings")
    pcall(function() B.cog:setCursor("PointingHand") end)
  end
  B.cog:move(x - B.COG_W, math.floor((h - B.COG_W) / 2)) ; B.cog:resize(B.COG_W, B.COG_W) ; B.cog:show()
  return x - B.COG_W - 6
end

-- ---- the network latency, Mudlet's own measure from a command to the game's reply ----
local function ping_file() return home() .. "/nanny_banner_ping.txt" end
if B.ping_on == nil then
  local fh = io.open(ping_file(), "r")
  B.ping_on = fh and fh:read("*l") == "on" or false
  if fh then fh:close() end
end

B.PING_W = 62
-- seconds to the words and colour shown; nil before anything is measured
function B.ping_text(s)
  if type(s) ~= "number" or s <= 0 then return "<span style='color: rgba(255,255,255,0.40);'>· ms</span>" end
  local c = s < 0.15 and "#8fe08f" or s < 0.5 and "#f0d060" or "#ff7a6a"
  local t = s < 1 and string.format("%d ms", math.floor(s * 1000 + 0.5)) or string.format("%.1f s", s)
  return string.format("<span style='color: %s;'>%s</span>", c, t)
end

local function latency()
  if type(getNetworkLatency) ~= "function" then return nil end
  local ok, s = pcall(getNetworkLatency)
  return ok and s or nil
end

function B.ping_tick()
  if B.pinglabel and B.ping_on then B.pinglabel:echo(B.ping_text(latency())) end
end

function B.ping_timer()
  if B.pingTimer then pcall(killTimer, B.pingTimer) ; B.pingTimer = nil end
  if B.ping_on and type(tempTimer) == "function" then B.pingTimer = tempTimer(2, B.ping_tick, true) end
end

-- place the latency ending at x; returns where the space left of it ends
function B.fit_ping(x, h)
  if not B.ping_on then
    if B.pinglabel then B.pinglabel:hide() end
    return x
  end
  if not B.pinglabel then
    B.pinglabel = Geyser.Label:new({ name = "NBB_ping", x = 0, y = 0, width = B.PING_W, height = 20 }, B.box)
    B.pinglabel:setStyleSheet("QLabel{ background-color: rgba(0,0,0,0.25); border-radius: 4px;"
      .. " font-size: 9pt; qproperty-alignment: AlignCenter; }")
    N.tip(B.pinglabel, "Network latency: the time from a command to the game's reply")
  end
  B.pinglabel:move(x - B.PING_W, math.floor((h - 20) / 2)) ; B.pinglabel:resize(B.PING_W, 20) ; B.pinglabel:show()
  B.pinglabel:echo(B.ping_text(latency()))
  return x - B.PING_W - 8
end

-- lay the strip out in a w x h box: the title on the left, then chips and exit buttons right-aligned
function B.fit(w, h)
  if not B.box then return end
  B.w, B.h = w, h
  local r = B.room or {}
  local x = w - 8
  local exits = r.exits_sorted or {}
  local thin = B.thin()
  -- one line: every exit as a button, if wanted; tall, the rose and the rest beside it
  if thin and not B.part_on("buttons") then exits = {} end
  draw_title()
  x = B.fit_cog(x, h)
  x = B.fit_ping(x, h)
  -- the clock holds the right edge and the rest fills in from it
  if B.part_on("time") then x = B.fit_clock(x, h, thin) elseif B.clock then B.clock:hide() end
  B.rose_cells, B.captions = B.rose_cells or {}, B.captions or {}
  if h >= 66 and not thin then
    local cw, ch = 30, math.floor((h - 10) / 3)
    x = x - 3 * cw - 4
    local y0 = math.floor((h - 3 * ch - 4) / 2)
    local by = {}
    for _, e in ipairs(exits) do by[e.dir] = e end
    for dir, at in pairs(B.ROSE) do
      local l = pool(B.rose_cells, "NBB_rose", dir)
      local e = by[dir]
      l:move(x + at[1] * (cw + 2), y0 + at[2] * (ch + 2)) ; l:resize(cw, ch) ; l:show()
      if e then
        l:setStyleSheet(e.away and EXIT_CSS.away or EXIT_CSS[e.new])
        l:echo(esc(B.SHORT[dir]))
        l:setClickCallback(function() send(dir) end)
        N.tip(l, e.tip)
        pcall(function() l:setCursor("PointingHand") end)
      else
        l:setStyleSheet(EXIT_CSS.none)
        l:echo("")
        l:setClickCallback(function() end)
        N.tip(l, "")
        pcall(function() l:setCursor("Arrow") end)
      end
    end
    local rest, away = {}, {}
    for _, e in ipairs(exits) do
      if not B.ROSE[e.dir] then rest[#rest + 1] = e elseif e.away then away[#away + 1] = e end
    end
    exits = rest
    x = x - 6
    -- the rose has no room for names: a caption beside it per exit into another area
    local lh = math.floor((h - 6) / 3)
    local cap_w = 0
    for i = 1, math.min(#away, 3) do
      cap_w = math.max(cap_w, 10 + 7 * select(2, away[i].label:gsub("[^\128-\191]", "")))
    end
    local y1 = math.floor((h - lh * math.min(#away, 3)) / 2)
    for i = 1, 3 do
      local l = pool(B.captions, "NBB_cap", i)
      local e = away[i]
      if e then
        local dir = e.dir
        l:setStyleSheet(CAPTION_CSS)
        l:echo(esc(e.label))
        l:move(x - cap_w, y1 + (i - 1) * lh) ; l:resize(cap_w, lh) ; l:show()
        l:setClickCallback(function() send(dir) end)
        N.tip(l, e.tip)
        pcall(function() l:setCursor("PointingHand") end)
      else
        l:hide()
      end
    end
    x = x - cap_w - (cap_w > 0 and 8 or 2)
  else
    for _, l in pairs(B.rose_cells) do l:hide() end
    for _, l in pairs(B.captions) do l:hide() end
  end
  exits = B.fold(exits, B.SPECIAL_MAX)
  for i = #exits, 1, -1 do
    local e = exits[i]
    local l = pool(B.exits, "NBB_exit", i)
    local bw = 12 + 8 * select(2, e.label:gsub("[^\128-\191]", ""))
    x = x - bw
    l:setStyleSheet(B.exit_css(e))
    l:echo(esc(e.label))
    l:move(x, math.floor((h - 24) / 2)) ; l:resize(bw, 24) ; l:show()
    local dir = e.dir
    l:setClickCallback(function(ev) B.press(e, ev) end)
    N.tip(l, e.tip)
    pcall(function() l:setCursor("PointingHand") end)
    x = x - 4
  end
  for i = #exits + 1, #B.exits do B.exits[i]:hide() end
  x = x - 10
  -- each chip is left out with its own part: terrain chips, notes, monsters
  local terr = {}
  for _, c in ipairs(r.chips or {}) do
    if B.part_on(c.kind or "chips") then terr[#terr + 1] = c end
  end
  for i = #terr, 1, -1 do
    local l = pool(B.chips, "NBB_chip", i)
    -- thin, the line has room to say what the icon stands for; the notes in full when asked,
    -- as much as leaves the room's name B.NAME_ROOM pixels
    local short = thin and terr[i].short
    if terr[i].kind == "notes" and B.part_on("fullnotes") then
      short = B.cut(terr[i].full, math.max(8, math.floor((x - B.NAME_ROOM - 36) / 7)))
    end
    local cw = short and (30 + 7 * select(2, short:gsub("[^\128-\191]", ""))) or 26
    x = x - cw - (short and 6 or 0)
    l:echo(short and ("<span style='font-size: 12pt;'>" .. terr[i].icon .. "</span>"
      .. "<span style='font-size: 9pt; color: rgba(255,255,255,0.80);'>&nbsp;" .. esc(short) .. "</span>") or terr[i].icon)
    l:move(x, math.floor((h - 26) / 2)) ; l:resize(cw, 26) ; l:show()
    N.tip(l, (esc(terr[i].tip):gsub("\n", "<br>")))
    local act = terr[i].act
    l:setClickCallback(function() if act then act() end end)
    pcall(function() l:setCursor(act and "PointingHand" or "Arrow") end)
  end
  for i = #terr + 1, #B.chips do B.chips[i]:hide() end
  B.title:resize(math.max(60, x - 16), h)
end

-- ---- the game's clock (Nanny.Time) ----
-- glyph, card colour and text colour for each part of the day
B.PART = {
  night = { "🌙", "rgba(18,26,66,0.62)", "#c8d4ff" },
  morning = { "🌅", "rgba(255,150,110,0.22)", "#ffe2d0" },
  day = { "☀️", "rgba(255,215,110,0.18)", "#fff2c8" },
  noon = { "☀️", "rgba(255,225,120,0.24)", "#fff6d0" },
  afternoon = { "🌤️", "rgba(255,200,110,0.18)", "#fff0cc" },
  evening = { "🌇", "rgba(96,52,120,0.48)", "#f2dcff" },
}
-- the moon's phase from the game's words ("half moon, waxing"): 0 new, 4 full, 1-3 waxing, 5-7 waning
function B.moon_index(words)
  local w = tostring(words or ""):lower()
  if w:find("new") then return 0 end
  if w:find("full") then return 4 end
  local waning = w:find("wan") ~= nil
  if w:find("crescent") then return waning and 7 or 1 end
  if w:find("half") or w:find("quarter") then return waning and 6 or 2 end
  if w:find("gibbous") then return waning and 5 or 3 end
  return nil
end
B.MOONS = { [0] = "🌑", "🌒", "🌓", "🌔", "🌕", "🌖", "🌗", "🌘" }
function B.moon_glyph(words) return B.MOONS[B.moon_index(words) or -1] or "🌙" end

-- the clock's pictures, art/clock/<set>_<key>_<px>.png: beside the source in development, else in the package
-- a new set gets a new prefix: Qt keeps a picture it has shown by its path until Mudlet restarts
B.ICON_SET = "wi"
B.ICON_PX = { full = 42, thin = 20 }
function B.art_dir()
  if B.ARTDIR then return B.ARTDIR end
  local dirs = {}
  local src = N.SRC and N.SRC ~= "" and N.SRC:match("^(.*)[/\\][^/\\]+$")
  if src then dirs[#dirs + 1] = src .. "/art/clock" end
  dirs[#dirs + 1] = home() .. "/NannyBasics/art/clock"
  for _, d in ipairs(dirs) do
    local fh = io.open(d .. "/" .. B.ICON_SET .. "_sun_42.png", "rb")
    if fh then fh:close() ; B.ARTDIR = d:gsub("\\", "/") ; return B.ARTDIR end
  end
end

local function is_night(n) return tonumber(n.night) == 1 or n.part == "night" end
-- which picture: dawn, sun, dusk or the moon in its phase; nil if the phase is not known
function B.clock_key(n)
  if is_night(n) then
    local i = B.moon_index(n.moon)
    return i and ("moon" .. i) or nil
  end
  if n.part == "morning" then return "dawn" end
  if n.part == "evening" then return "dusk" end
  return "sun"
end

-- the picture as an <img>, and its size; nil when there is none
function B.clock_icon(n, thin)
  local d, key = B.art_dir(), B.clock_key(n)
  if not (d and key) then return nil end
  local px = thin and B.ICON_PX.thin or B.ICON_PX.full
  return string.format("<img src='%s/" .. B.ICON_SET .. "_%s_%d.png' width='%d' height='%d' align='middle'>", d, key, px, px, px), px
end

local CLOCK_W, CLOCK_THIN_W = 150, 104
function B.clock_html(t, thin)
  local n = type(t) == "table" and type(t.nanny) == "table" and t.nanny
  if not n then return nil end
  local p = B.PART[n.part] or B.PART.day
  local icon = B.clock_icon(n, thin)
  local glyph = icon or (is_night(n) and B.moon_glyph(n.moon) or p[1])
  local hm = tostring(n.clock or ""):match("^(%d+:%d+)") or "?"
  if thin then
    return string.format("<span style='font-size: 12pt;'>%s</span>&nbsp;<span style='font-family: Georgia, serif;"
      .. " font-size: 11pt; font-weight: bold; color: %s;'>%s</span><span style='font-size: 9pt; color: rgba(255,255,255,0.70);'>"
      .. "&nbsp;%s &#183; %s</span>", glyph, p[3], hm, esc(n.part or ""), esc(n.weekdayname or ""))
  end
  return string.format("<table cellspacing='0' cellpadding='0'><tr><td valign='middle' style='font-size: 20pt;'>%s</td>"
    .. "<td>&nbsp;&nbsp;</td><td valign='middle'><div style='font-family: Georgia, serif; font-size: 15pt; font-weight: bold;"
    .. " color: %s;'>%s</div><div style='font-size: 8pt; color: rgba(255,255,255,0.72);'>%s &#183; %s</div></td></tr></table>",
    glyph, p[3], hm, esc(n.part or ""), esc(n.weekdayname or ""))
end

function B.clock_tip(t)
  local n, r = type(t) == "table" and t.nanny or {}, type(t) == "table" and t.real or {}
  local lines = {
    string.format("%s, day %s of %s, %s", tostring(n.weekdayname or "?"), tostring(n.day or "?"),
      tostring(n.monthname or "?"), tostring(n.yearname or "?")),
    string.format("%s &#183; %s &#183; %s", tostring(n.clock or "?"), tostring(n.season or "?"), tostring(n.moon or "?")),
  }
  if type(r) == "table" and r.year then
    lines[3] = string.format("real time: %s %s %s %s, %02d:%02d", tostring(r.weekdayname or ""), tostring(r.day or ""),
      tostring(r.monthname or ""), tostring(r.year or ""), tonumber(r.hour) or 0, tonumber(r.min) or 0)
  end
  return table.concat(lines, "<br>")
end

-- place the clock card ending at x; returns where the space left of it ends
function B.fit_clock(x, h, thin)
  if not B.time or not B.box then
    if B.clock then B.clock:hide() end
    return x
  end
  if not B.clock then
    B.clock = Geyser.Label:new({ name = "NBB_clock", x = 0, y = 0, width = CLOCK_W, height = 40 }, B.box)
  end
  local n = B.time.nanny or {}
  local p = B.PART[n.part] or B.PART.day
  -- wide enough for its words: "afternoon" is longer than "day"
  local part = tostring(n.part or "")
  local sub = part .. " · " .. tostring(n.weekdayname or "")
  -- a picture is wider than the emoji it replaces
  local _, px = B.clock_icon(n, thin)
  local cw = thin and (CLOCK_THIN_W + 7 * #sub + (px and 4 or 0))
    or (CLOCK_W + math.max(0, 7 * #sub - 90) + (px and 16 or 0))
  local ch = thin and (h - 6) or math.min(h - 12, 50)
  B.clock:setStyleSheet(string.format("QLabel{ background-color: %s; border: 1px solid rgba(255,255,255,0.14);"
    .. " border-radius: 6px; padding: 0 8px; }", p[2]))
  B.clock:echo(B.clock_html(B.time, thin))
  N.tip(B.clock, B.clock_tip(B.time))
  x = x - cw
  B.clock:move(x, math.floor((h - ch) / 2)) ; B.clock:resize(cw, ch) ; B.clock:show()
  pcall(function() B.clock:raise() end)
  return x - 10
end

function B.time_info(v)
  if type(v) ~= "table" or type(v.nanny) ~= "table" then return end
  if B.faking then B.realTime = v return end
  B.time = v
  if B.on and B.w then pcall(B.fit, B.w, B.h) end
end

-- a made-up time, to see the clock's pictures; nil goes back to the game's
B.FAKE_MOON = { "new moon", "crescent moon, waxing", "half moon, waxing", "gibbous moon, waxing", "full moon",
  "gibbous moon, waning", "half moon, waning", "crescent moon, waning" }
function B.fake(part, moon)
  local base = B.faking and B.realTime or B.time or {}
  local n = {}
  for k, v in pairs(type(base.nanny) == "table" and base.nanny or {}) do n[k] = v end
  n.part, n.night = part, part == "night" and 1 or 0
  n.moon = moon or n.moon
  n.clock, n.weekdayname = n.clock or "12:00:00", n.weekdayname or "Testday"
  return { nanny = n, real = base.real }
end
function B.fake_time(v)
  if v then
    if not B.faking then B.faking, B.realTime = true, B.time end
    B.time = v
  elseif B.faking then
    B.faking, B.time, B.realTime = nil, B.realTime, nil
  end
  if B.on and B.w then pcall(B.fit, B.w, B.h) end
end

-- the day's parts, then the night under each phase of the moon, STEP seconds apart
B.FAKE_STEP = 1.5
function B.clock_test()
  local steps = {}
  for _, p in ipairs({ "morning", "day", "noon", "afternoon", "evening" }) do steps[#steps + 1] = { p } end
  for _, m in ipairs(B.FAKE_MOON) do steps[#steps + 1] = { "night", m } end
  B.fakeGen = (B.fakeGen or 0) + 1
  local gen = B.fakeGen
  for i, s in ipairs(steps) do
    tempTimer((i - 1) * B.FAKE_STEP, function()
      if B.fakeGen ~= gen then return end
      say("clock: " .. s[1] .. (s[2] and (", " .. s[2]) or ""))
      B.fake_time(B.fake(s[1], s[2]))
    end)
  end
  tempTimer(#steps * B.FAKE_STEP, function()
    if B.fakeGen == gen then B.fake_time(nil) ; say("clock: back to the game's time.") end
  end)
end

-- nanny banner clock [test|off|<part> [moon words]]
function B.clock_cmd(rest)
  B.fakeGen = (B.fakeGen or 0) + 1
  if rest == "" or rest == "test" then return B.clock_test() end
  if rest == "off" then B.fake_time(nil) ; return say("the clock shows the game's time.") end
  local part, moon = rest:match("^(%a+)%s*,?%s*(.*)$")
  if not (part and B.PART[part]) then
    return say("'nanny banner clock' runs through the day and the moon; 'clock night half moon, waning' holds one;"
      .. " 'clock off' goes back. Parts: morning, day, noon, afternoon, evening, night.")
  end
  B.fake_time(B.fake(part, moon ~= "" and moon or nil))
  say("the clock shows " .. part .. (moon ~= "" and (", " .. moon) or "") .. " until 'nanny banner clock off'.")
end

-- ---- the room ----
-- from the mapper, when it is loaded: a chip for the room's notes and one for the monsters seen
function B.map_chips(id)
  local out = {}
  if type(elro) ~= "table" or not id or type(roomExists) ~= "function" or not roomExists(id) then return out end
  local marks = type(elro.mark_names) == "function" and elro.mark_names(id) or {}
  local prompt = type(elro.mark_prompt) == "function" and elro.mark_prompt or nil
  if #marks > 0 then
    local list = table.concat(marks, ", ")
    out[#out + 1] = { kind = "marks", icon = "📍", short = B.cut(list, 24), act = prompt,
      tip = "Marked " .. list .. (#marks == 1 and marks[1] == "here" and ": 'mapreturn' walks back here."
        or ": typing a mark's name walks here.") .. (prompt and "\nClick to give it another name." or "") }
  elseif prompt then
    out[#out + 1] = { kind = "marks", icon = "📍<sup>+</sup>", act = prompt,
      tip = "Click to give this room a name. Typing the name later walks back here." }
  end
  local notes = type(elro.note_lines) == "function" and elro.note_lines(id) or {}
  if #notes > 0 then
    out[#out + 1] = { kind = "notes", icon = "📝", tip = table.concat(notes, "\n"), full = table.concat(notes, " · "),
      short = B.cut(notes[1], 32) .. (#notes > 1 and (" +" .. (#notes - 1)) or "") }
  end
  local m = elro.mobs
  local rows = type(m) == "table" and type(m.rows) == "function" and m.on and m.on() and m.rows(id) or {}
  if #rows > 0 then
    local t = {}
    for _, r in ipairs(rows) do t[#t + 1] = m.describe(r) end
    out[#out + 1] = { kind = "mobs", icon = "🐾", tip = "Seen here:\n" .. table.concat(t, "\n"),
      short = B.cut(t[1], 28) .. (#t > 1 and (" +" .. (#t - 1)) or "") }
  end
  return out
end

-- a text cut to n letters, with an ellipsis when it was longer
function B.cut(s, n)
  s = tostring(s or ""):gsub("\n.*", "")
  local out, k = {}, 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    k = k + 1
    if k > n then return table.concat(out) .. "…" end
    out[#out + 1] = ch
  end
  return s
end
-- a route of several commands is typed as the room it leads to, without its article
function B.walk_word(cmds, name)
  if #cmds < 2 or not name or name == "" then return nil end
  local w = name:lower():gsub("^%s+", ""):gsub("[%s%.]+$", ""):gsub("^the%s+", ""):gsub("^an?%s+", "")
  return w ~= "" and w or nil
end

-- an exit of one command shows it; a route of several shows where it leads, cut to one length
B.ROUTE_LEN = 18
function B.route_label(cmds, name)
  if #cmds == 1 then return B.cut(cmds[1], B.ROUTE_LEN) end
  if name and name ~= "" then return "→ " .. B.cut(name, B.ROUTE_LEN) end
  return B.cut(table.concat(cmds, ", "), B.ROUTE_LEN)
end
B.CHIP_WORD = { heal = "healing", shop = "shop", holy = "holy ground", unholy = "unholy ground" }

local function area_of(id)
  if type(getRoomArea) ~= "function" or type(roomExists) ~= "function" or not roomExists(id) then return nil end
  return getRoomArea(id)
end

-- the area a room belongs to, which is not always the canvas it is drawn on
local function area_name(a, id)
  if type(elro.real_area) == "function" then return elro.real_area(id) end
  return type(getRoomAreaName) == "function" and getRoomAreaName(a)
end

local function sorted_exits(ex, here)
  local out = {}
  local known = type(elro) == "table" and type(roomExists) == "function"
  local home = known and here and area_of(here)
  -- exits come as { dir = room } or, in some rooms, as a bare list of directions: the room
  -- then comes from the map if it knows the way
  local pairs_of = {}
  local mapEx = known and here and type(getRoomExits) == "function" and roomExists(here) and getRoomExits(here) or {}
  for k, v in pairs(type(ex) == "table" and ex or {}) do
    -- with no mapper any exit counts as known, as one with a room number does
    if type(k) == "number" then pairs_of[tostring(v)] = not known and 1 or type(mapEx) == "table" and mapEx[tostring(v)] or 0
    else pairs_of[k] = v end
  end
  for dir, id in pairs(pairs_of) do
    id = tonumber(id) or 0
    local mapped = id > 0 and (not known or roomExists(id))
    local tip, label = dir, B.SHORT[dir] or dir
    if mapped and known and type(getRoomName) == "function" then
      local nm = getRoomName(id)
      if nm and nm ~= "" then tip = dir .. ": " .. nm end
      local a = area_of(id)
      local an = home and a and a ~= home and area_name(a, id)
      if type(an) == "string" and an ~= "" then
        tip = tip .. " (" .. an .. ")"
        label = label .. " → " .. (#an > 16 and an:sub(1, 15) .. "…" or an)
      end
    end
    out[#out + 1] = { dir = dir, label = label, new = not mapped, away = label ~= (B.SHORT[dir] or dir),
                      tip = mapped and tip or (dir .. ": not on your map yet") }
  end
  -- exits the room does not list ('enter tent'), from the map: the mapper keeps each one it saw
  -- walked, with the command(s) that take it, joined by ";;" when there are several
  if known and here and type(getSpecialExitsSwap) == "function" and roomExists(here) then
    local listed = {}
    for _, e in ipairs(out) do listed[e.dir] = true end
    local ok, sp = pcall(getSpecialExitsSwap, here)
    for cmd, id in pairs(ok and type(sp) == "table" and sp or {}) do
      cmd = tostring(cmd)
      local cmds = {}
      for c in (cmd .. ";;"):gmatch("(.-);;") do if c ~= "" then cmds[#cmds + 1] = c end end
      if #cmds > 0 and not listed[cmd] then
        local tip = table.concat(cmds, ", ")
        id = tonumber(id)
        local nm = id and type(getRoomName) == "function" and getRoomName(id)
        local label = B.route_label(cmds, nm)
        if nm and nm ~= "" then tip = tip .. ": " .. nm end
        local a = id and area_of(id)
        local an = home and a and a ~= home and area_name(a, id)
        if type(an) == "string" and an ~= "" then tip = tip .. " (" .. an .. ")" end
        out[#out + 1] = { dir = cmd, cmds = cmds, label = label, hidden = true, new = false, away = false,
                          walk = B.walk_word(cmds, nm),
                          from = here, to = id, tip = tip .. " (not listed: from your map; right-click to delete)" }
      end
    end
  end
  -- hidden ways walked out of here and noted by the mapper, not kept yet
  if known and here and type(elro.hidden_from) == "function" then
    local listed = {}
    for _, e in ipairs(out) do listed[e.dir] = true end
    for _, h in ipairs(elro.hidden_from(here)) do
      local cmd = table.concat(h.cmds, ";;")
      if not listed[cmd] then
        listed[cmd] = true
        local nm = type(getRoomName) == "function" and roomExists(h.to) and getRoomName(h.to)
        out[#out + 1] = { dir = cmd, cmds = h.cmds, label = B.route_label(h.cmds, nm) .. "?", hidden = true,
          maybe = h, new = false, away = false, from = here, to = h.to, walk = B.walk_word(h.cmds, nm),
          tip = table.concat(h.cmds, ", ") .. ((nm and nm ~= "") and (": " .. nm) or "") ..
            " (a hidden way you walked, not on your map: right-click to keep or forget it)" }
      end
    end
  end
  -- the newest hidden way that came out here: kept or forgotten where it was walked
  local came = known and here and type(elro.hidden_to) == "function" and elro.hidden_to(here)
  if came then
    local nm = type(getRoomName) == "function" and roomExists(came.from) and getRoomName(came.from)
    local what = (nm and nm ~= "") and nm or ("room " .. came.from)
    out[#out + 1] = { dir = "\127came", cmds = came.cmds, label = "← " .. B.cut(what, B.ROUTE_LEN) .. "?",
      hidden = true, maybe = came, arrived = true, new = false, away = false, from = came.from, to = here,
      tip = "You came here from " .. what .. " by " .. table.concat(came.cmds, ", ") ..
        ", a way not on your map. Click to keep it or forget it." }
  end
  table.sort(out, function(a, b)
    local oa, ob = B.ORDER[a.dir] or 99, B.ORDER[b.dir] or 99
    if oa ~= ob then return oa < ob end
    return a.dir < b.dir
  end)
  return out
end
B.sorted_exits, B.EXIT_CSS = sorted_exits, EXIT_CSS

function B.exit_css(e)
  if not e then return EXIT_CSS.none end
  return e.arrived and EXIT_CSS.came or e.maybe and EXIT_CSS.maybe or e.hidden and EXIT_CSS.special or e.away and EXIT_CSS.away
    or EXIT_CSS[e.new and true or false]
end

-- At most `max` of the exits that are not a direction are shown; the rest fold into one
-- "+N more" entry whose click lists them. A way that came in here is always shown.
B.SPECIAL_MAX = 3
function B.fold(exits, max)
  local out, extra, n = {}, {}, 0
  for _, e in ipairs(exits) do
    if e.hidden and not e.arrived then
      n = n + 1
      if n > max then extra[#extra + 1] = e else out[#out + 1] = e end
    else
      out[#out + 1] = e
    end
  end
  -- one folded exit takes the place a "+1" button would
  if #extra == 1 then out[#out + 1] = extra[1] ; extra = {} end
  if #extra > 0 then
    local names = {}
    for _, e in ipairs(extra) do names[#names + 1] = e.label end
    out[#out + 1] = { dir = "\127more", label = "+" .. #extra .. " more", more = extra, hidden = true,
      new = false, away = false, tip = table.concat(names, "\n") }
  end
  return out, extra
end

-- the room drawn again, banner and strip, after its exits changed
function B.refresh()
  local info = type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info
  if not info then return end
  B.room_info(info)
  if type(N.strip) == "table" and N.strip.room then pcall(N.strip.room, info) end
end

-- take an exit: its command, or each of the commands the map has for it
function B.go(e)
  for _, c in ipairs(e.cmds or { e.dir }) do send(c) end
end

-- a click on an exit: the left takes it; the right, on one from the map, offers to delete it there
function B.press(e, ev)
  local right = type(ev) == "table" and ev.button == "RightButton"
  if not (type(MudletBorders) == "table" and MudletBorders.popup) then
    if not (e.arrived or e.more or right) then B.go(e) end
    return
  end
  -- the folded exits: a menu, each item taking its exit as a left click would
  if e.more then
    local items = {}
    for _, x in ipairs(e.more) do
      items[#items + 1] = { B.cut(x.label, 32), function() B.press(x) end }
    end
    return MudletBorders.popup(items)
  end
  -- a way that came in here has nothing to walk: any click offers to keep it
  if not e.arrived and not right then return B.go(e) end
  if e.maybe and type(elro) == "table" and type(elro.hid_take) == "function" then
    -- short items, the way's own button names it: a long name cut off hid what told them apart
    MudletBorders.popup({
      { "Keep on the map", function() elro.hid_take("keep", e.maybe) end },
      { "Forget", function() elro.hid_take("drop", e.maybe) end },
      { "Never note again", function() elro.hid_take("block", e.maybe) end },
    })
    return
  end
  if not (e.hidden and e.from and e.to and type(elro) == "table" and type(elro.delete_edge) == "function") then return end
  local items = {
    { "Delete from the map", function()
      elro.delete_edge(e.from, e.to)
      B.refresh()
    end },
  }
  if type(elro.hid_block) == "function" and e.cmds then
    items[2] = { "Delete, never note again", function()
      elro.delete_edge(e.from, e.to)
      elro.hid_block(e.from, e.cmds)
      B.refresh()
    end }
  end
  MudletBorders.popup(items)
end

function B.room_info(v)
  if type(v) ~= "table" or not B.on then return end
  build()
  local terr, edge = {}, B.edge_of(v.terrain)
  for _, t in ipairs(type(v.terrain) == "table" and v.terrain or {}) do
    if B.CHIP[t] and B.FLAG[t] then terr[#terr + 1] = { icon = B.CHIP[t], tip = t, short = B.CHIP_WORD[t] } end
  end
  for _, c in ipairs(B.map_chips(tonumber(v.num))) do terr[#terr + 1] = c end
  local area = v.area
  if (area == nil or area == "") and type(elro) == "table" and type(elro.gmcp_area) == "function" then
    area = elro.gmcp_area(v)
  end
  B.room = { area = area, name = v.name, num = tonumber(v.num), chips = terr,
             exits_sorted = sorted_exits(v.exits, tonumber(v.num)) }
  -- the strip is the room's environment colour, faded in from the last one
  local c = B.ENV[v.environment or ""] or B.DEFAULT
  local from = B.cur
  B.cur = { c = c, edge = edge }
  if c[1] ~= from.c[1] or c[2] ~= from.c[2] or edge ~= from.edge then
    tween("bg", 450, function(t)
      local k = ease(t)
      B.bg:setStyleSheet(css_bg({ mix(from.c[1], c[1], k), mix(from.c[2], c[2], k) }, edge))
    end)
  end
  draw_title()
  -- a new room only redraws the banner; the panes are laid out again only for a new height
  if B.slotH == B.height() and B.w then pcall(B.fit, B.w, B.h) else B.slot() end
end

function B.height() return B.thin() and B.THIN_H or B.H end

-- the strip took or gave back the rose: a new height and layout
function B.relayout()
  if B.room then B.slot() end
  if B.w then pcall(B.fit, B.w, B.h) end
end

function B.slot()
  if type(MudletBorders) ~= "table" then return end
  B.slotH = nil
  if not B.on then
    if B.box then pcall(function() B.box:hide() end) end
    MudletBorders.park("nanny:banner")
    return
  end
  if not B.box then return end
  B.slotH = B.height()
  -- alone on the top edge, a height dragged there for another pane once would stretch the strip
  local alone = true
  for id in pairs(MudletBorders.slots or {}) do
    if id ~= "nanny:banner" and MudletBorders.where(id)
       and MudletBorders.edge_of(MudletBorders.where(id)) == "top" then alone = false end
  end
  if alone and MudletBorders.clear_width then MudletBorders.clear_width("top") end
  MudletBorders.slot("nanny:banner", {
    cell = "top", cross = B.height(), order = 0,
    cb = function(x, y, w, h)
      pcall(function() B.box:show() ; B.box:move(x, y) ; B.box:resize(w, h) end)
      pcall(B.fit, w, h)
    end,
  })
end

-- a part on or off, kept, and the banner laid out again (a new height if the rose came or went)
function B.set_part(p, on)
  if p == "ping" then
    B.ping_on = on
    local fh = io.open(ping_file(), "w")
    if fh then fh:write(on and "on" or "off") ; fh:close() end
    B.ping_timer()
  else
    B.parts[p] = on
    if type(table.save) == "function" then pcall(table.save, parts_file(), B.parts) end
  end
  if B.slotH ~= B.height() then B.relayout() elseif B.w then pcall(B.fit, B.w, B.h) end
end

-- nanny rose [strip|banner|off]
B.ROSE_WORDS = { strip = "in the strip", banner = "in the banner", off = "nowhere" }
function B.rose_cmd(rest)
  rest = (rest or ""):lower():gsub("%s+", "")
  if B.ROSE_WORDS[rest] then B.set_rose(rest) end
  say("the compass rose is " .. B.ROSE_WORDS[B.rose_where()] .. ". 'nanny rose strip|banner|off'.")
end

-- nanny banner [on|off|time|ping|chips|marks|notes|fullnotes|mobs|buttons on|off|rose ...|clock ...]
function B.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local clock = rest:match("^clock%s*(.*)$")
  if clock then return B.clock_cmd(clock) end
  local rose = rest:match("^rose%s*(%a*)$")
  if rose then
    if rose == "on" then rose = "banner" elseif rose == "off" and B.rose_where() == "banner" then rose = "off"
    elseif rose == "off" then rose = "" end
    return B.rose_cmd(rose)
  end
  local p, v = rest:match("^(%a+)%s*(%a*)$")
  if B.PART_NAMES[p] then
    if v == "on" or v == "off" then B.set_part(p, v == "on") end
    return say("the banner's " .. B.PART_NAMES[p] .. " " .. ((p == "buttons" or p == "marks" or p == "notes" or p == "mobs" or p == "fullnotes") and "are" or "is") .. " " .. (B.part_on(p) and "on" or "off")
      .. ". 'nanny banner " .. p .. " on|off'.")
  end
  if rest == "on" or rest == "off" then
    B.on = rest == "on"
    local fh = io.open(file(), "w")
    if fh then fh:write(rest) ; fh:close() end
    if B.on then B.room_info(type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info) else B.slot() end
  else
    local parts = {}
    for _, k in ipairs(B.PART_ORDER) do parts[#parts + 1] = k .. " " .. (B.part_on(k) and "on" or "off") end
    say("the room banner is " .. (B.on and "on" or "off") .. "; " .. table.concat(parts, ", ") .. "; the compass rose "
      .. B.ROSE_WORDS[B.rose_where()] .. ". 'nanny banner on|off', 'nanny banner time|ping|chips|marks|notes|fullnotes|mobs|buttons on|off', 'nanny rose strip|banner|off'.")
  end
end

N.verbs = N.verbs or {}
N.verbs.banner = B.cmd
N.verbs.rose = B.rose_cmd

if B.handler then killAnonymousEventHandler(B.handler) end
B.handler = registerAnonymousEventHandler("gmcp.Room.Info", function()
  B.room_info(gmcp.Room and gmcp.Room.Info)
end)
-- the mapper kept, forgot or noted a hidden way: redraw if it starts here (0 is any room)
if B.hidHandler then killAnonymousEventHandler(B.hidHandler) end
B.hidHandler = registerAnonymousEventHandler("elroHiddenChanged", function(_, from, to)
  local here = B.room and B.room.num
  if from == 0 or (here and (from == here or to == here)) then B.refresh() end
end)
if B.timeHandler then killAnonymousEventHandler(B.timeHandler) end
B.timeHandler = registerAnonymousEventHandler("gmcp.Nanny.Time", function()
  B.time_info(gmcp.Nanny and gmcp.Nanny.Time)
end)
-- the picture layers an older copy made, from before the pictures were taken out
for _, k in ipairs({ "pic", "dip", "shade" }) do
  if B[k] then pcall(function() B[k]:hide() end) ; B[k] = nil end
end
if B.cur then B.cur = { c = B.cur.c or B.DEFAULT, edge = B.cur.edge } end
B.ping_timer()
if type(gmcp) == "table" and gmcp.Nanny and gmcp.Nanny.Time then B.time = gmcp.Nanny.Time end
if type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info then B.room_info(gmcp.Room.Info) end
