-- banner.lua: a strip at the top of the main window for the room you are in, from Room.Info:
-- the area and room name, a picture (or a colour) for the kind of place, a chip per terrain and
-- a button per exit. The picture is the one whose name best fits the room's terrain words.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.banner = N.banner or {}
local B = N.banner
B.H = 72                                    -- the strip's height, px: room for the compass rose

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function home() return getMudletHomeDir() end
local function file() return home() .. "/nanny_banner.txt" end
if B.on == nil then
  local fh = io.open(file(), "r")
  B.on = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end
-- the pictures are off until 'images on': the strip shows the room's colour
local function images_file() return home() .. "/nanny_banner_images.txt" end
if B.images == nil then
  local fh = io.open(images_file(), "r")
  B.images = (fh and fh:read("*l") == "on") or false
  if fh then fh:close() end
end

-- on the tall strip the compass exits form a rose
B.ROSE = { northwest = { 0, 0 }, north = { 1, 0 }, northeast = { 2, 0 }, west = { 0, 1 }, east = { 2, 1 },
           southwest = { 0, 2 }, south = { 1, 2 }, southeast = { 2, 2 } }

-- the background colour for each environment, left to right, when there is no picture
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
-- the chips shown: what the picture cannot tell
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

-- words that change the picture only when one is named for them (indoors+shop.png): otherwise
-- they show as chips and edges
B.NOT_SCENE = { heal = true, shop = true, holy = true, unholy = true, road = true, track = true,
                outdoors = true }
-- the broader group a word falls back to when no picture names the word itself
B.GROUP = {
  jungle = "forest", sea = "water", lake = "water", river = "water", waterfilled = "water",
  waterside = "water", underground = "cave", cliffs = "mountain", hills = "mountain",
  sand = "desert", beach = "desert", mud = "swamp", meadow = "fields", plain = "fields",
  grass = "fields", cultivated = "fields", urban = "town", square = "town",
  ice = "snow", track = "road", path = "road",
}
-- ways through a place: their picture only where no landscape word has one
B.WEAK = { road = true, track = true, path = true }

B.ORDER = { north = 1, northeast = 2, east = 3, southeast = 4, south = 5, southwest = 6, west = 7,
            northwest = 8, up = 9, down = 10, ["in"] = 11, out = 12 }
B.SHORT = { north = "N", northeast = "NE", east = "E", southeast = "SE", south = "S",
            southwest = "SW", west = "W", northwest = "NW", up = "Up", down = "Down" }

