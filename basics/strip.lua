-- strip.lua: the vitals pane in a style of your choice. classic: the foe over HP and SP. strip:
-- three columns, you (name and body gauges, HP, SP, thin XP and guild bars), your guild, and the
-- foe; the compass rose at the right end if wanted.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.strip = N.strip or {}
local S = N.strip
S.BODY_TEXT = "background-color: rgba(0,0,0,0); padding-left: 3px; font-size: 7pt; font-weight: bold;"
-- banner.lua styles tooltips; loaded without it, a plain one
N.tip = N.tip or function(l, text) if l then pcall(function() l:setToolTip(text or "") end) end end

S.STYLES = { "classic", "strip" }
S.GH, S.THIN, S.GAP = 20, 6, 3              -- gauge height, thin bar height, gap, px

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function style_file() return getMudletHomeDir() .. "/nanny_vitals.txt" end
if S.style == nil then
  local fh = io.open(style_file(), "r")
  local s = fh and fh:read("*l")
  if fh then fh:close() end
  S.style = (s == "classic") and "classic" or "strip"
end

-- the compass rose at the strip's right end: on from the start
local function rose_file() return getMudletHomeDir() .. "/nanny_vitals_rose.txt" end
if S.rose == nil then
  local fh = io.open(rose_file(), "r")
  S.rose = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end
S.CELL, S.EXTRA_W = 30, 40                  -- a rose cell's width, the column for up, down and the rest

-- the guild and foe cards can be left out; yours always shows
local function cards_file() return getMudletHomeDir() .. "/nanny_vitals_cards.lua" end
if S.cards == nil then
  S.cards = {}
  if type(table.load) == "function" then pcall(table.load, cards_file(), S.cards) end
end
function S.card_on(name)
  if name == "rose" then return S.rose and true or false end
  return S.cards[name] ~= false
end

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
local function commas(n) return N.commas and N.commas(n) or tostring(n) end
local function lh() return N.lh and N.lh() or 15 end
local function tip(g, t)
  if g and g.text and g.text.setToolTip then N.tip(g.text, t) end
end
local function vis(w, on) if w then pcall(function() if on then w:show() else w:hide() end end) end end
local function place(w, x, y, ww, hh) pcall(function() w:move(x, y) ; w:resize(ww, hh) end) end

-- a gauge's text: the label on the left, the figures on the right
local function two_sided(left, right, size)
  return string.format("<table width='100%%' cellspacing='0' cellpadding='0' style='font-size:%dpt;'>"
    .. "<tr><td><b>%s</b></td><td align='right'><b>%s</b>&nbsp;</td></tr></table>", size or 9, left, right or "")
end

local function thin_style(g, front, back)
  g.front:setStyleSheet("background-color: " .. front .. "; border-radius: 2px;")
  g.back:setStyleSheet("background-color: " .. back .. "; border-radius: 2px;")
  g.text:setStyleSheet("background-color: rgba(0,0,0,0);")
end

function S.mid_css()
  return "background-color: #121018; color: #d0d0d0; padding: 3px 6px; "
    .. "border-left: 1px solid #2a2436; border-right: 1px solid #2a2436; "
    .. "qproperty-alignment: 'AlignLeft | AlignTop'; qproperty-wordWrap: true;"
end

-- ================= harvest warning ================================================
-- A Strigoi from the level harvest comes at is warned while none is on, and in its last minute.
-- Not while its length is still being learned: the time left is unknown then.
S.HARVEST_LEVEL, S.HARVEST_WARN = 16, 60
function S.harvest_alert()
  if N.guildName ~= "Strigoi" or not N.harvest_left then return nil end
  local lvl = tonumber(N.gd and N.gd.level)
  if not lvl or lvl < S.HARVEST_LEVEL then return nil end
  local left = N.harvest_left()
  if left == nil then return "missing" end
  if left ~= false and left < S.HARVEST_WARN then return "ending" end
  return nil
end

-- Only the harvest's line pulses: its text and bar toward amber in the last minute, and the
-- red "not on" while none is. S.alertK is how far into the pulse, 0 to 1.
S.ALERT_PERIOD, S.ALERT_DT = 1.2, 0.08
S.alertK = 0
local function mix(a, b, k)
  return string.format("#%02x%02x%02x", math.floor(a[1] + (b[1] - a[1]) * k + 0.5),
    math.floor(a[2] + (b[2] - a[2]) * k + 0.5), math.floor(a[3] + (b[3] - a[3]) * k + 0.5))
end
function S.pulse(from, to) return mix(from, to, S.alertKind and S.alertK or 0) end

function S.alert_frame()
  if not S.alertKind or not S.mid then return end
  S.alertK = 0.5 - 0.5 * math.cos(2 * math.pi * (getEpoch() - (S.alertT0 or 0)) / S.ALERT_PERIOD)
  S.mid:echo(S.guild_html())
end

-- the pulse runs only while a warning stands, on a timer of its own
function S.alert_update()
  local kind = S.style == "strip" and S.midShown and S.harvest_alert() or nil
  if kind == S.alertKind then return end
  S.alertKind, S.alertT0, S.alertK = kind, getEpoch(), 0
  if S.alertTimer then pcall(killTimer, S.alertTimer) ; S.alertTimer = nil end
  if kind then S.alertTimer = tempTimer(S.ALERT_DT, S.alert_frame, true) end
end
-- a reload starts with no pulse running
if S.alertTimer then pcall(killTimer, S.alertTimer) ; S.alertTimer = nil end
S.alertKind = nil

function S.restyle()
  if not S.box then return end
  local gs = N.gauge_style or thin_style
  S.bg:setStyleSheet("background-color: #0d0d11;")
  S.name:setStyleSheet("background-color: rgba(0,0,0,0); color: #e6e0f0; padding-left: 4px;")
  S.mid:setStyleSheet(S.mid_css())
  S.foeName:setStyleSheet("background-color: rgba(0,0,0,0); color: #e6e0f0; padding-left: 4px;")
  gs(S.hp, "#b03030", "#3a1414")
  gs(S.sp, "#3050b0", "#141c3a")
  gs(S.foe, "#b07a20", "#3a2a0c")
  for _, g in ipairs({ S.hp, S.sp, S.foe }) do
    g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 6px;")
  end
  S.xpOver = nil
  thin_style(S.xp, "#6a4fb0", "#241a3a")
  thin_style(S.gxp, "#2f8f6a", "#10301f")
  N.body_trim(S.bodyG)
  for i, g in ipairs(S.bodyG) do
    local b = N.BODY[i]
    g.front:setStyleSheet("background-color: " .. b[3] .. "; border-radius: 2px;")
    g.back:setStyleSheet("background-color: " .. b[4] .. "; border-radius: 2px;")
    g.text:setStyleSheet(S.BODY_TEXT)
  end
end