-- ---- the pictures ----
-- A picture is named by the words it shows, joined by '+': forest+snow.png. Your own folder
-- (nanny_banner in the profile) comes before the package's, so a picture there replaces ours.
function B.dirs()
  local d = { home() .. "/nanny_banner", home() .. "/NannyBasics/banner" }
  -- in development, the tiles beside the source
  local src = N.SRC and N.SRC ~= "" and N.SRC:match("^(.*)[/\\][^/\\]+$")
  if src then d[#d + 1] = src .. "/art/tiles" end
  return d
end

-- forest_2.png, forest_3.png... are more of forest.png: each room shows one of them
-- room-1234.png is room 1234's own picture, before any by kind of place
function B.scan()
  B.art, B.used, B.rooms = {}, {}, {}
  if type(lfs) ~= "table" then return end
  for _, d in ipairs(B.dirs()) do
    pcall(function()
      for f in lfs.dir(d) do
        local name = f:match("^(.+)%.png$")
        local num = name and tonumber(name:match("^room%-(%d+)$"))
        if num then
          B.rooms[num] = B.rooms[num] or (d .. "/" .. f):gsub("\\", "/")
        elseif name and not name:find("_preview$") then
          local base = name:match("^(.-)_%d+$") or name
          local a = B.art[base]
          if not a then
            local words = {}
            for w in base:gmatch("[^+]+") do words[#words + 1] = w end
            a = { words = words, dir = d, vars = {} }
            B.art[base] = a
          end
          if a.dir == d then a.vars[#a.vars + 1] = { path = (d .. "/" .. f):gsub("\\", "/") } end
        end
      end
    end)
  end
  B.used = {}
  for _, a in pairs(B.art) do
    table.sort(a.vars, function(x, y) return x.path < y.path end)
    a.path = a.vars[1].path
    for _, w in ipairs(a.words) do B.used[w] = true end
  end
end

-- a picture's width and height, and the colour its banner is tinted with ("nanny-tint" in the PNG)
local function be32(s, i) local a, b, c, d = s:byte(i, i + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
function B.meta(a)
  if a.meta then return a.meta end
  a.meta = {}
  local fh = io.open(a.path, "rb")
  if not fh then return a.meta end
  if fh:read(8) == "\137PNG\r\n\26\n" then
    while true do
      local head = fh:read(8)
      if not head or #head < 8 then break end
      local len, kind = be32(head, 1), head:sub(5, 8)
      if kind == "IDAT" or kind == "IEND" or len > 65536 then break end
      local data = fh:read(len) or ""
      fh:read(4)
      if kind == "IHDR" then
        a.meta.w, a.meta.h = be32(data, 1), be32(data, 5)
      elseif kind == "tEXt" then
        local k, v = data:match("^([^%z]+)%z(.*)$")
        if k == "nanny-tint" and v:match("^#%x%x%x%x%x%x$") then a.meta.tint = v end
      end
    end
  end
  fh:close()
  return a.meta
end

-- plain "water" told apart by the room's name: a brook is a river, a pond a lake
B.WATER_NAMES = { brook = "river", stream = "river", creek = "river", river = "river", ford = "river",
                  rapids = "river", pond = "lake", pool = "lake", lake = "lake", mere = "lake",
                  tarn = "lake", sea = "sea", ocean = "sea", shore = "beach", harbour = "sea",
                  harbor = "sea", bay = "sea", coast = "beach", beach = "beach", strand = "beach",
                  sands = "beach", jetty = "sea", pier = "sea",
                  quay = "sea", wharf = "sea", dock = "sea", docks = "sea" }

-- a healing place told apart by its name: a pub is a tavern (indoors+tavern.png)
B.HEAL_NAMES = { pub = "tavern", tavern = "tavern", inn = "tavern", bar = "tavern", alehouse = "tavern",
                 saloon = "tavern", taproom = "tavern", bakery = "bakery", baker = "bakery",
                 bakers = "bakery" }

-- an indoor room told apart by its name: a forge is a smithy (indoors+smithy.png)
B.INDOOR_NAMES = { smithy = "smithy", smith = "smithy", blacksmith = "smithy", forge = "smithy",
                   smithery = "smithy", armoury = "smithy", armory = "smithy", armourer = "smithy",
                   armorer = "smithy", weaponsmith = "smithy", armoursmith = "smithy",
                   armorsmith = "smithy", weaponry = "smithy", temple = "temple" }
-- the word each kind's picture is shown over
B.INDOOR_OVER = { smithy = "shop", temple = "holy" }

-- a room whose terrain has no picture: its name decides ("the east coast, on a rope bridge")
B.NAME_KIND = { forest = "forest", wood = "forest", woods = "forest", grove = "forest", glade = "forest",
                clearing = "forest", jungle = "jungle", road = "road", path = "road", track = "road",
                trail = "road", lane = "road", cave = "cave", cavern = "cave", tunnel = "cave",
                grotto = "cave", mountain = "mountain", mountains = "mountain", peak = "mountain",
                cliff = "mountain", cliffs = "mountain", ridge = "mountain", hill = "mountain",
                hills = "mountain", field = "fields", fields = "fields", meadow = "fields",
                pasture = "fields", farm = "fields", swamp = "swamp", marsh = "swamp", bog = "swamp",
                fen = "swamp", desert = "desert", dunes = "desert", garden = "garden",
                street = "town", alley = "town", town = "town", village = "town", city = "town",
                square = "square", market = "square", bridge = "bridge" }
function B.name_scene(name)
  local set = {}
  for w in (type(name) == "string" and name or ""):lower():gmatch("%a+") do
    local kind = B.WATER_NAMES[w] or B.NAME_KIND[w]
    if kind then set[kind] = true return set, kind end
  end
  return set, ""
end

function B.has(terrain, word)
  for _, t in ipairs(type(terrain) == "table" and terrain or {}) do if t == word then return true end end
  return false
end
function B.has_heal(terrain) return B.has(terrain, "heal") end

-- the words of a room's terrain that decide its picture, and the name they go by
function B.scene(terrain, name)
  if not B.art then B.scan() end
  local set = {}
  for _, t in ipairs(type(terrain) == "table" and terrain or {}) do
    if not B.NOT_SCENE[t] or B.used[t] or B.used[B.GROUP[t] or ""] then set[t] = true end
  end
  if set.water and not (set.river or set.lake or set.sea) and type(name) == "string" then
    for w in name:lower():gmatch("%a+") do
      local kind = B.WATER_NAMES[w]
      if kind then set.water = nil ; set[kind] = true break end
    end
  end
  if B.has_heal(terrain) and type(name) == "string" then
    for w in name:lower():gmatch("%a+") do
      local kind = B.HEAL_NAMES[w]
      if kind then set.heal = nil ; set[kind] = true break end
    end
  end
  -- an unholy temple keeps the unholy picture
  if set.indoors and type(name) == "string" and not B.has(terrain, "unholy") then
    for w in name:lower():gmatch("%a+") do
      local kind = B.INDOOR_NAMES[w]
      if kind then set[B.INDOOR_OVER[kind]] = nil ; set[kind] = true break end
    end
  end
  local list = {}
  for t in pairs(set) do list[#list + 1] = t end
  table.sort(list)
  return set, table.concat(list, "+")
end

-- the picture that fits best: every word of its name in the room, the room's own words before
-- their groups, more words before fewer. nil, or name, path and whether it fits exactly.
function B.pick(set, key)
  if not B.art then B.scan() end
  if B.art[key] then return key, B.art[key].path, true end
  local wide = {}
  for w in pairs(set) do wide[w] = 2 ; if B.GROUP[w] and not set[B.GROUP[w]] then wide[B.GROUP[w]] = 1 end end
  local best, bestScore
  for name, a in pairs(B.art) do
    local score = 0
    for _, w in ipairs(a.words) do
      if not wide[w] then score = nil break end
      score = score + wide[w] * (B.WEAK[w] and 0.25 or 1)
    end
    if score and (not bestScore or score > bestScore or (score == bestScore and name < best)) then
      best, bestScore = name, score
    end
  end
  if best then return best, B.art[best].path, false end
  if B.art.default then return "default", B.art.default.path, false end
end

-- ---- what was seen, for the next pictures to make ----
local function seen_file() return home() .. "/nanny_banner_seen.lua" end
function B.seen_load()
  B.seen = {}
  if type(table.load) == "function" and io.open(seen_file(), "r") then pcall(table.load, seen_file(), B.seen) end
end
local function seen_save()
  if type(table.save) ~= "function" then return end
  if type(tempTimer) ~= "function" then pcall(table.save, seen_file(), B.seen) return end
  if B.saveT then return end
  B.saveT = tempTimer(30, function() B.saveT = nil ; pcall(table.save, seen_file(), B.seen) end)
end

-- one room seen with this combination; a room counts once, however often you walk through
function B.note(key, num)
  if key == "" then return end
  if not B.seen then B.seen_load() end
  local s = B.seen[key]
  if not s then s = { n = 0, rooms = {}, wrong = 0 } ; B.seen[key] = s end
  num = tonumber(num) or -1
  if num <= 0 or not s.rooms[num] then
    s.n = s.n + 1
    if num > 0 then s.rooms[num] = true end
    seen_save()
  end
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
-- the strip behind a picture, in the picture's own colour: dim at the left under the title,
-- brightest where the picture is (cx, a share of the width), half way at the right end
local function scale(h, k)
  local c = rgb(h)
  return hex({ math.min(255, math.floor(c[1] * k + 0.5)), math.min(255, math.floor(c[2] * k + 0.5)),
               math.min(255, math.floor(c[3] * k + 0.5)) })
end
local function css_tint(m, c, edge, cx)
  if not m.tint then return css_bg(c, edge) end
  cx = math.max(0.05, math.min(0.95, cx))
  return string.format("background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 %s, stop:%.3f %s,"
    .. " stop:1 %s);", scale(m.tint, 0.3), cx, scale(m.tint, 1.15), scale(m.tint, 0.6)) .. edge_css(edge)
end
local function css_pic(path)
  return "background-color: rgba(0,0,0,0); background-image: url(" .. path .. ");"
    .. " background-repeat: no-repeat; background-position: center;"
end
local SHADE_CSS = "background-color: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 rgba(0,0,0,0.88),"
  .. " stop:0.28 rgba(0,0,0,0.55), stop:0.5 rgba(0,0,0,0));"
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
}
local CAPTION_CSS = "QLabel{ background-color: rgba(10,30,70,0.55); color: #c8d8ff; font-weight: bold; font-size: 8pt;"
  .. " border-radius: 3px; padding: 0 4px; qproperty-alignment: 'AlignVCenter | AlignRight'; }"
  .. " QLabel::hover{ background-color: rgba(140,170,255,0.30); color: #ffffff; }"

-- drawn bottom to top: background, the picture, the dip a change of picture fades through, the
-- shade behind the title, the title, then chips and buttons
-- A widget left by an older copy of this file is kept (an update reloads it mid-session), so
-- each one is made only when missing, and those that belong on top are raised again.
local function build()
  if B.box and B.pic and B.dip and B.shade then return end
  local older = B.box ~= nil
  local function full(name) return Geyser.Label:new({ name = name, x = 0, y = 0, width = "100%", height = "100%" }, B.box) end
  B.box = B.box or Geyser.Container:new({ name = "NBB_box", x = 0, y = 0, width = 100, height = B.H })
  B.bg = B.bg or full("NBB_bg")
  if not B.pic then
    B.pic = Geyser.Label:new({ name = "NBB_pic", x = 0, y = 0, width = 10, height = 10 }, B.box)
    B.pic:hide()
  end
  if not B.dip then B.dip = full("NBB_dip") ; B.dip:hide() end
  if not B.shade then B.shade = full("NBB_shade") ; B.shade:setStyleSheet(SHADE_CSS) ; B.shade:hide() end
  if not B.title then
    B.title = Geyser.Label:new({ name = "NBB_title", x = 12, y = 0, width = 300, height = B.H }, B.box)
    B.title:setStyleSheet("background-color: rgba(0,0,0,0);")
  end
  B.chips, B.exits = B.chips or {}, B.exits or {}
  if older then
    for _, l in ipairs({ B.dip, B.shade, B.title, unpack(B.chips) }) do pcall(function() l:raise() end) end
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

-- thin when the vitals strip shows the rose: the exits are there, so the banner is one line
B.THIN_H = 30
function B.thin()
  local S = N.strip
  return type(S) == "table" and S.rose and S.style == "strip" or false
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

-- the picture labels: each one made later is drawn over the one before, the layers above raised again
-- the picture once, right of the middle, over its own tint; one wider than the strip is centred and cut
local function place_pic(w, h)
  local cur = B.cur
  if not cur or not cur.path then return end
  local pw = cur.meta.w or w
  local x = pw >= w and 0 or math.max(0, math.min(w - pw, math.floor(w * 0.56 - pw / 2)))
  B.bg:setStyleSheet(css_tint(cur.kind or cur.meta, cur.c, cur.edge, (x + math.min(pw, w) / 2) / w))
  B.pic:setStyleSheet(css_pic(cur.path))
  B.pic:move(x, 0) ; B.pic:resize(math.min(pw, w), h - 2) ; B.pic:show()
end

-- lay the strip out in a w x h box: the title on the left, then chips and exit buttons right-aligned
function B.fit(w, h)
  if not B.box then return end
  B.w, B.h = w, h
  place_pic(w, h)
  local r = B.room or {}
  local x = w - 8
  local exits = r.exits_sorted or {}
  local thin = B.thin()
  if thin then exits = {} end
  draw_title()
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
        pcall(function() l:setToolTip(e.tip) end)
        pcall(function() l:setCursor("PointingHand") end)
      else
        l:setStyleSheet(EXIT_CSS.none)
        l:echo("")
        l:setClickCallback(function() end)
        pcall(function() l:setToolTip("") end)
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
        pcall(function() l:setToolTip(e.tip) end)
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
  for i = #exits, 1, -1 do
    local e = exits[i]
    local l = pool(B.exits, "NBB_exit", i)
    local bw = 12 + 8 * select(2, e.label:gsub("[^\128-\191]", ""))
    x = x - bw
    l:setStyleSheet(e.hidden and EXIT_CSS.special or e.away and EXIT_CSS.away or EXIT_CSS[e.new])
    l:echo(esc(e.label))
    l:move(x, math.floor((h - 24) / 2)) ; l:resize(bw, 24) ; l:show()
    local dir = e.dir
    l:setClickCallback(function() B.go(e) end)
    pcall(function() l:setToolTip(e.tip) end)
    pcall(function() l:setCursor("PointingHand") end)
    x = x - 4
  end
  for i = #exits + 1, #B.exits do B.exits[i]:hide() end
  x = x - 10
  local terr = r.chips or {}
  for i = #terr, 1, -1 do
    local l = pool(B.chips, "NBB_chip", i)
    -- thin, the line has room to say what the icon stands for
    local short = thin and terr[i].short
    local cw = short and (30 + 7 * select(2, short:gsub("[^\128-\191]", ""))) or 26
    x = x - cw - (short and 6 or 0)
    l:echo(short and ("<span style='font-size: 12pt;'>" .. terr[i].icon .. "</span>"
      .. "<span style='font-size: 9pt; color: rgba(255,255,255,0.80);'>&nbsp;" .. esc(short) .. "</span>") or terr[i].icon)
    l:move(x, math.floor((h - 26) / 2)) ; l:resize(cw, 26) ; l:show()
    pcall(function() l:setToolTip((esc(terr[i].tip):gsub("\n", "<br>"))) end)
  end
  for i = #terr + 1, #B.chips do B.chips[i]:hide() end
  B.title:resize(math.max(60, x - 16), h)
end

-- ---- the room ----
-- from the mapper, when it is loaded: a chip for the room's notes and one for the monsters seen
function B.map_chips(id)
  local out = {}
  if type(elro) ~= "table" or not id or type(roomExists) ~= "function" or not roomExists(id) then return out end
  local notes = type(elro.note_lines) == "function" and elro.note_lines(id) or {}
  if #notes > 0 then
    out[#out + 1] = { icon = "📝", tip = table.concat(notes, "\n"),
      short = B.cut(notes[1], 32) .. (#notes > 1 and (" +" .. (#notes - 1)) or "") }
  end
  local m = elro.mobs
  local rows = type(m) == "table" and type(m.rows) == "function" and m.on and m.on() and m.rows(id) or {}
  if #rows > 0 then
    local t = {}
    for _, r in ipairs(rows) do t[#t + 1] = m.describe(r) end
    out[#out + 1] = { icon = "🐾", tip = "Seen here:\n" .. table.concat(t, "\n"),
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
B.CHIP_WORD = { heal = "healing", shop = "shop", holy = "holy ground", unholy = "unholy ground" }

local function area_of(id)
  if type(getRoomArea) ~= "function" or type(roomExists) ~= "function" or not roomExists(id) then return nil end
  return getRoomArea(id)
end

local function sorted_exits(ex, here)
  local out = {}
  local known = type(elro) == "table" and type(roomExists) == "function"
  local home = known and here and area_of(here)
  for dir, id in pairs(type(ex) == "table" and ex or {}) do
    id = tonumber(id) or 0
    local mapped = id > 0 and (not known or roomExists(id))
    local tip, label = dir, B.SHORT[dir] or dir
    if mapped and known and type(getRoomName) == "function" then
      local nm = getRoomName(id)
      if nm and nm ~= "" then tip = dir .. ": " .. nm end
      local a = area_of(id)
      local an = home and a and a ~= home and type(getRoomAreaName) == "function" and getRoomAreaName(a)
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
        local label = table.concat(cmds, ", ")
        local tip = label
        id = tonumber(id)
        local nm = id and type(getRoomName) == "function" and getRoomName(id)
        if nm and nm ~= "" then tip = tip .. ": " .. nm end
        local a = id and area_of(id)
        local an = home and a and a ~= home and type(getRoomAreaName) == "function" and getRoomAreaName(a)
        if type(an) == "string" and an ~= "" then tip = tip .. " (" .. an .. ")" end
        out[#out + 1] = { dir = cmd, cmds = cmds, label = label, hidden = true, new = false, away = false,
                          tip = tip .. " (not listed: from your map)" }
      end
    end
  end
  table.sort(out, function(a, b)
    local oa, ob = B.ORDER[a.dir] or 99, B.ORDER[b.dir] or 99
    if oa ~= ob then return oa < ob end
    return a.dir < b.dir
  end)
  return out
end
B.sorted_exits, B.EXIT_CSS = sorted_exits, EXIT_CSS

-- take an exit: its command, or each of the commands the map has for it
function B.go(e)
  for _, c in ipairs(e.cmds or { e.dir }) do send(c) end
end

-- fade the picture area through black to the new picture
local function dip(apply)
  B.dip:show()
  apply()
  tween("dip", 300, function(t)
    B.dip:setStyleSheet(string.format("background-color: rgba(0,0,0,%.2f);", (1 - ease(t)) * 0.85))
    if t >= 1 then B.dip:hide() end
  end)
end

function B.room_info(v)
  if type(v) ~= "table" or not B.on then return end
  build()
  local terr, edge = {}, B.edge_of(v.terrain)
  for _, t in ipairs(type(v.terrain) == "table" and v.terrain or {}) do
    if B.CHIP[t] and B.FLAG[t] then terr[#terr + 1] = { icon = B.CHIP[t], tip = t, short = B.CHIP_WORD[t] } end
  end
  for _, c in ipairs(B.map_chips(tonumber(v.num))) do terr[#terr + 1] = c end
  local set, key = B.scene(v.terrain, v.name)
  B.note(key, v.num)
  local name, path, exact = B.pick(set, key)
  if not name or name == "default" then
    local n2, p2 = B.pick(B.name_scene(v.name))
    if n2 and n2 ~= "default" then name, path, exact = n2, p2, false end
  end
  if not B.images then path = nil end
  B.room = { area = v.area, name = v.name, num = tonumber(v.num), chips = terr,
             exits_sorted = sorted_exits(v.exits, tonumber(v.num)),
             key = key, pic = name, exact = exact }
  local c = B.ENV[v.environment or ""] or B.DEFAULT
  local from = B.cur
  -- of several of a kind, the room's number picks one, so a room keeps its picture
  local a = path and B.art[name]
  local var = a and a.vars[(math.floor(tonumber(v.num) or 0) % #a.vars) + 1]
  local own = B.images and B.rooms and B.rooms[tonumber(v.num)]
  if own then var, a, B.room.pic, B.room.exact = { path = own }, nil, "room-" .. v.num, true end
  path = var and var.path
  -- the strip behind is the room's environment colour; for one without, the kind's own colour
  -- (forest.png's, whichever forest shows)
  local kind = B.ENV[v.environment or ""] and { tint = c[2] } or (a and B.meta(a.vars[1]))
    or (var and B.meta(var))
  B.cur = { c = c, edge = edge, path = path, meta = var and B.meta(var), kind = kind }
  if path then
    if path ~= from.path or edge ~= from.edge then
      dip(function() if B.w then place_pic(B.w, B.h) end end)
    elseif B.w and (kind and kind.tint) ~= (from.kind and from.kind.tint) then
      place_pic(B.w, B.h)
    end
    B.shade:show()
  else
    B.pic:hide()
    B.shade:hide()
    if c[1] ~= from.c[1] or c[2] ~= from.c[2] or edge ~= from.edge or from.path then
      local fc = from.path and B.DEFAULT or from.c
      tween("bg", 450, function(t)
        local k = ease(t)
        B.bg:setStyleSheet(css_bg({ mix(fc[1], c[1], k), mix(fc[2], c[2], k) }, edge))
      end)
    end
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

-- the combinations seen, most rooms first, and the picture each one gets
function B.seen_list(only_misses)
  if not B.seen then B.seen_load() end
  local rows = {}
  for key, s in pairs(B.seen) do
    local set = {}
    for w in key:gmatch("[^+]+") do set[w] = true end
    local name, _, exact = B.pick(set, key)
    if not (only_misses and exact) then
      rows[#rows + 1] = { key = key, n = s.n, wrong = s.wrong or 0, pic = name, exact = exact }
    end
  end
  table.sort(rows, function(a, b)
    if a.wrong ~= b.wrong then return a.wrong > b.wrong end
    if a.n ~= b.n then return a.n > b.n end
    return a.key < b.key
  end)
  return rows
end

-- nanny banner [on|off|images on|off|seen [all]|wrong|pictures]
function B.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if rest == "on" or rest == "off" then
    B.on = rest == "on"
    local fh = io.open(file(), "w")
    if fh then fh:write(rest) ; fh:close() end
    if B.on then B.room_info(type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info) else B.slot() end
  elseif rest == "images on" or rest == "images off" then
    B.images = rest == "images on"
    local fh = io.open(images_file(), "w")
    if fh then fh:write(B.images and "on" or "off") ; fh:close() end
    B.cur = { c = B.DEFAULT }
    B.room_info(type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info)
    say(B.images and "the banner shows a picture for each kind of place."
        or "the banner shows the room's colour only, no pictures.")
  elseif rest == "seen" or rest == "seen all" then
    local rows = B.seen_list(rest == "seen")
    if #rows == 0 then say("nothing to list yet: walk around, and each kind of place you pass is counted.") return end
    say((rest == "seen" and "kinds of place without a picture of their own" or "kinds of place seen")
        .. ", most rooms first ('nanny banner seen all' lists every one):")
    for i = 1, math.min(#rows, 20) do
      local r = rows[i]
      cecho(string.format("\n  %-32s %4d room(s)%s  %s", r.key, r.n,
        r.wrong > 0 and string.format(", %d wrong", r.wrong) or "",
        r.exact and "<green>its own picture<reset>"
          or (r.pic and ("<yellow>nearest: " .. r.pic .. "<reset>") or "<red>no picture<reset>")))
    end
    cecho("\n")
  elseif rest == "wrong" then
    local r = B.room
    if not r or not r.key or r.key == "" then say("no kind of place to note here.") return end
    if not B.seen then B.seen_load() end
    B.seen[r.key] = B.seen[r.key] or { n = 1, rooms = {}, wrong = 0 }
    B.seen[r.key].wrong = (B.seen[r.key].wrong or 0) + 1
    seen_save()
    say("noted: " .. r.key .. " with " .. (r.pic and ("the picture " .. r.pic) or "no picture")
        .. " feels wrong. 'nanny banner seen' lists it first.")
  elseif rest == "pictures" then
    B.scan()
    local names = {}
    for n in pairs(B.art) do names[#names + 1] = n end
    table.sort(names)
    say(#names .. " picture(s): " .. table.concat(names, ", ") .. ". Yours go in " .. B.dirs()[1]
        .. ", named by their words ('forest+snow.png'); 'nanny banner pictures' again after adding one.")
    if B.room then B.room_info(gmcp.Room and gmcp.Room.Info) end
  else
    local r = B.room
    say("the room banner is " .. (B.on and "on" or "off") .. "."
        .. (r and r.key and r.key ~= "" and (" Here: " .. r.key .. ", "
          .. (r.exact and "its own picture" or r.pic and ("the picture " .. r.pic) or "no picture") .. ".") or "")
        .. " 'nanny banner on|off|images on|off|seen|wrong|pictures'.")
  end
end

N.verbs = N.verbs or {}
N.verbs.banner = B.cmd

if B.handler then killAnonymousEventHandler(B.handler) end
B.handler = registerAnonymousEventHandler("gmcp.Room.Info", function()
  B.room_info(gmcp.Room and gmcp.Room.Info)
end)
B.art = nil
if type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info then B.room_info(gmcp.Room.Info) end