-- N.point("tox"): a pulsing rim on one of the body gauges, for a guide to point at; N.point() ends it.
-- False when the strip is not on the screen.
function N.point(key)
  if S.pointT then pcall(killTimer, S.pointT) S.pointT = nil end
  local g
  for i, b in ipairs(N.BODY) do
    local bg = (S.bodyG or {})[i]
    if bg then bg.text:setStyleSheet(S.BODY_TEXT) end
    if b[1] == key then g = bg end
  end
  if not g or not S.box or S.box.hidden or S.box.auto_hidden then return false end
  local lit, left = false, 120
  local function beat()
    lit, left = not lit, left - 1
    if left <= 0 then return N.point() end
    g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 1px; font-size: 7pt; font-weight: bold;"
      .. " border-radius: 2px; border: 2px solid " .. (lit and "#ffd98a" or "#8a6a2a") .. ";")
    S.pointT = tempTimer(0.5, beat)
  end
  beat()
  return true
end

-- made on first use inside the vitals pane, and kept across reloads like the pane itself
function S.build()
  if S.box then N.body_trim(S.bodyG or {}) return true end
  local c = N.comps and N.comps.vitals
  if not (c and c.box and Geyser and Geyser.Gauge) then return false end
  local function L(nm) return Geyser.Label:new({ name = "NannyStrip" .. nm, x = 0, y = 0, width = 10, height = 10 }, S.box) end
  local function G(nm) return Geyser.Gauge:new({ name = "NannyStrip" .. nm, x = 0, y = 0, width = 10, height = 10 }, S.box) end
  S.box = Geyser.Container:new({ name = "NannyStrip", x = 0, y = 0, width = "100%", height = "100%" }, c.box)
  S.bg = L("Bg")
  S.name, S.hp, S.sp, S.xp, S.gxp = L("Name"), G("Hp"), G("Sp"), G("Xp"), G("Gxp")
  S.mid = L("Guild")
  S.foeName, S.foe = L("FoeName"), G("Foe")
  S.body = Geyser.Container:new({ name = "NannyStripBody", x = 0, y = 0, width = 10, height = 10 }, S.box)
  S.bodyG = {}
  local n = #N.BODY
  for i, b in ipairs(N.BODY) do
    S.bodyG[i] = Geyser.Gauge:new({ name = "NannyStripBody_" .. b[1], x = ((i - 1) * 100 / n) .. "%", y = 0,
      width = (100 / n - 1) .. "%", height = "100%" }, S.body)
  end
  S.restyle()
  return true
end

-- the strip's own height: a name row, two gauges, two thin bars, or the guild card's lines if taller
S.MID_PAD = 10   -- px: the guild card's padding and borders
function S.height()
  local base = math.floor(lh() * 1.4) + 2 * S.GH + 2 * S.THIN + 5 * S.GAP
  local lines = S.has_mid() and S.midLines or 0
  return math.max(base, lines * lh() + S.MID_PAD)
end

-- the most lines the guild card has needed for this guild; the strip's default height follows it
-- upward only, so a line that comes and goes (the harvest) does not move the layout each time
function S.fit_lines(html)
  local lines = select(2, tostring(html):gsub("</div><div>", "")) + 1
  if S.midGuild ~= N.guildName then S.midGuild, S.midLines = N.guildName, nil end
  if not S.has_mid() or lines <= (S.midLines or 0) then return end
  S.midLines = lines
  local c = N.comps and N.comps.vitals
  if c and c.fit == S.fit and c.hint_h ~= S.height() then
    c.hint_h = S.height()
    if N.relayout then N.relayout() end
  end
end

-- the guild's own progress for the thin bar under XP: cur, max, the words on hover
function S.guild_progress()
  local g, name = N.gd or {}, N.guildName
  if name == "Strigoi" then
    local pts = tonumber(g.points)
    -- from the level's cost as 'foresee' prints it to the game's 'next', or the next level's cost
    if type(N.foresee) == "table" then
      local done, whole, tip = N.foresee.progress(g.level, pts, g.next)
      if done then return done, whole, tip end
    end
    if pts then return 0, 1, "GP " .. commas(pts) end
  elseif name == "Khorne" and N.kh_progress then
    return N.kh_progress(g)
  elseif name == "Druid" and g.gexp ~= nil then
    local p = tonumber((tostring(g.gexp):gsub("%%$", "")))
    if p then return p, 100, "gexp " .. p .. "%" end
  end
end

local function count_minions(state)
  local n = 0
  for _, m in pairs(type((N.gd or {}).minions) == "table" and N.gd.minions or {}) do
    if type(m) == "table" and m.state == state then n = n + 1 end
  end
  return n
end

-- the guild's change to each stat as a card, in the game's words: green up, red down
S.STATS = { "str", "dex", "con", "int" }
function S.stat_cards(g)
  local out = {}
  for _, k in ipairs(S.STATS) do
    local word, wcol, step
    if N.stat_word then word, wcol, step = N.stat_word(g[k]) end
    local bg = (step or 0) > 0 and "#1e3a1e" or (step or 0) < 0 and "#4a1c1c" or "#1c1a22"
    out[#out + 1] = string.format("<td bgcolor='%s' style='color:%s; padding: 0 3px; white-space:nowrap;'><b>%s</b> %s</td>",
      bg, wcol or "#8a8496", k:upper(), word or "?")
  end
  -- a cell each, so a card never breaks across lines
  return "<table cellspacing='2' cellpadding='0' style='font-size:8pt;'><tr>" .. table.concat(out) .. "</tr></table>"
end

local function mmss(s) s = math.max(0, math.floor(s)) ; return string.format("%d:%02d", math.floor(s / 60), s % 60) end

-- the harvest while it is on: what it gave and how long it has left; nil when off
function S.harvest_text(g)
  if not N.harvest_left then return nil end
  local left, len = N.harvest_left()
  if left == nil then return nil end
  -- what it gave: the stats its lines named
  local gains, run = {}, N.sbuffs and N.sbuffs.on.harvest
  if run and type(run.stats) == "table" then
    for _, s in ipairs(run.stats) do gains[#gains + 1] = s end
  end
  local when = (left == false and "learning") or (left < 0 and (mmss(-left) .. " over")) or mmss(left)
  -- the bar in the line itself, after the time: a widget under the text would sit on it
  local share = (left == false) and 1 or math.max(0, math.min(left / math.max(len, 1), 1))
  local W = S.HARV_W
  local fill = math.floor(W * share + 0.5)
  -- in its last minute the line pulses toward amber
  local amber = { 255, 190, 70 }
  local cells = (fill > 0 and string.format("<td width='%d' bgcolor='%s'></td>", fill, S.pulse({ 0x2f, 0x6f, 0x9a }, amber)) or "")
    .. (fill < W and string.format("<td width='%d' bgcolor='#1c2e3c'></td>", W - fill) or "")
  return string.format("<table cellspacing='0' cellpadding='0'><tr><td style='color:%s;'><b>harvest</b> %s"
    .. " &#183; %s&nbsp;&nbsp;</td><td valign='middle'><table cellspacing='0' cellpadding='0' height='5' "
    .. "style='font-size:2pt;'><tr>%s</tr></table></td></tr></table>",
    S.pulse({ 0x6f, 0xb8, 0xe0 }, amber), #gains > 0 and table.concat(gains, " ") or "", when, cells)
end
S.HARV_W = 70

-- the middle column shows for a guild with a pane, or for the superguild alone
function S.has_mid()
  return S.card_on("guild") and (N.guildName ~= nil or (N.stripG ~= nil and N.stripG.Ones ~= nil))
end

-- the middle column: a few lines of what the guild is doing now
function S.guild_html()
  local g, name = N.gd or {}, N.guildName
  local ones = N.stripG and N.stripG.Ones
  if not name and not ones then return "" end
  local grey = "<span style='color:#9a93b0;'>"
  local lines = {}
  if not name then
    -- only the superguild known
  elseif name == "Strigoi" then
    lines[1] = string.format("<b>Strigoi</b> %s&#183; L%s &#183; %s</span>", grey, esc(g.level or "?"), esc(g.form or "?"))
    local bits = {}
    local w = type(g.wasp) == "table" and g.wasp
    if w and tonumber(w.out) == 1 then bits[#bits + 1] = "wasp " .. esc(w.hp or "?") .. "%" end
    local pana = N.pana_html and N.pana_html()
    if pana then bits[#bits + 1] = pana end
    local per = S.gp_per_beat()
    if per then bits[#bits + 1] = "<span style='color:#b8a6e6;'>" .. commas(per) .. " gp/beat</span>" end
    lines[2] = table.concat(bits, " &#183; ")
    lines[3] = S.stat_cards(g)
    local h = S.harvest_text(g)
    if h then lines[4] = h
    elseif S.harvest_alert() == "missing" then
      lines[4] = "<span style='color:" .. S.pulse({ 0x7a, 0x30, 0x3a }, { 255, 96, 112 }) .. ";'><b>harvest</b> &#183; not on</span>"
    end
  elseif name == "Druid" then
    lines[1] = string.format("<b>Druid</b> %s%s&#183; %s</span>", grey,
      g.level ~= nil and ("&#183; L" .. esc(g.level) .. " ") or "", esc(g.tree or "?"))
    local pets = {}
    for _, p in ipairs(type(g.pets) == "table" and g.pets or {}) do
      if type(p) == "table" then pets[#pets + 1] = esc(p.name or "?") .. " " .. esc(p.hp or "?") .. "%" end
    end
    lines[2] = #pets > 0 and table.concat(pets, " &#183; ") or (grey .. "no pets out</span>")
  elseif name == "Vikings" and N.vik_strip_lines then
    lines = N.vik_strip_lines(g)
  elseif name == "Khorne" and N.kh_strip_lines then
    lines = N.kh_strip_lines(g)
  elseif name == "Alchemy" then
    lines[1] = "<b>Alchemy</b>"
    lines[2] = string.format("minions out %d &#183; packed %d", count_minions("out"), count_minions("packed"))
    -- the concoctions held, by name and count
    local pots = {}
    for nm, n in pairs(type(g.concoctions) == "table" and g.concoctions or {}) do
      if (tonumber(n) or 0) > 0 then pots[#pots + 1] = esc(nm) .. " &#215;" .. esc(n) end
    end
    table.sort(pots)
    local cs = type(g.concoction_slots) == "table" and g.concoction_slots or {}
    lines[3] = grey .. "concoctions " .. esc(cs.held or #pots) .. "/" .. esc(cs.max or "?") .. "</span>"
      .. (#pots > 0 and (" " .. table.concat(pots, " &#183; ")) or "")
  else
    lines[1] = "<b>" .. esc(name) .. "</b>" .. (g.level and (" " .. grey .. "&#183; L" .. esc(g.level) .. "</span>") or "")
  end
  -- the superguild beside the guild: its own line under a short guild, else the end of the
  -- first, so a line the guild adds later (the harvest) still fits
  if ones and N.ones_line then
    local l = N.ones_line(ones)
    if #lines >= 3 then
      lines[1] = lines[1] .. " " .. grey .. "&#183;</span> " .. (N.ones_short and N.ones_short(ones) or l)
    else lines[#lines + 1] = l end
  end
  -- a block per line: a <br> after the cards' table would leave an empty line
  return "<div style='font-size:9pt;'><div>" .. table.concat(lines, "</div><div>") .. "</div></div>"
end

-- the rose's width, the same in every room: captions naming other areas, three cells, and the
-- column beside it
S.CAP_W, S.CAP_CHARS = 140, 19
function S.rose_w()
  return S.CAP_W + S.GAP * 2 + 3 * S.CELL + 4 + S.GAP * 2 + S.EXTRA_W
end

-- a caption cut to fit its fixed width; the whole name is on hover
local function caption_text(s)
  s = tostring(s)
  local n = select(2, s:gsub("[^\128-\191]", ""))
  if n <= S.CAP_CHARS then return s end
  local out, k = {}, 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    k = k + 1
    if k >= S.CAP_CHARS then break end
    out[#out + 1] = ch
  end
  return table.concat(out) .. "…"
end

local CAPTION_CSS = "QLabel{ background-color: rgba(10,30,70,0.55); color: #c8d8ff; font-weight: bold; font-size: 8pt;"
  .. " border-radius: 3px; padding: 0 4px; qproperty-alignment: 'AlignVCenter | AlignRight'; }"
  .. " QLabel::hover{ background-color: rgba(140,170,255,0.30); color: #ffffff; }"

-- a special exit ('enter tent', 'climb'): purple, the mapper's colour for ways that are not a direction
local SPECIAL_CSS = "QLabel{ background-color: rgba(50,20,75,0.60); color: #e2ccff; font-weight: bold; font-size: 8pt;"
  .. " border: 1px solid #a070e0; border-radius: 3px; padding: 0 4px; qproperty-alignment: 'AlignVCenter | AlignRight'; }"
  .. " QLabel::hover{ background-color: rgba(195,110,255,0.30); color: #ffffff; }"
-- a hidden way noted by the mapper and not kept: the same, dashed
S.MAYBE_CSS = SPECIAL_CSS:gsub("rgba%(50,20,75,0.60%)", "rgba(50,20,75,0.30)"):gsub("1px solid", "1px dashed")
-- a hidden way that came in here: teal, dashed, as on the banner
S.CAME_CSS = S.MAYBE_CSS:gsub("rgba%(50,20,75,0.30%)", "rgba(10,60,60,0.40)"):gsub("#e2ccff", "#a8eee2")
  :gsub("#a070e0", "#3fc4b0"):gsub("rgba%(195,110,255,0.30%)", "rgba(80,220,200,0.30)")
-- the tooltip look, added after the variants so their rewrites leave it alone
CAPTION_CSS, SPECIAL_CSS = CAPTION_CSS .. (N.TIP_CSS or ""), SPECIAL_CSS .. (N.TIP_CSS or "")
S.MAYBE_CSS, S.CAME_CSS = S.MAYBE_CSS .. (N.TIP_CSS or ""), S.CAME_CSS .. (N.TIP_CSS or "")
S.PLAIN = { up = true, down = true }

-- what gets a caption, at most three: compass exits into other areas (their area named), then the
-- special exits, a way that came in here first; those that do not fit fold into "+N more". Up and
-- down stay beside the rose. Returns the captions and the set of exits folded away.
local function caption_exits()
  local B, out, folded = N.banner, {}, {}
  if type(B) ~= "table" or not B.ROSE then return out, folded end
  for _, e in ipairs(S.exits or {}) do
    if #out < 3 and e.away and B.ROSE[e.dir] then out[#out + 1] = e end
  end
  local others = {}
  for _, e in ipairs(S.exits or {}) do
    if e.arrived then table.insert(others, 1, e)
    elseif not B.ROSE[e.dir] and not S.PLAIN[e.dir] then others[#others + 1] = e end
  end
  local slots = 3 - #out
  if #others > slots and slots >= 1 then
    local extra, names = {}, {}
    for i = slots, #others do
      extra[#extra + 1] = others[i] ; folded[others[i]] = true ; names[#names + 1] = others[i].label
    end
    for i = 1, slots - 1 do out[#out + 1] = others[i] end
    out[#out + 1] = { dir = "\127more", label = "+" .. #extra .. " more", more = extra, hidden = true,
      new = false, away = false, tip = table.concat(names, "\n") }
  else
    for i = 1, math.min(slots, #others) do out[#out + 1] = others[i] end
  end
  return out, folded
end


local function rose_cell(key)
  S.roseCells = S.roseCells or {}
  if not S.roseCells[key] then
    S.roseCells[key] = Geyser.Label:new({ name = "NannyStripRose_" .. key, x = 0, y = 0, width = 10, height = 10 }, S.box)
  end
  return S.roseCells[key]
end

local function exit_css(e)
  local css = type(N.banner) == "table" and N.banner.EXIT_CSS
  if not css then return "QLabel{ background-color: #222; color: #eee; border-radius: 4px; qproperty-alignment: AlignCenter; }" end
  return N.banner.exit_css(e)
end

local function exit_button(l, e, text)
  l:setStyleSheet(exit_css(e))
  l:echo(e and esc(text) or "")
  local dir = e and e.dir
  l:setClickCallback(function(ev) if e then N.banner.press(e, ev) end end)
  N.tip(l, e and e.tip or "")
  pcall(function() l:setCursor(e and "PointingHand" or "Arrow") end)
end

-- the room's exits on the rose: the compass in a 3 x 3 grid, up to three others beside it
function S.draw_rose()
  if not (S.box and S.rose and S.style == "strip" and S.roseAt) then return end
  local B = N.banner
  if type(B) ~= "table" or not B.ROSE then return end
  local away, folded = caption_exits()
  local capW = S.CAP_W
  local captioned = folded
  for _, e in ipairs(away) do captioned[e] = true end
  local by, rest = {}, {}
  for _, e in ipairs(S.exits or {}) do
    if B.ROSE[e.dir] then by[e.dir] = e elseif not captioned[e] then rest[#rest + 1] = e end
  end
  local x0, y0, cw, ch = S.roseAt[1], S.roseAt[2], S.CELL, S.roseAt[3]
  -- each compass caption on its direction's row of the rose, or the nearest row still free; the
  -- special exits take the rows left
  local rowOf, taken = {}, {}
  for i, e in ipairs(away) do
    local at = B.ROSE[e.dir]
    local want = at and at[2] or 0
    local order = at and { want, want + 1, want - 1, want + 2, want - 2 } or { 0, 1, 2 }
    for _, r in ipairs(order) do
      if r >= 0 and r <= 2 and not taken[r] then rowOf[i], taken[r] = r, true break end
    end
  end
  for i = 1, 3 do
    local l = rose_cell("cap" .. i)
    local e = away[i]
    if e then
      local dir = e.dir
      l:setStyleSheet(B.ROSE[dir] and CAPTION_CSS or e.arrived and S.CAME_CSS or e.maybe and S.MAYBE_CSS
        or SPECIAL_CSS)
      l:echo(esc(caption_text(e.label)))
      place(l, x0 + S.GAP, y0 + rowOf[i] * (ch + 2), capW, ch) ; l:show()
      l:setClickCallback(function(ev) N.banner.press(e, ev) end)
      N.tip(l, e.tip)
      pcall(function() l:setCursor("PointingHand") end)
    else
      l:hide()
    end
  end
  x0 = x0 + capW + S.GAP * 2
  for dir, at in pairs(B.ROSE) do
    local l = rose_cell(dir)
    place(l, x0 + at[1] * (cw + 2), y0 + at[2] * (ch + 2), cw, ch) ; l:show()
    exit_button(l, by[dir], B.SHORT[dir] or dir)
  end
  local ex = x0 + 3 * (cw + 2) + S.GAP
  for i = 1, 3 do
    local l = rose_cell("x" .. i)
    local e = rest[i]
    if e then
      place(l, ex, y0 + (i - 1) * (ch + 2), S.EXTRA_W, ch) ; l:show()
      exit_button(l, e, B.SHORT[e.dir] or e.dir)
    else
      l:hide()
    end
  end
end

local function rose_hide()
  for _, l in pairs(S.roseCells or {}) do vis(l, false) end
end

-- the room's exits, from Room.Info, sorted and marked as the banner does
function S.room(v)
  local B = N.banner
  if type(v) ~= "table" or type(B) ~= "table" or not B.sorted_exits then return end
  S.exits = B.sorted_exits(v.exits, tonumber(v.num))
  S.draw_rose()
end

-- the harvest's bar is drawn in its line now; a widget kept from an older copy is hidden
function S.draw_harvest()
  if S.harv then vis(S.harv, false) end
end

-- the row under the foe: made on first use; a left click steps the rotation's mode, a right
-- click its list, as on the guild pane
function S.combat_row()
  if not S.rot then
    S.rot = Geyser.Label:new({ name = "NannyStripRot", x = 0, y = 0, width = 10, height = 10 }, S.box)
    S.rot:setStyleSheet("background-color: #16131f; color: #d0d0d0; border-radius: 3px; padding-left: 4px;")
    S.rot:setClickCallback(function(ev) if N.rot_click then N.rot_click(ev) end end)
    N.tip(S.rot, "rotation: left click steps the mode, right click the list")
  end
  return S.rot
end

-- guild points per combat beat since the soulmark, as 'soultick' counts them
function S.gp_per_beat()
  local _, _, perc = N.soultick((N.gd or {}).soultick)
  if not perc or perc <= 0 then return nil end
  return math.floor(perc)
end

function S.draw_combat()
  if not (S.rot and S.combatShown) then return end
  -- the session's experience per hour; guild points per beat are in the guild's column
  local rate = N.xp_session and select(3, N.xp_session())
  S.rot:echo(two_sided("<span style='font-weight:normal;'>" .. (N.rot_html and N.rot_html() or "") .. "</span>",
    rate and ("<span style='color:#b8a6e6;'>" .. rate:gsub("/hr$", "") .. " XP/hr</span>") or "", 9))
end

-- what the score card had beyond the strip, on hover over the name
function S.name_tip()
  local st = N.st or {}
  local out = {}
  if st.race then out[#out + 1] = tostring(st.race) end
  if st.gold then out[#out + 1] = "Gold " .. commas(st.gold) end
  if st.qp then out[#out + 1] = "QP " .. commas(st.qp) end
  local stats = {}
  for _, k in ipairs({ "str", "dex", "con", "int" }) do
    if st[k] then stats[#stats + 1] = k:sub(1, 1):upper() .. k:sub(2) .. " " .. tostring(st[k]) end
  end
  if #stats > 0 then out[#out + 1] = table.concat(stats, "  ") end
  return table.concat(out, "\n")
end

-- the width the middle column's widest line wants, guessed from its text, cells and fixed widths
S.MID_MIN_PX, S.MID_MAX, S.MID_STEP = 220, 0.30, 30   -- px, share of the strip, px
S.FOE_MIN, S.MID_SQUEEZE, S.LEFT_MIN = 240, 150, 220   -- px: the least each keeps on a narrow strip
function S.mid_need(html)
  local widest = 0
  local body = tostring(html or ""):match("^<div[^>]*><div>(.*)</div></div>$") or tostring(html or "")
  for line in (body .. "</div><div>"):gmatch("(.-)</div><div>") do
    local fixed = 0
    for px in line:gmatch("width='(%d+)'") do fixed = fixed + tonumber(px) end
    local cells = select(2, line:gsub("<td", ""))
    local text = line:gsub("<[^>]*>", ""):gsub("&#?%w+;", "x")
    local chars = select(2, text:gsub("[^\128-\191]", ""))
    widest = math.max(widest, math.floor(chars * 7.2) + cells * 8 + fixed)
  end
  return widest + 20   -- the column's padding and borders
end
-- in steps, so a line a little longer or shorter does not move the columns
function S.mid_step(px) return math.ceil(px / S.MID_STEP) * S.MID_STEP end

-- lay the strip out in a w x h pane
function S.fit(w, h)
  S.wh = { w, h }
  if not S.box or S.style ~= "strip" then return end
  local gap = S.GAP
  local guild = S.has_mid()
  local foe = S.card_on("foe")
  S.foeShown = foe
  local rosew = S.rose and S.rose_w() or 0
  local cols = w - rosew
  -- the middle column as wide as its widest line wants, at least MID_MIN_PX, at most a share of the strip
  local mw = 0
  if guild then
    local want = S.midNeed and S.mid_step(S.midNeed) or cols
    mw = math.floor(math.min(cols * (foe and S.MID_MAX or 0.5), math.max(S.MID_MIN_PX, want)))
  end
  local lw = foe and math.floor(cols * (guild and 0.37 or 0.5)) or (cols - mw)
  local rw = foe and (cols - lw - mw) or 0
  -- narrow, the guild column and then yours give way before the foe's is too small to read
  if foe and rw < S.FOE_MIN then
    local short = S.FOE_MIN - rw
    local fromMid = guild and math.min(short, math.max(0, mw - S.MID_SQUEEZE)) or 0
    mw, short = mw - fromMid, short - fromMid
    local fromLeft = math.min(short, math.max(0, lw - S.LEFT_MIN))
    lw = lw - fromLeft
    rw = cols - lw - mw
  end
  if S.rose then
    local ch = math.floor((h - 2 * gap - 4) / 3)
    S.roseAt = { cols + gap, math.floor((h - 3 * ch - 4) / 2), ch }
    S.draw_rose()
    -- the same thin line as between the other columns
    if not S.div then
      S.div = Geyser.Label:new({ name = "NannyStripDiv", x = 0, y = 0, width = 1, height = 10 }, S.box)
      S.div:setStyleSheet("background-color: #2a2436;")
    end
    place(S.div, cols, 0, 1, h) ; S.div:show()
  else
    S.roseAt = nil
    rose_hide()
    if S.div then vis(S.div, false) end
  end
  place(S.bg, 0, 0, w, h)
  local nh = math.floor(lh() * 1.4)
  local hasG = S.guild_progress() ~= nil
  S.hasG = hasG
  local thin = hasG and 2 or 1
  local gh = math.min(S.GH + 4, math.floor((h - nh - gap * 4 - thin * (S.THIN + gap)) / 2))
  if gh < 12 then thin = 0 ; gh = math.max(10, math.floor((h - nh - gap * 4) / 2)) end
  local x, cw = gap, lw - 2 * gap
  -- the body gauges beside the name: they are about you, not the fight
  -- as wide as the name leaves, guessed from its length
  local st = N.st or {}
  local nameW = 8 + 9 * #tostring(st.name or "") + 6 * #(" · L" .. tostring(st.level or "") .. " · " .. tostring(st.guild or ""))
  local bw = math.max(4 * 40, math.min(4 * 72, cw - nameW - gap))
  place(S.name, x, gap, cw - bw - gap, nh)
  place(S.body, x + cw - bw, gap + 2, bw, nh - 4)
  local y = gap + nh
  place(S.hp, x, y, cw, gh)
  place(S.sp, x, y + gh + gap, cw, gh)
  local ty = y + 2 * (gh + gap)
  vis(S.xp, thin >= 1) ; vis(S.gxp, thin >= 2)
  place(S.xp, x, ty, cw, S.THIN)
  S.xpAt = { x, ty, cw, S.THIN }
  place(S.gxp, x, ty + S.THIN + gap, cw, S.THIN)
  vis(S.mid, guild)
  if guild then place(S.mid, lw, 0, mw, h) end
  S.draw_harvest()
  x, cw = lw + mw + gap, rw - 2 * gap
  vis(S.foeName, foe) ; vis(S.foe, foe)
  if not foe then
    S.foeAt, S.chipAt, S.combatShown = nil, nil, false
    vis(S.rot, false) ; vis(S.sess, false)
    S.draw_chips()
    S.draw_ghosts()
    return
  end
  place(S.foeName, x, gap, cw, nh)
  -- for the Strigoi a row under the foe: the rotation, and guild points per combat beat
  local combat = N.guildName == "Strigoi"
  S.combatShown = combat
  place(S.foe, x, y, cw, gh)
  S.foeAt = { x, y, cw, gh }
  -- under it the Strigoi's combat row, or for every other guild the session so far
  local row = combat and S.combat_row() or S.session_row()
  place(row, x, y + gh + gap, cw, gh) ; row:show()
  local other
  if combat then other = S.sess else other = S.rot end
  if other then vis(other, false) end
  if not combat then S.draw_session() end
  -- the buffs and debuffs running, in the room left under that row
  local cy = y + 2 * (gh + gap)
  S.chipAt = { x, cy, cw, h - cy - 1 }
  S.draw_chips()
end

-- the running timers' chips in their own row at the foot of the foe column; where that row has
-- no room, at the right end of the foe gauge instead
S.CHIP_MIN_H = 11
function S.draw_chips()
  local chips = N.timer_chips and N.timer_chips()
  local at = S.chipAt
  local roomy = at and at[4] >= S.CHIP_MIN_H
  if roomy and S.box then
    if not S.chipRow then
      S.chipRow = Geyser.Label:new({ name = "NannyStripChips", x = 0, y = 0, width = 10, height = 10 }, S.box)
      S.chipRow:setStyleSheet("background-color: rgba(0,0,0,0); qproperty-alignment: 'AlignLeft | AlignVCenter';")
    end
    place(S.chipRow, at[1], at[2], at[3], at[4])
    S.chipRow:echo(chips and ("<span style='font-size:7pt;'>" .. chips .. "</span>") or "")
    vis(S.chipRow, chips ~= nil)
  elseif S.chipRow then
    vis(S.chipRow, false)
  end
  return (not roomy) and chips or nil
end

function S.session_row()
  if not S.sess then
    S.sess = Geyser.Label:new({ name = "NannyStripSession", x = 0, y = 0, width = 10, height = 10 }, S.box)
    S.sess:setStyleSheet("background-color: #16131f; color: #b8b0cc; border-radius: 3px; padding-left: 6px;")
    N.tip(S.sess, "this session: experience gained, per hour, and time since the first seen")
  end
  return S.sess
end

-- "this session  +12,340 XP · 45k/hr · 1h 05m"
function S.draw_session()
  if not S.sess or S.combatShown or not N.xp_session then return end
  local gained, secs, rate = N.xp_session()
  local right = S.guild_right()
  if not gained then S.sess:echo(right and two_sided("", right, 9) or "") return end
  local m = math.floor(secs / 60)
  local t = m >= 60 and string.format("%dh %02dm", math.floor(m / 60), m % 60) or (m .. "m")
  -- the gain and the rate; since when, on hover, so a guild's figure on the right still fits
  local sign = gained >= 0 and "+" or ""
  local left = string.format("<span style='font-weight:normal;'><b style='color:#d8d0ea;'>%s%s</b> XP &#183; %s</span>",
    sign, commas(gained), rate or "...")
  N.tip(S.sess, string.format("this session: %s%s XP in %s", sign, commas(gained), t))
  S.sess:echo(right and two_sided(left, right, 9) or ("<span style='font-size:9pt;'>" .. left .. "</span>"))
end

-- a guild's one figure for the fight, at the right end of the session row
function S.guild_right()
  if N.guildName == "Khorne" and N.kh_bite_html then return N.kh_bite_html(N.gd or {}) end
  local sg = N.stripG or {}
  local function word(k, v) return "<span style='color:#6a6478; font-weight:normal;'>" .. k .. "</span> "
    .. "<span style='color:#b8a6e6;'>" .. esc(v) .. "</span>" end
  local s, c = sg.Simyarin or {}, sg.Cthulhu or {}
  if s.confidence then return word("confidence", s.confidence) end
  local bits = {}
  if c.mythos_level then bits[#bits + 1] = word("mythos", c.mythos_level) end
  if c.sanity then bits[#bits + 1] = "<span style='color:#b8a6e6;'>" .. esc(c.sanity) .. "</span>" end
  if #bits > 0 then return table.concat(bits, " <span style='color:#6a6478;'>&#183;</span> ") end
  return nil
end

-- ---- hits: a ghost of what was just lost, and the change as a number ----
-- A loss leaves a pale ghost from the new level up to the old for a moment, which then drains
-- away; the change shows by the figures, summed while hits come close together, then fades.
S.GHOST_HOLD, S.GHOST_RATE, S.SUM_GAP, S.NUM_SHOW, S.NUM_FADE = 0.6, 0.8, 1.2, 0.9, 0.6
S.GHOST_COL = { hp = "rgba(255,225,210,0.75)", foe = "rgba(255,235,160,0.75)" }
S.fx = S.fx or {}

local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end

-- a new level for one gauge (a share of full, 0..1) and the change in its own units
function S.hit(key, frac, change)
  local f = S.fx[key]
  if not f or not frac then S.fx[key] = frac and { frac = frac } or nil ; S.draw_ghosts() ; return end
  local t = now()
  if math.abs(frac - f.frac) < 1e-9 then return end
  if frac < f.frac then
    f.top = math.max(f.top or f.frac, f.frac)
    f.hold = t + S.GHOST_HOLD
  elseif f.top and frac >= f.top then
    f.top = nil
  end
  f.sum = ((f.at and t - f.at < S.SUM_GAP) and f.sum or 0) + (change or 0)
  f.at = t
  f.frac = frac
  S.fx_start()
end

-- the change by the figures, fading out; "" when there is none
function S.num_html(key, fmt)
  local f = S.fx[key]
  if not (f and f.at and f.sum and f.sum ~= 0) then return "" end
  local age = now() - f.at
  local a = age <= S.NUM_SHOW and 1 or (1 - (age - S.NUM_SHOW) / S.NUM_FADE)
  if a <= 0 then return "" end
  local col = f.sum < 0 and "255,120,110" or "130,230,130"
  return string.format("<span style='color: rgba(%s,%.2f);'>%s</span>&nbsp;&nbsp;", col, a,
    string.format(fmt or "%+d", f.sum))
end

local function ghost(key, g)
  S.ghosts = S.ghosts or {}
  local l = S.ghosts[key]
  if not l and g then
    l = Geyser.Label:new({ name = "NannyGhost" .. key, x = 0, y = 0, width = 0, height = "100%" }, g)
    l:setStyleSheet("background-color: " .. S.GHOST_COL[key] .. "; border-radius: 2px;")
    S.ghosts[key] = l
    pcall(function() g.text:raise() end)
    for _, t in pairs(S.ticks or {}) do pcall(function() t:raise() end) end
  end
  return l
end

-- place each ghost between its gauge's level and the old one
function S.draw_ghosts()
  for key, g in pairs({ hp = S.hp, foe = S.foe }) do
    local f = S.fx[key]
    local on = f and f.top and f.top > f.frac and S.style == "strip" and (key ~= "foe" or S.foeShown ~= false)
    local l = on and ghost(key, g) or (S.ghosts or {})[key]
    if l then
      if on then
        pcall(function()
          l:move(string.format("%.2f%%", f.frac * 100), 0)
          l:resize(string.format("%.2f%%", (f.top - f.frac) * 100), "100%")
          l:show()
          g.text:raise()   -- the figures stay readable over the ghost
          for _, t in pairs(S.ticks or {}) do t:raise() end
        end)
      else
        vis(l, false)
      end
    end
  end
end

-- one frame: ghosts drain after their hold, numbers fade; the timer stops when all are done
function S.fx_tick(dt)
  local t, busy = now(), false
  for _, f in pairs(S.fx) do
    if f.top and t >= (f.hold or 0) then
      f.top = f.top - S.GHOST_RATE * (dt or 0.05)
      if f.top <= f.frac then f.top = nil end
    end
    if f.top then busy = true end
    if f.at and f.sum ~= 0 and t - f.at < S.NUM_SHOW + S.NUM_FADE then busy = true end
  end
  S.draw_ghosts()
  if S.style == "strip" and S.box then S.draw_hp() ; S.draw_foe() end
  if not busy and S.fxTimer then killTimer(S.fxTimer) ; S.fxTimer = nil end
  return busy
end

function S.fx_start()
  S.draw_ghosts()
  if not S.fxTimer and type(tempTimer) == "function" then
    S.fxTimer = tempTimer(0.05, function() S.fx_tick(0.05) end, true)
  end
end

-- HP and SP with their figures; a loss of HP leaves a ghost and its number
function S.draw_hp()
  local vt = N.vt or {}
  local function bar(g, label, cur, max, extra)
    cur, max = tonumber(cur), tonumber(max)
    if not cur then g:setValue(0, 1, two_sided(label, "?")) return end
    if not max or max <= 0 then max = cur end
    g:setValue(math.max(cur, 0), math.max(max, 1), two_sided(label, (extra or "") .. cur .. " / " .. max))
  end
  local cur, max = tonumber(N.bp and N.bp[1] or vt.hp), tonumber(N.bp and N.bp[2] or vt.maxhp)
  if cur and max and max > 0 then
    local f = S.fx.hp
    local frac = math.max(0, math.min(cur / max, 1))
    if not f or f.cur ~= cur then
      S.hit("hp", frac, f and f.cur and (cur - f.cur) or 0)
      if S.fx.hp then S.fx.hp.cur = cur end
    else
      f.frac = frac                     -- max HP changed, HP did not
      if f.top and f.top <= frac then f.top = nil end
    end
  end
  if N.bp then
    bar(S.hp, "BP", N.bp[1], N.bp[2], S.num_html("hp"))
    S.sp:setValue(0, 1, two_sided("SP", "blood"))
  else
    bar(S.hp, "HP", vt.hp, vt.maxhp, S.num_html("hp"))
    bar(S.sp, "SP", vt.sp, vt.maxsp)
  end
end

-- the foe by name with its health; a new foe starts without a ghost
function S.draw_foe()
  local f = N.foeV
  if f then
    local hpct, exact = N.foe_health(f)
    -- a new foe, also the next of the same name
    local cur = type(N.foehp) == "table" and N.foehp.cur or nil
    if S.foeWho ~= f.name or (cur and S.foeCur and cur ~= S.foeCur) then S.foeWho, S.fx.foe = f.name, nil end
    S.foeCur = cur or S.foeCur
    local fx = S.fx.foe
    -- the share of its health the XP since the last draw took, once a rate is learned
    local d = type(N.foehp) == "table" and N.foehp.take_dmg and N.foehp.take_dmg()
    local change = (exact and fx and fx.pct and (hpct - fx.pct)) or (not exact and d and -d) or 0
    if not fx or fx.pct ~= hpct then
      -- a shape alone is only a guess: its jumps get a ghost but no number
      S.hit("foe", hpct / 100, change)
      if S.fx.foe then S.fx.foe.pct = hpct end
    elseif change ~= 0 then
      -- held at its band's floor: the level stays, the damage still shows
      local t = now()
      fx.sum = ((fx.at and t - fx.at < S.SUM_GAP) and fx.sum or 0) + change
      fx.at = t
      S.fx_start()
    end
    S.foeName:echo(two_sided(esc(f.name) .. ((f.shape and f.shape ~= "") and (" <span style='color:#9a93b0; font-weight:normal;'>&#183; " .. esc(f.shape) .. "</span>") or ""), S.num_html("foe", "%+.1f%%") ..
      (exact and string.format("%.1f%%", hpct) or ""), 10))
    S.foe:setValue(hpct, 100, S.bar_right())
  else
    S.foeWho, S.fx.foe = nil, nil
    S.foeName:echo("<span style='color:#6a6478; font-size:10pt;'>no foe</span>")
    S.foe:setValue(0, 100, S.bar_right())
    S.draw_ghosts()
  end
  S.draw_enrage()
end

-- the chips: drawn in their row, and what the foe gauge shows when that row has no room
function S.chips_text() local c = S.draw_chips() ; return c and two_sided("", c, 9) or "" end

-- the foe gauge's right end, which empties as the foe is hurt: the fight's XP, and the chips
-- when they have no row of their own
function S.bar_right()
  local fxp = type(N.killfx) == "table" and N.killfx.fight_html and N.killfx.fight_html() or ""
  local c = S.draw_chips()
  local right = fxp .. ((c and fxp ~= "") and "&nbsp;&nbsp;" or "") .. (c or "")
  return right ~= "" and two_sided("", right, 9) or ""
end

-- one thin bar at the foe gauge's foot, a segment per running timer in its colour, each as long
-- as its seconds left; the one with the least left in front
S.BAR_H = 4
function S.draw_enrage()
  if S.enrBar then vis(S.enrBar, false) end      -- the single bar of an older copy
  S.tmBars = S.tmBars or {}
  local live = {}
  local bars = (N.timer_bars and S.foeAt and S.box) and N.timer_bars() or {}
  local x, y, w, h = S.foeAt and S.foeAt[1], S.foeAt and S.foeAt[2], S.foeAt and S.foeAt[3], S.foeAt and S.foeAt[4]
  for _, b in ipairs(bars) do
    local l = S.tmBars[b.key]
    if not l then
      l = Geyser.Label:new({ name = "NannyStripTimer_" .. b.key, x = 0, y = 0, width = 10, height = S.BAR_H }, S.box)
      l:setStyleSheet("background-color: " .. b.col .. "; border-radius: 1px;")
      S.tmBars[b.key] = l
    end
    place(l, x, y + h - S.BAR_H, math.max(1, math.floor(w * b.frac)), S.BAR_H)
    l:show()
    pcall(function() l:raise() end)
    live[b.key] = true
  end
  for k, l in pairs(S.tmBars) do if not live[k] then vis(l, false) end end
  -- a kill's burst stays in front of them
  if type(N.killfx) == "table" and N.killfx.on_top then N.killfx.on_top() end
end

-- draw every part from the data the main file keeps
function S.draw()
  if S.wimpy_mark then S.wimpy_mark() end
  if S.style ~= "strip" or not S.box then return end
  local st, vt = N.st or {}, N.vt or {}
  -- the body gauges take what the name leaves, so a name arriving lays the row out again
  if st.name ~= S.fitName and S.wh then S.fitName = st.name ; S.fit(S.wh[1], S.wh[2]) end
  if st.name then
    local guild = N.guild_label and N.guild_label()
    S.name:echo(string.format("<b style='font-size:11pt;'>%s</b> <span style='color:#9a93b0; font-size:9pt;'>"
      .. "&#183; L%s%s</span>", esc(st.name), esc(st.level or "?"),
      guild and (" &#183; " .. esc(guild)) or ""))
  else
    S.name:echo("")
  end
  N.tip(S.name, S.name_tip())
  S.draw_hp()
  S.draw_session()
  local xp = N.xpProg
  if xp then
    local over = xp.over and true or false
    if over ~= S.xpOver then
      S.xpOver = over
      thin_style(S.xp, over and "#c09030" or "#6a4fb0", "#241a3a")
    end
    S.xp:setValue(math.min(math.max(xp.cur, 0), xp.need), math.max(xp.need, 1), "")
    tip(S.xp, string.format("%s %s / %s", xp.unit or "XP", commas(xp.cur + (xp.shown or 0)),
      commas(xp.need + (xp.shown or 0))))
  else
    S.xp:setValue(0, 1, "")
    tip(S.xp, st.exp and ("XP " .. commas(st.exp)) or "XP")
  end
  local gc, gm, gt = S.guild_progress()
  if (gc ~= nil) ~= (S.hasG or false) and S.wh then S.fit(S.wh[1], S.wh[2]) end
  if gc then S.gxp:setValue(math.max(gc, 0), math.max(gm, 1), "") ; tip(S.gxp, gt) end
  if S.has_mid() ~= (S.midShown or false) and S.wh then
    S.midShown = S.has_mid()
    S.fit(S.wh[1], S.wh[2])
  end
  local midHtml = S.guild_html()
  S.fit_lines(midHtml)
  local need = S.mid_need(midHtml)
  if S.mid_step(need) ~= (S.midNeed and S.mid_step(S.midNeed)) and S.wh then
    S.midNeed = need
    S.fit(S.wh[1], S.wh[2])
  end
  S.mid:echo(midHtml)
  S.alert_update()
  S.draw_harvest()
  S.draw_combat()
  S.draw_foe()
  for i, b in ipairs(N.BODY) do
    local cur = tonumber(vt[b[1]])
    local g, short = S.bodyG[i], b[2]
    if not cur then g:setValue(0, 1, short)
    else
      g:setValue(math.max(0, math.min(cur, 100)), 100, short .. " " .. cur)   -- the % on hover: the boxes are small
      tip(g, b[2] .. " " .. cur .. "%")
    end
  end
end

-- ---- wimpy: where you flee, as a tick on the HP gauge ----
-- The game does not send it, so it is read off what 'wimpy', 'score' and 'toggle' print.
-- Kept per character: "fifth" (plain on: a fifth of max HP), a number of HP, or false (brave).
local function wimpy_file() return getMudletHomeDir() .. "/nanny_wimpy.lua" end
if not S.wimpy then
  S.wimpy = {}
  if type(table.load) == "function" then pcall(table.load, wimpy_file(), S.wimpy) end
end

local function who() return tostring((N.st or {}).name or "?"):lower() end

function S.set_wimpy(v)
  S.wimpy[who()] = v
  if type(table.save) == "function" then pcall(table.save, wimpy_file(), S.wimpy) end
  S.wimpy_mark()
end

-- the line 'wimpy' prints: plain on shows max/5, so that figure is taken for a fifth
function S.wimpy_line(hp, max)
  hp, max = tonumber(hp), tonumber(max)
  if not hp then return end
  S.set_wimpy((max and hp == math.floor(max / 5)) and "fifth" or hp)
end

-- the HP at which you flee, or nil
function S.wimpy_hp()
  local v, max = S.wimpy[who()], tonumber((N.vt or {}).maxhp)
  if v == "fifth" then return max and math.floor(max / 5) end
  return tonumber(v)
end

local function tick(g, key)
  S.ticks = S.ticks or {}
  if not S.ticks[key] and g then
    S.ticks[key] = Geyser.Label:new({ name = "NannyWimpy" .. key, x = 0, y = 0, width = 2, height = "100%" }, g)
    S.ticks[key]:setStyleSheet("background-color: #ffd040;")
  end
  return S.ticks[key]
end

-- the tick on whichever HP gauge shows: placed as a share of the gauge, so it follows any resize
function S.wimpy_mark()
  local hp, max = S.wimpy_hp(), tonumber((N.vt or {}).maxhp)
  local on = hp and max and max > 0 and hp > 0 and not N.bp
  for key, g in pairs({ classic = N.hp, strip = S.hp }) do
    local shown = on and (key == S.style) and g
    local t = shown and tick(g, key) or (S.ticks or {})[key]
    if t then
      if shown then
        local pct = math.max(0, math.min(hp / max, 1)) * 100
        pcall(function() t:move(string.format("%.2f%%", pct), 0) ; t:show() ; t:raise() end)
        N.tip(t, "wimpy: you flee below " .. hp .. " HP")
      else
        vis(t, false)
      end
    end
  end
end

N.WIMPY_LINES = {
  { "Wimpy mode \\((\\d+) / (\\d+) hp\\)\\.", function(m) S.wimpy_line(m[2], m[3]) end },
  { "Brave mode\\.", function() S.set_wimpy(false) end },
  { "\\| Wimpy mode \\[(on|\\d+)\\]", function(m) S.set_wimpy(m[2] == "on" and "fifth" or tonumber(m[2])) end },
  { "Wimpy mode : (\\d+) hp", function(m)
      local n = tonumber(m[2])
      if n == 0 then S.set_wimpy(false) else S.wimpy_line(n, (N.vt or {}).maxhp) end
    end },
}

-- show the chosen style in the vitals pane and size the pane for it
function S.apply()
  local c = N.comps and N.comps.vitals
  if not c then return end
  local strip = S.style == "strip" and S.build()
  for _, g in ipairs({ N.foe, N.hp }) do vis(g, not strip) end
  vis(N.sp, not strip and not N.bloodMode)
  vis(S.box, strip)
  if strip then
    S.midShown = S.has_mid()
    c.hint_h, c.fit = S.height(), S.fit
  else
    c.hint_h, c.fit = 2 * (N.BAR or 28), nil
  end
  if N.relayout then N.relayout() end
  -- the banner is thin while this strip has the rose
  if type(N.banner) == "table" and N.banner.relayout then N.banner.relayout() end
  S.draw()
end

S.CARD_NAMES = { guild = "guild card", foe = "foe card", rose = "compass rose" }

-- a card on or off, kept, and the strip laid out again
function S.set_card(card, on)
  if card == "rose" then
    S.rose = on
    local fh = io.open(rose_file(), "w")
    if fh then fh:write(on and "on" or "off") ; fh:close() end
  else
    S.cards[card] = on
    if type(table.save) == "function" then pcall(table.save, cards_file(), S.cards) end
  end
  S.midShown = S.has_mid()
  if S.wh then S.fit(S.wh[1], S.wh[2]) end
  if card == "rose" then
    if gmcp and gmcp.Room and gmcp.Room.Info then S.room(gmcp.Room.Info) end
    if type(N.banner) == "table" and N.banner.relayout then N.banner.relayout() end
  end
  S.draw()
end

function S.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if rest == "" then
    local parts = {}
    for _, c in ipairs({ "guild", "foe", "rose" }) do parts[#parts + 1] = c .. " " .. (S.card_on(c) and "on" or "off") end
    say("vitals style: " .. S.style .. "; " .. table.concat(parts, ", ") .. ". 'nanny vitals "
      .. table.concat(S.STYLES, "|") .. "' to switch, 'nanny vitals guild|foe|rose on|off' for the strip's cards.")
    return
  end
  local card, r = rest:match("^(%a+)%s*(%a*)$")
  if S.CARD_NAMES[card] then
    if r ~= "on" and r ~= "off" then say("'nanny vitals " .. card .. " on' or 'off'.") return end
    S.set_card(card, r == "on")
    say("the strip's " .. S.CARD_NAMES[card] .. " is " .. r .. (S.style ~= "strip" and "; it shows in the strip style ('nanny vitals strip')." or "."))
    return
  end
  local known
  for _, s in ipairs(S.STYLES) do if s == rest then known = true end end
  if not known then say("no vitals style '" .. rest .. "'; there are " .. table.concat(S.STYLES, ", ") .. ".") return end
  S.style = rest
  local fh = io.open(style_file(), "w")
  if fh then fh:write(rest) ; fh:close() end
  S.apply()
  say("vitals style: " .. rest .. (rest == "strip" and ". Drag the bar above it if it looks squeezed." or "."))
end

N.verbs = N.verbs or {}
N.verbs.vitals = S.cmd

if S.handler then killAnonymousEventHandler(S.handler) end
S.handler = registerAnonymousEventHandler("gmcp.Room.Info", function()
  S.room(gmcp.Room and gmcp.Room.Info)
end)

for _, id in ipairs(S.wimpyTrigs or {}) do killTrigger(id) end
S.wimpyTrigs = {}
for i, t in ipairs(N.WIMPY_LINES) do
  local f = t[2]
  S.wimpyTrigs[i] = tempRegexTrigger(t[1], function() f(matches) end)
end

if S.box then S.restyle() end
S.apply()
if type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info then S.room(gmcp.Room.Info) end
