-- NannyBasics: NannyMUD's GMCP for players. Vitals and foe gauges, a tabbed channel pane,
-- and a GMCP log, arranged by a small region layout manager: left and right panes run the
-- full height, top and bottom span only the text column, and the text sits in the middle.
-- Move a component between regions with 'nanny place <what> <where>'.
--
-- The panes are plain containers the manager positions absolutely, so -- unlike the map --
-- nothing is bound to a singleton widget; a component can be moved and the pane remade freely.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.VERSION = "0.15.0"
N.gone = nil                                -- set once uninstalled (leave.lua)

-- Development only: a source file on disk wins over the copy built into the package. Off
-- unless the profile has nanny_src.txt naming it ('nanny src <path>' writes that file).
local function src_file() return getMudletHomeDir() .. "/nanny_src.txt" end
if not N.SRC then
  local fh = type(getMudletHomeDir) == "function" and io.open(src_file(), "r")
  N.SRC = fh and (fh:read("*l") or ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
  if fh then fh:close() end
end

function N.load_file()
  local fh = io.open(N.SRC, "r")
  if not fh then return false, "no file at " .. N.SRC end
  fh:close()
  N.fromFile = true
  local ok, err = pcall(dofile, N.SRC)
  N.fromFile = nil
  return ok, err
end

if not N.fromFile then
  local ok, err = N.load_file()
  if ok then return end
  if err and not tostring(err):find("^no file") then
    cecho("\n<red>[nanny]: " .. tostring(err) .. "; using the built-in copy.\n<reset>")
  end
end

-- The border coordinator (border.lua) is shared with the mapper, vendored identically. The
-- shipped package has it prepended into this script; in development N.SRC points at the file
-- on disk, so re-source the sibling border.lua to pick up edits on 'nanny reload'.
if N.SRC and N.SRC ~= "" then
  local dir = N.SRC:match("^(.*)[/\\][^/\\]+$")
  if dir then pcall(dofile, dir .. "/border.lua") end
end

N.WANT = { "Char 1", "Comm.Channel 1", "External.Discord 1", "Group 1", "Party 1", "Guild 1", "Nanny.Time 1" }
-- Room.Info is the mapper's, listed so the log shows it. Char.Status rides the "Char"
-- subscription; the party and the guild packages need their own top-level lines above. Every
-- guild package is logged; only those in N.GUILD_PANES get the guild pane, which is built for them.
N.EVENTS = { "Char.Vitals", "Char.Foe", "Comm.Channel.Text",
             "External.Discord.Info", "External.Discord.Status", "Room.Info", "Nanny.Time",
             "Char.Status", "Group.Info", "Party.Info", "Guild.Strigoi", "Guild.Alchemy", "Guild.Druid",
             "Guild.Vampire", "Guild.Druid.Owl", "Guild.Simyarin", "Guild.Cthulhu", "Guild.Vikings", "Guild.Khorne", "Guild.Dark", "Guild.Ones" }
-- guilds shown on the vitals strip only, with no pane: the last message of each
N.STRIP_GUILDS = { Simyarin = true, Cthulhu = true, Ones = true }
-- a superguild, held beside a guild: never taken for the guild itself
N.SUPERGUILDS = { Ones = true }
-- the character's guild as the game names it, else from its own package
function N.guild_label()
  if N.st and N.st.guild then return tostring(N.st.guild) end
  if N.guildName then return N.guildName end
  for k in pairs(N.stripG or {}) do if not N.SUPERGUILDS[k] then return k end end
  return nil
end
N.stripG = N.stripG or {}
N.GUILD_PANES = { Strigoi = true, Druid = true, Alchemy = true, Vampire = true, Vikings = true, Khorne = true, Dark = true }
-- a header, the guild points gauge and so many lines of text
N.GP_GUILDS = { Khorne = 6 }
N.seen = N.seen or {}

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end

-- The decoded message: gmcp.Char.Vitals for "Char.Vitals".
local function at(path)
  local t = gmcp
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return nil end
    t = t[part]
  end
  return t
end

local function json(v)
  if type(v) ~= "table" then return tostring(v) end
  local ok, s = pcall(yajl.to_string, v)
  return ok and s or "(not encodable)"
end


-- ================= the shared layout ============================================
-- Components are plain containers positioned by the shared border coordinator (border.lua).
-- Each sits in a named cell of its layout tree; the coordinator reserves the panel border,
-- stacks the cell's components and draws the drag bars. Placement and sizes persist there, so
-- there is no settings file of our own.

N.BAR = 28                                  -- a gauge row's height
N.SIDE_W = 0.45                             -- panel width a side component suggests (fraction of window)
N.comps = N.comps or {}                     -- name -> { box, hint_h }
-- default cells: the score card and party in the left column, chat in the wider right column,
-- vitals on the bottom (the log joins the left column when shown). The coordinator's saved
-- placement overrides these, and 'nanny reset' restores them.
-- always the literal (not `or`): N survives a reload, and this is only a default seed now -- real
-- placement lives in the coordinator -- so a default tweak must take effect on the next reload.
N.place = { vitals = "bottom", channels = "c2", log = "c1", status = "c1", cooldowns = "c1", party = "c1", guild = "c2" }
N.order = { "vitals", "guild", "channels", "status", "cooldowns", "party", "log" }  -- stacking order within a cell

-- register a component once; opts.build(box) makes its widgets as children of box, and the
-- optional opts.fit(w, h) lays them out in absolute px after every resize (a negative Geyser
-- height anchors the bottom edge that far UP from the parent's bottom, leaving a dead strip, so
-- "fill below a header" must be computed). On a reload the box is kept (rebuilding Geyser widgets
-- mid-session collides), but hint_h and fit are refreshed so changed defaults take effect.
local function component(nm, opts)
  if N.comps[nm] then
    N.comps[nm].hint_h, N.comps[nm].fit = opts.hint_h, opts.fit
    -- a component that can add what an older version lacked does so on the reload
    if opts.refresh then pcall(opts.refresh, N.comps[nm].box) end
    return N.comps[nm]
  end
  local box = Geyser.Container:new({ name = "NB_" .. nm, x = 0, y = 0, width = 100, height = 100 })
  local c = { box = box, hint_h = opts.hint_h, fit = opts.fit }
  opts.build(box)
  N.comps[nm] = c
  return c
end

-- Lay rows { widget, height, step } top-down in a box of height h; `fill` takes what is left.
-- A row that would cross the bottom is hidden: Geyser does not clip a child to its container, so a
-- squeezed pane would otherwise spill over the splitter below it and block the drag.
local function fit_rows(h, rows, fill)
  local y = 0
  for _, r in ipairs(rows) do
    local w, rh = r[1], r[2]
    if y + rh <= h then pcall(function() w:show() ; w:move(0, y) ; w:resize("100%", rh) end)
    else pcall(function() w:hide() end) end
    y = y + (r[3] or rh)
  end
  if not fill then return end
  if y < h then pcall(function() fill:show() ; fill:move(0, y) ; fill:resize("100%", h - y) end)
  else pcall(function() fill:hide() end) end
end

-- a component's panel-thickness suggestion and its fixed stack size (nil = flex), from the
-- orientation of the cell it is in: side cells stack vertically (a fixed height if it has one),
-- top/bottom cells stack horizontally (flex width).
local function slot_spec(nm, cell)
  local c = N.comps[nm]
  local edge = type(MudletBorders) == "table" and MudletBorders.edge_of(cell)
  if edge == "left" or edge == "right" then return N.SIDE_W, c.hint_h end
  return (c.hint_h or N.BAR * 2), nil
end

-- the title strip each pane is dragged by; vitals is a plain bar along the bottom
N.TITLE = { channels = "Chat", status = "Score", party = "Party", log = "GMCP log", cooldowns = "Cooldowns" }

-- closed until opened from a pane's right-click menu, for a player who never had them: the strip
-- shows the same; a layout that already placed them keeps them
N.SHUT = { status = true, guild = true }

-- a pane's right-click items ahead of the layout's own
function N.pane_menu(nm)
  local items = {}
  if nm == "party" then
    items[1] = { "Party alerts…", function() if N.settings then N.settings.open("party") end end }
  end
  items[#items + 1] = { "Settings…", function() if N.settings then N.settings.open() end end }
  return items
end

-- Register every component as a slot in its cell. channels and party are always shown, status unless closed;
-- the GMCP log toggles, and the guild pane waits for its guild's first message. Sizes come from
-- the cell the pane is in NOW (it may have been dragged to another edge); the coordinator stacks
-- each cell and calls the cb back with a rect.
function N.relayout()
  if type(MudletBorders) ~= "table" or N.gone then return end
  for i, nm in ipairs(N.order) do
    local c = N.comps[nm]
    if c then
      if (nm == "log" and not N.logOn) or (nm == "guild" and not N.guildName)
         or (nm == "cooldowns" and not N.cd_wanted()) then
        pcall(function() c.box:hide() end)
        MudletBorders.park("nanny:" .. nm)
      else
        local id = "nanny:" .. nm
        -- the guild pane's height depends on which guild it is drawing
        if nm == "guild" and N.guild_card_h then c.hint_h = N.guild_card_h() end
        if nm == "cooldowns" then c.hint_h = N.cd_card_h() end
        local cross, hint = slot_spec(nm, MudletBorders.where(id) or
          MudletBorders.parked_cell(id) or N.place[nm])
        MudletBorders.slot("nanny:" .. nm, {
          cell = N.place[nm], cross = cross, hint = hint, order = 10 + i, menu = N.pane_menu(nm),
          shut = N.SHUT[nm],
          title = (nm == "guild" and N.guildName) or N.TITLE[nm],
          cb = function(x, y, w, h)
            pcall(function() c.box:show() ; c.box:move(x, y) ; c.box:resize(w, h) end)
            if c.fit then pcall(c.fit, w, h) end
            if nm == "channels" then N.chat_wrap() end
          end,
          on_hide = function() pcall(function() c.box:hide() end) end,
        })
      end
    end
  end
  -- chat tabs with a pane of their own: start beside the chat pane, go back into it when
  -- dropped onto it or from their strip's right-click menu
  local chatCell = MudletBorders.where("nanny:channels") or N.place.channels
  local names = {}
  for name, t in pairs(N.tabs or {}) do if N.split[name] and t.pane then names[#names + 1] = name end end
  table.sort(names)
  for k, name in ipairs(names) do
    local t = N.tabs[name]
    local edge = MudletBorders.edge_of(MudletBorders.where(N.split_id(name)) or chatCell)
    MudletBorders.slot(N.split_id(name), {
      cell = chatCell, order = 30 + k, title = name,
      cross = (edge == "left" or edge == "right") and N.SIDE_W or N.BAR * 2,
      cb = function(x, y, w, h)
        pcall(function() t.pane:show() ; t.pane:move(x, y) ; t.pane:resize(w, h) end)
        N.split_fit(t, w, h)
        N.chat_wrap()
      end,
      menu = { { "Back into Chat", function() N.chat_join(name) end } },
      on_drop = function(mx, my)
        if N.over_chat(mx, my) then N.chat_join(name) ; return true end
      end,
    })
  end
end

-- a pane by the name on its strip or its own: chat, score, the guild's name, ...
function N.comp_named(word)
  word = tostring(word or ""):lower()
  for nm in pairs(N.comps) do
    local t = (nm == "guild" and N.guildName) or N.TITLE[nm]
    if word == nm or (t and word == t:lower()) then return nm end
  end
end

-- 'nanny hide <pane>' / 'nanny show <pane>': the same as the X on its strip and the right-click menu
function N.show_comp(word, on)
  local nm = N.comp_named(word)
  if not nm then say("no pane '" .. tostring(word) .. "'. Try vitals, chat, score, cooldowns, party, guild or log.") return end
  if type(MudletBorders) ~= "table" or not MudletBorders.close then say("this layout cannot hide panes.") return end
  if on then
    if nm == "log" then N.logOn = true end
    MudletBorders.open("nanny:" .. nm)
  else
    MudletBorders.close("nanny:" .. nm)
  end
  N.relayout()
  say(nm .. (on and " shown" or " hidden; 'nanny show " .. word .. "' or a right-click on any strip brings it back"))
end

function N.place_comp(word, cell)
  local nm = N.comp_named(word)
  if not nm then
    say("no pane '" .. tostring(word) .. "'. Try vitals, chat, score, cooldowns, party, guild or log.") return
  end
  if type(MudletBorders) ~= "table" or not MudletBorders.edge_of(cell) then
    say("place it in which cell? " .. table.concat(type(MudletBorders) == "table" and MudletBorders.cells() or {}, ", ")) return
  end
  if nm == "log" and not N.logOn then N.logOn = true end   -- placing the log shows it
  MudletBorders.move("nanny:" .. nm, cell)
  N.relayout()
  say(nm .. " -> " .. cell)
end

-- ================= vitals: HP, SP and the foe =====================================

N.PULSE_AT = 0.4
N.HP_BASE, N.HP_PEAK = { 176, 48, 48 }, { 255, 190, 170 }

local function gauge_style(g, front, back)
  g.front:setStyleSheet("background-color: " .. front .. "; border-radius: 3px;")
  g.back:setStyleSheet("background-color: " .. back .. "; border-radius: 3px;")
  g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 8px; font-weight: bold;")
end
N.gauge_style = gauge_style

-- a colour t of the way from a to b, both #rrggbb
local function hex_mix(a, b, t)
  local function c(h, i) return tonumber(h:sub(i, i + 1), 16) or 0 end
  local out = "#"
  for i = 2, 6, 2 do out = out .. string.format("%02x", math.floor(c(a, i) + (c(b, i) - c(a, i)) * t + 0.5)) end
  return out
end

-- the vitals in the style chosen (strip.lua), drawn again after any of their data changes
local function restyle() if type(N.strip) == "table" and N.strip.draw then pcall(N.strip.draw) end end

local function build_vitals(box)
  N.foe = Geyser.Gauge:new({ name = "NannyFoe", x = 0, y = 0, width = "100%", height = "48%" }, box)
  N.hp = Geyser.Gauge:new({ name = "NannyHP", x = 0, y = "50%", width = "49%", height = "48%" }, box)
  N.sp = Geyser.Gauge:new({ name = "NannySP", x = "51%", y = "50%", width = "49%", height = "48%" }, box)
  gauge_style(N.foe, "#b07a20", "#3a2a0c")
  gauge_style(N.hp, "#b03030", "#3a1414")
  gauge_style(N.sp, "#3050b0", "#141c3a")
  N.foe_show(nil)
end

local function gauge(g, cur, max, label)
  cur, max = tonumber(cur), tonumber(max)
  if not cur then return end
  if not max or max == 0 then max = cur end
  g:setValue(math.max(cur, 0), math.max(max, 1), label .. " " .. cur .. "/" .. max)
end

local function hp_colour(c)
  if not N.hp then return end
  local css = string.format("background-color: rgb(%d,%d,%d); border-radius: 3px;", c[1], c[2], c[3])
  N.hp.front:setStyleSheet(css)
  local s = type(N.strip) == "table" and N.strip.hp
  if s then s.front:setStyleSheet(css) end
end

-- Below PULSE_AT of max HP the bar pulses, faster and brighter the lower it is.
function N.pulse()
  local f = N.hpFrac
  if not f or f >= N.PULSE_AT then
    if N.pulseTimer then killTimer(N.pulseTimer) ; N.pulseTimer = nil end
    hp_colour(N.HP_BASE)
    return
  end
  local k = 1 - math.max(f, 0) / N.PULSE_AT
  local hz, amp = 0.8 + 2.2 * k, 0.35 + 0.65 * k
  local s = amp * (0.5 + 0.5 * math.sin(2 * math.pi * hz * getEpoch()))
  local c = {}
  for i = 1, 3 do c[i] = math.floor(N.HP_BASE[i] + (N.HP_PEAK[i] - N.HP_BASE[i]) * s + 0.5) end
  hp_colour(c)
end

local function hp_pulse(cur, max)
  cur, max = tonumber(cur), tonumber(max)
  if cur and max and max > 0 then N.hpFrac = cur / max end
  if N.hpFrac and N.hpFrac < N.PULSE_AT and not N.pulseTimer then
    N.pulseTimer = tempTimer(0.05, N.pulse, true)
  end
  N.pulse()
end

-- A vampire is sent no Char.Vitals: its blood takes the HP gauge at full width, SP hidden.
local function blood_mode(on)
  if not N.hp or N.bloodMode == on then return end
  N.bloodMode = on
  pcall(function()
    if on then N.sp:hide() ; N.hp:resize("100%", "48%")
    else N.hp:resize("49%", "48%") ; N.sp:show() end
  end)
end

function N.vitals(v)
  if type(v) ~= "table" or not N.hp then return end
  blood_mode(false)
  gauge(N.hp, v.hp, v.maxhp, "HP")
  gauge(N.sp, v.sp, v.maxsp, "SP")
  hp_pulse(v.hp, v.maxhp)
  N.body_show(v)
  N.bp = nil
  restyle()
end

function N.blood(bp, maxbp)
  if not N.hp or not tonumber(bp) then return end
  blood_mode(true)
  gauge(N.hp, bp, maxbp, "BP")
  N.bp = { bp, maxbp }
  hp_pulse(bp, maxbp)
  restyle()
end

N.SHAPE = {
  ["undamaged"] = 95, ["superior"] = 85, ["very good"] = 75, ["good"] = 65, ["fair"] = 55,
  ["fairly poor"] = 45, ["poor"] = 35, ["weak"] = 25, ["very weak"] = 15, ["deplorable"] = 5,
}

-- the foe's health in percent: the game's own figure, or one guessed from its shape
function N.foe_health(v)
  if type(v) ~= "table" then return nil end
  local h = tonumber(v.health)
  if h then return math.max(0, math.min(h, 100)), true end
  local e = N.foehp and N.foehp.pct(v)
  if e then return e, false end
  return N.SHAPE[tostring(v.shape or ""):lower()] or 50, false
end

function N.foe_show(v)
  if not N.foe then return end
  local name, shape = type(v) == "table" and v.name, type(v) == "table" and v.shape
  N.foeV = (name and name ~= "") and v or nil
  if N.timer_foe then N.timer_foe(N.foeV and N.foeV.name) end
  local fxp = type(N.killfx) == "table" and N.killfx.fight_html and N.killfx.fight_html(true) or ""
  if not N.foeV then N.foe:setValue(0, 100, "no foe" .. (fxp ~= "" and (" &#183; " .. fxp) or "")) ; restyle() ; return end
  local h, exact = N.foe_health(v)
  N.foe:setValue(h, 100, tostring(name) .. ": " .. tostring(shape or "?") ..
                 (exact and string.format(" (%.0f%%)", h) or "") .. (fxp ~= "" and (" &#183; " .. fxp) or ""))
  restyle()
end

-- ================= channels =======================================================

N.CHAT_FONT = 10

N.PALETTE = { { 120, 200, 255 }, { 255, 180, 90 }, { 150, 230, 140 }, { 230, 140, 230 },
              { 255, 230, 120 }, { 140, 220, 220 }, { 255, 140, 140 }, { 190, 170, 255 } }
local function chan_colour(name)
  local h = 0
  for i = 1, #name do h = (h * 31 + name:byte(i)) % 2147483647 end
  return N.PALETTE[h % #N.PALETTE + 1]
end
N.chan_colour = chan_colour

local function safe(name) return (name:gsub("[^%w]", "_")) end

-- the chat's look: the channels in a list on the left, messages grouped under who said them
N.SIDE_W, N.SIDE_ROW = 118, 24                -- the channel list's width and a row's height, px
N.GROUP_GAP = 300                             -- seconds after which the same speaker gets a new header
N.SIDE_STYLE = {
  idle   = "background-color: #0b0c0d; color: #949ba4;",
  active = "background-color: #202226; color: #ffffff;",
  unread = "background-color: #0b0c0d; color: #f2f3f5; font-weight: bold;",
}
N.DISCORD_BG = { 18, 19, 21 }

-- run at the first load and again after an update, which keeps the pane's box: each widget is
-- made only if this session does not have it yet (an older version may have lacked it)
local function build_channels(box)
  N.chatBox = box
  -- the tab bar of the old look, from before a reload
  if N.tabBar then pcall(function() N.tabBar:hide() end) ; N.tabBar = nil end
  if not N.sideBar then
    N.sideBar = Geyser.Label:new({ name = "NannyChatSide", x = 0, y = 0, width = N.SIDE_W, height = "100%" }, box)
    N.sideBar:setStyleSheet("background-color: #0b0c0d;")
  end
  if not N.dmHead then
    N.dmHead = Geyser.Label:new({ name = "NannyChatDmHead", x = 6, y = 0, width = N.SIDE_W - 12, height = N.SIDE_ROW }, N.sideBar)
    N.dmHead:setStyleSheet("background-color: #0b0c0d; color: #80848e; font-size: 8pt; font-weight: bold;")
    N.dmHead:echo("DIRECT MESSAGES")
    N.dmHead:hide()
  end
  if not N.chanHead then
    N.chanHead = Geyser.Label:new({ name = "NannyChatChanHead", x = 6, y = 0, width = N.SIDE_W - 12, height = N.SIDE_ROW }, N.sideBar)
    N.chanHead:setStyleSheet("background-color: #0b0c0d; color: #80848e; font-size: 8pt; font-weight: bold;")
    N.chanHead:hide()
  end
  N.chanHead:setClickCallback(function() N.chat_fold(not N.chatFold) end)
  N.tabs, N.tabOrder = N.tabs or {}, N.tabOrder or {}
  -- a tab from before the channel list has no name and its row is in the old bar: let it go,
  -- to be made again by its next message, as a restart would
  local kept = {}
  for k, t in pairs(N.tabs) do
    if not t.name then
      pcall(function() t.label:hide() end) ; pcall(function() t.con:hide() end)
      N.tabs[k] = nil
      if N.current == k then N.current = nil end
    end
  end
  for _, k in ipairs(N.tabOrder) do if N.tabs[k] then kept[#kept + 1] = k end end
  N.tabOrder = kept
  if not N.inputLine then N.input_build(box) end
end

-- a conversation with one player is a tab of its own, named "@Bob"
local function dm_of(name) return name:match("^@(.+)$") end

-- the channels folded away leave All and the conversations; kept in the profile directory
function N.fold_file() return getMudletHomeDir() .. "/nanny_chatfold.txt" end
if N.chatFold == nil then
  local fh = io.open(N.fold_file(), "r")
  N.chatFold = fh and fh:read("*l") == "on" or false
  if fh then fh:close() end
end

-- which tabs the bar or list shows, in order: All, the channels, then the conversations.
-- Folded, a channel shows only while it is selected or has messages you have not seen.
local function shown_tabs()
  local chans, dms, folded = {}, {}, 0
  for _, name in ipairs(N.tabOrder or {}) do
    local t = N.tabs[name]
    if t and not N.split[name] and not t.closed then
      if dm_of(name) then dms[#dms + 1] = t
      elseif name == "All" or not N.chatFold or t.unread or name == N.current then chans[#chans + 1] = t
      else folded = folded + 1 ; pcall(function() t.label:hide() end) end
    end
  end
  return chans, dms, folded
end

-- the channel list: All, the channels under a heading that folds them, the conversations
-- under theirs
function N.side_layout()
  if not N.chatBox then return end
  local y = 6
  local function row(t)
    pcall(function() t.label:move(6, y) ; t.label:resize(N.SIDE_W - 12, N.SIDE_ROW) ; t.label:show() end)
    y = y + N.SIDE_ROW + 2
  end
  local function head(lab)
    y = y + 6
    pcall(function()
      lab:setStyleSheet("background-color: #0b0c0d; color: #80848e; font-weight: bold; " .. N.ui_css() .. " font-size: 8pt;")
      lab:move(6, y) ; lab:show()
    end)
    y = y + N.SIDE_ROW
  end
  local chans, dms, folded = shown_tabs()
  local rest = #chans - ((N.tabs.All and not N.split.All) and 1 or 0) + folded
  for _, t in ipairs(chans) do
    if t.name == "All" then row(t) end
  end
  if rest > 0 then
    pcall(function() N.chanHead:echo((N.chatFold and "▸ CHANNELS" .. (folded > 0 and (" (" .. folded .. ")") or "")) or "▾ CHANNELS") end)
    head(N.chanHead)
  else
    pcall(function() N.chanHead:hide() end)
  end
  for _, t in ipairs(chans) do
    if t.name ~= "All" then row(t) end
  end
  if #dms > 0 then
    head(N.dmHead)
    for _, t in ipairs(dms) do row(t) end
  else
    pcall(function() N.dmHead:hide() end)
  end
end

-- a tab's label into the channel list
local function label_in(name)
  local t = N.tabs[name]
  if not t or t.closed then return end
  pcall(function() t.label:changeContainer(N.sideBar) ; t.label:show() end)
  N.side_layout()
end

function N.chat_fold(on)
  N.chatFold = on and true or false
  local fh = io.open(N.fold_file(), "w")
  if fh then fh:write(N.chatFold and "on" or "off", "\n") ; fh:close() end
  N.chat_relist()
end

function N.chat_relist() N.side_layout() end

local CHAT_KEEP = 500                  -- messages per tab kept to print again at a new width
local replay

-- channels with a pane of their own, kept in the profile directory, one name a line
local function split_file() return getMudletHomeDir() .. "/nanny_chatsplit.txt" end
if not N.split then
  N.split = {}
  local fh = io.open(split_file(), "r")
  if fh then
    for l in fh:lines() do if l ~= "" then N.split[l] = true end end
    fh:close()
  end
end

-- the chat's labels and box read in the system's own font, the messages in a monospace one;
-- 'nanny chat font <name>' picks another, kept in the profile directory
N.UI_FONT = ({ windows = "Segoe UI", mac = "Helvetica Neue" })[(getOS and getOS()) or ""] or "DejaVu Sans"
function N.chatfont_file() return getMudletHomeDir() .. "/nanny_chatfont.txt" end
if N.chatFontName == nil then
  local fh = io.open(N.chatfont_file(), "r")
  N.chatFontName = fh and fh:read("*l") or false
  if fh then fh:close() end
  if N.chatFontName == "" then N.chatFontName = false end
end
-- Mudlet sets console text in cells of one width, so the messages need a monospace font
N.MONO_FONTS = { "Cascadia Mono", "JetBrains Mono", "Consolas", "Menlo", "DejaVu Sans Mono" }
-- the installed families, whichever way round the table comes
function N.font_names()
  local ok, fonts = pcall(getAvailableFonts)
  local names = {}
  if ok and type(fonts) == "table" then
    for k, v in pairs(fonts) do
      local f = type(k) == "string" and k or v
      if type(f) == "string" then names[#names + 1] = f end
    end
  end
  return names
end
-- a family as it is installed, any case; or the ones whose name holds the first word
function N.font_find(name)
  local want, near = name:lower(), {}
  for _, f in ipairs(N.font_names()) do
    if f:lower() == want then return f end
    if f:lower():find(want:match("^%S+") or want, 1, true) then near[#near + 1] = f end
  end
  table.sort(near)
  return nil, near
end
-- the families to try, best first: yours, then the monospace ones
function N.font_wants()
  local l = {}
  if N.chatFontName then l[1] = N.chatFontName end
  for _, f in ipairs(N.MONO_FONTS) do l[#l + 1] = f end
  return l
end
-- the first a console takes: setFont refuses a family that is not installed (nil, err)
N.fontBad = N.fontBad or {}
function N.font_apply(t)
  for _, f in ipairs(N.font_wants()) do
    if t.font == f then N.fontUsed = f ; return end
    if not N.fontBad[f] then
      local ok, took = pcall(setFont, t.con.name, f)
      if ok and took then t.font, N.fontUsed = f, f ; return end
      N.fontBad[f] = true
    end
  end
end
function N.chat_font() return N.fontUsed end
function N.ui_css()
  return "font-family: '" .. N.UI_FONT .. "'; font-size: 10pt;"
end

-- each tab wraps at the width of the pane it is in: the chat pane, or its own
function N.chat_wrap()
  if not N.chatBox then return end
  local ok, fw = pcall(calcFontSize, N.CHAT_FONT, N.chat_font())
  if not ok or type(fw) ~= "number" then fw = calcFontSize(N.CHAT_FONT) end
  local cw = fw or 8
  local function cols_of(box)
    local ok, w = pcall(function() return box:get_width() end)
    w = (ok and type(w) == "number" and w > 0) and w or 360
    return math.max(20, math.floor((w - 20) / cw))
  end
  local changed = false
  local side = math.floor((N.SIDE_W + 8) / cw)
  for name, t in pairs(N.tabs or {}) do
    local cols = N.split[name] and cols_of(t.pane) or math.max(20, cols_of(N.chatBox) - side)
    pcall(function() t.con:setWrap(cols) end)
    if t.cols and t.cols ~= cols then changed = true end
    t.cols = cols
  end
  -- Mudlet never re-wraps printed text, so a new width prints the kept messages again,
  -- once the size has settled: a drag resizes many times
  if changed then
    if N.chatReplayT then pcall(killTimer, N.chatReplayT) end
    N.chatReplayT = tempTimer(0.5, function() N.chatReplayT = nil ; replay() end)
  end
  if N.web_refit then N.web_refit() end
end

-- each tab's console fills every pixel right of the channel list (see component() on
-- negative heights)
local function fit_channels(w, h)
  if not w and N.chatBox then
    local ok, bw = pcall(function() return N.chatBox:get_width() end)
    w = ok and type(bw) == "number" and bw or nil
  end
  pcall(function() N.sideBar:show() end)
  local bg = N.DISCORD_BG
  for _, t in pairs(N.tabs or {}) do
    pcall(function() t.con:setColor(bg[1], bg[2], bg[3], 255) end)
    N.font_apply(t)
  end
  N.chatW, N.chatH = w, h
  -- a tab you can write in leaves room under its messages for the input box
  for name, t in pairs(N.tabs or {}) do
    if not N.split[name] then
      local ih = t.cmd and N.INPUT_H or 0
      pcall(function()
        t.con:move(N.SIDE_W, 0) ; t.con:resize(math.max(1, (w or 400) - N.SIDE_W), math.max(1, h - ih))
      end)
    end
  end
  N.side_layout()
  N.input_place()
end
function N.refit()
  if N.chatH then fit_channels(nil, N.chatH) end
end

-- ---- the input box under the selected tab's messages ----
N.INPUT_H = 48                         -- the strip the box floats in, px
N.INPUT_NAME = "NannyChatInput"

-- the selected tab, when you can write in it from the chat pane
local function input_tab()
  local t = N.current and N.tabs and N.tabs[N.current]
  return t and t.cmd and not N.split[N.current] and t or nil
end

function N.input_hint(t)
  return "Message " .. (t.who and ("@" .. t.who) or ("#" .. t.name:gsub("^club_", ""))) ..
    "   <span style='color:#4e5058;'>&#183; or Alt+Enter on the main line</span>"
end

-- Alt+Enter: what is typed on the main line goes to the chat tab selected, by its command;
-- with the main line empty, what is in the chat box (the key fires there too)
function N.chat_from_main()
  local t = input_tab()
  if not t then
    say("select a channel or conversation in the chat to send there with Alt+Enter.")
    return
  end
  local ok, s = pcall(getCmdLine)
  if ok and s and s:find("%S") then return N.chat_send(t, s, "main") end
  ok, s = pcall(getCmdLine, N.INPUT_NAME)
  if ok and s and s:find("%S") then N.chat_send(t, s, N.INPUT_NAME) end
end

function N.input_build(box)
  N.inputBg = Geyser.Label:new({ name = "NannyChatInputBg", x = 0, y = 0, width = 10, height = 10 }, box)
  N.inputLine = Geyser.CommandLine:new({ name = N.INPUT_NAME, x = 0, y = 0, width = 10, height = 10 }, box)
  N.inputHint = Geyser.Label:new({ name = "NannyChatInputHint", x = 0, y = 0, width = 10, height = 10 }, box)
  pcall(enableClickthrough, "NannyChatInputHint")
  pcall(function() N.inputLine:setAction(function(text)
    local t = input_tab()
    if t then N.chat_send(t, text, N.INPUT_NAME) end
  end) end)
  -- the hint shows while the box is empty
  if N.inputHintT then pcall(killTimer, N.inputHintT) end
  N.inputHintT = tempTimer(0.25, function()
    if N.inputShown and N.inputHint then
      local ok, s = pcall(getCmdLine, N.INPUT_NAME)
      local empty = not ok or s == nil or s == ""
      if empty ~= N.inputHintOn then
        N.inputHintOn = empty
        pcall(function() if empty then N.inputHint:show() else N.inputHint:hide() end end)
      end
    end
    -- the boxes of tabs in panes of their own
    for name, t in pairs(N.tabs or {}) do
      local b = t.inBox
      if b and b.shown and N.split[name] then
        local ok, s = pcall(getCmdLine, b.name)
        local empty = not ok or s == nil or s == ""
        if empty ~= b.hintOn then
          b.hintOn = empty
          pcall(function() if empty then b.hint:show() else b.hint:hide() end end)
        end
      end
    end
  end, true)
end

-- the floating box in its strip: from x0 to w across, its top at y0
function N.box_draw(bgL, line, hint, x0, y0, w, text, hintOn)
  local bx, by, bw, bh = x0 + 12, y0 + 6, math.max(40, w - x0 - 24), N.INPUT_H - 16
  local bg, box, edge = "#121315", "#1d1e21", "#2a2c30"
  pcall(function()
    bgL:move(x0, y0) ; bgL:resize(w - x0, N.INPUT_H)
    bgL:setStyleSheet("background-color: " .. bg .. ";")
    bgL:show()
    line:move(bx, by) ; line:resize(bw, bh)
    line:setStyleSheet("QPlainTextEdit { background-color: " .. box .. "; color: #dbdee1; border: 1px solid " ..
      edge .. "; border-radius: 8px; padding: 4px 10px; " .. N.ui_css() .. " }")
    line:show()
    hint:move(bx + 14, by + 1) ; hint:resize(math.max(20, bw - 28), bh - 2)
    hint:setStyleSheet("background-color: transparent; color: #6d6f78; " .. N.ui_css())
    hint:echo(text)
    if hintOn ~= false then hint:show() end
  end)
end

function N.input_place()
  if not N.inputLine then return end
  local t, w, h = input_tab(), N.chatW, N.chatH
  N.inputShown = t ~= nil and w ~= nil and h ~= nil
  if not N.inputShown then
    pcall(function() N.inputBg:hide() ; N.inputLine:hide() ; N.inputHint:hide() end)
    return
  end
  N.box_draw(N.inputBg, N.inputLine, N.inputHint, N.SIDE_W, h - N.INPUT_H, w, N.input_hint(t), N.inputHintOn)
end

-- a tab's own input line, under its messages: what you type there goes out with the tab's
-- command in front, "tell bob" for a conversation, "AS" for the AS line
N.CHAT_CMD = { say = "say", shout = "shout", party = "party say" }
function N.chatcmd_file() return getMudletHomeDir() .. "/nanny_chatcmd.txt" end
if not N.chatCmd then
  N.chatCmd = {}                     -- channel -> command, or "off", set with 'nanny chat cmd'
  local fh = io.open(N.chatcmd_file(), "r")
  if fh then
    for l in fh:lines() do
      local ch, cmd = l:match("^(%S+)%s+(.+)$")
      if ch then N.chatCmd[ch] = cmd end
    end
    fh:close()
  end
end

-- a tab in a pane of its own has a box of its own under its messages
function N.split_box(t)
  if t.inBox then return t.inBox end
  local s = t.name:gsub("[^%w]", "_")
  local b = { name = "NannyChatInput_" .. s }
  b.bg = Geyser.Label:new({ name = "NChatInBg_" .. s, x = 0, y = 0, width = 10, height = 10 }, t.pane)
  b.line = Geyser.CommandLine:new({ name = b.name, x = 0, y = 0, width = 10, height = 10 }, t.pane)
  b.hint = Geyser.Label:new({ name = "NChatInHint_" .. s, x = 0, y = 0, width = 10, height = 10 }, t.pane)
  pcall(enableClickthrough, "NChatInHint_" .. s)
  pcall(function() b.line:setAction(function(text) N.chat_send(t, text, b.name) end) end)
  t.inBox = b
  return b
end

-- a split tab's console and box in its pane, w by h (the last size given when nil)
function N.split_fit(t, w, h)
  if w then t.paneW, t.paneH = w, h end
  local b = t.inBox
  if not N.split[t.name] or not t.pane then
    if b then b.shown = false ; pcall(function() b.bg:hide() ; b.line:hide() ; b.hint:hide() end) end
    return
  end
  w, h = t.paneW, t.paneH
  if not (w and h) then return end
  local ih = t.cmd and N.INPUT_H or 0
  pcall(function() t.con:move(0, 0) ; t.con:resize(w, math.max(1, h - ih)) end)
  if t.cmd then
    b = N.split_box(t)
    b.shown = true
    N.box_draw(b.bg, b.line, b.hint, 0, h - N.INPUT_H, w, N.input_hint(t), b.hintOn)
  elseif b then
    b.shown = false
    pcall(function() b.bg:hide() ; b.line:hide() ; b.hint:hide() end)
  end
end

function N.input_sync(t)
  -- an older version gave a split tab the console's own input line
  if t.inputOn then pcall(function() t.con:disableCommandLine() end) ; t.inputOn = false end
  N.split_fit(t)
end

function N.chat_send(t, text, line)
  text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" or not t.cmd then return end
  send(t.cmd .. " " .. text, false)
  if line == "main" then pcall(clearCmdLine) else pcall(clearCmdLine, line or t.con.name) end
  t.draft = nil
  -- the game sends nothing back for a tell through a line: what you told shows from here
  if t.who and t.via then
    N.channel({ channel = "tell", talker = (N.st and N.st.name) or "", echo = true,
      text = "You tell " .. t.who .. ": " .. text })
  end
end

function N.intro_text(t)
  if t.who then
    return "Your conversation with " .. t.who .. ". What you type in the box below is told to " ..
      t.who .. " and nobody else."
  end
  return "What you type in the box below goes out as '" .. t.cmd .. " <text>'."
end

local function input_intro(t)
  if not t.cmd then return end
  local w = t.con.name
  setBgColor(w, N.DISCORD_BG[1], N.DISCORD_BG[2], N.DISCORD_BG[3])
  setFgColor(w, 128, 132, 142)
  echo(w, N.intro_text(t) .. "\n")
  resetFormat(w)
end

-- the command a tab sends with: yours, a conversation's tell, the line's own tag ("[AS]")
local function tab_cmd(t, tag)
  if t.who then return (t.via or "tell") .. " " .. t.who:lower() end
  local set = N.chatCmd[t.name]
  if set then return set ~= "off" and set or nil end
  if N.CHAT_CMD[t.name] then return N.CHAT_CMD[t.name] end
  local listed = N.listed_cmd(t.name)
  if listed then return listed end
  t.tagCmd = (tag and tag:match("^%[(%w+)%]$")) or t.tagCmd
  return t.tagCmd
end

-- the input line shown once the tab knows its command, gone when it is taken away
function N.chat_input(t, tag)
  if t.name == "All" then return end
  local cmd = tab_cmd(t, tag)
  if cmd == t.cmd then return end
  local had = t.cmd ~= nil
  t.cmd = cmd
  if cmd and not had then input_intro(t) end
  N.input_sync(t)
  if had ~= (cmd ~= nil) then N.refit() else N.input_place() end
end

function N.chat_cmd_set(name, cmd)
  N.chatCmd[name] = cmd
  local fh = io.open(N.chatcmd_file(), "w")
  if fh then
    for ch, c in pairs(N.chatCmd) do fh:write(ch, " ", c, "\n") end
    fh:close()
  end
  local t = N.tabs and N.tabs[name]
  if t then N.chat_input(t) end
end

function N.tab(name)
  if N.tabs[name] then return N.tabs[name] end
  local t = { hist = {}, name = name, unreadN = 0 }
  t.label = Geyser.Label:new({ name = "NChatTab_" .. safe(name) }, N.sideBar)
  t.label:echo("<center>" .. name)
  -- a press selects on release unless the tab is pulled out; a right-click offers its own pane.
  -- A Mudlet with no release callback keeps the plain click.
  if pcall(function() t.label:setReleaseCallback(function(ev) N.tab_release(name, ev) end) end) then
    t.label:setClickCallback(function(ev) N.tab_press(name, ev) end)
  else
    t.label:setClickCallback(function() N.select(name) end)
  end
  t.con = Geyser.MiniConsole:new({ name = "NChatCon_" .. safe(name), x = N.SIDE_W, y = 0,
    width = 10, height = 10, autoWrap = false, scrollBar = true, fontSize = N.CHAT_FONT,
    color = "black" }, N.chatBox)
  N.tabs[name] = t
  N.tabOrder[#N.tabOrder + 1] = name
  t.who = dm_of(name)
  N.chat_input(t)
  pcall(function() t.con:setColor(N.DISCORD_BG[1], N.DISCORD_BG[2], N.DISCORD_BG[3], 255) end)
  label_in(name)
  local ok, bh = pcall(function() return N.chatBox:get_height() end)
  if ok and type(bh) == "number" then fit_channels(nil, bh) end
  N.chat_wrap()
  if N.current and N.current ~= name then t.con:hide() end
  if N.web_ensure then N.web_ensure(t) end
  N.tab_style(name)
  -- a channel given its own pane in an earlier session gets it back on its first message
  if N.split[name] then N.chat_split(name) end
  return t
end

function N.tab_style(name)
  local t = N.tabs[name]
  local k = (name == N.current) and "active" or (t.unread and "unread" or "idle")
  t.label:setStyleSheet(N.SIDE_STYLE[k] .. " border-radius: 4px; padding-left: 6px; " .. N.ui_css())
  local n = t.unread and (t.unreadN or 0) or 0
  local badge = n > 0 and ("&nbsp;<span style='background-color: #da373c; color: #ffffff;'>&nbsp;"
    .. (n > 99 and "99+" or n) .. "&nbsp;</span>") or ""
  local mark, shown = "#", name:gsub("^club_", "")
  if t.who then mark, shown = "@", t.who end
  t.label:echo("<span style='color: #80848e;'>" .. mark .. "</span>&nbsp;" .. shown .. badge)
end

function N.select(name)
  if N.split[name] then return end
  -- what you were typing stays with the tab you typed it in, never sent to the next one
  local was = input_tab()
  if was and name ~= N.current then
    local ok, s = pcall(getCmdLine, N.INPUT_NAME)
    was.draft = (ok and type(s) == "string" and s ~= "") and s or nil
  end
  N.current = name
  local now = input_tab()
  if now and now ~= was then
    pcall(printCmdLine, N.INPUT_NAME, now.draft or "")
    N.inputHintOn = not now.draft
    if not now.draft then pcall(clearCmdLine, N.INPUT_NAME) end
  end
  N.input_place()
  for n, t in pairs(N.tabs) do
    -- a tab in its own pane is always shown, whichever tab the chat pane has selected
    if not N.split[n] then
      if n == name then t.con:show() ; t.unread = false ; t.unreadN = 0 else t.con:hide() end
      N.tab_style(n)
    end
  end
  if N.web_select then N.web_select(name) end
  -- folded, the channel left goes back into the fold
  if N.chatFold then N.chat_relist() end
end

-- ---- a chat tab in a pane of its own ----
local function split_save()
  local names = {}
  for n in pairs(N.split) do names[#names + 1] = n end
  table.sort(names)
  local fh = io.open(split_file(), "w")
  if fh then fh:write(table.concat(names, "\n")) ; fh:close() end
end

function N.split_id(name) return "nanny:chat:" .. safe(name) end

local function label_out(name)
  local t = N.tabs[name]
  if not t then return end
  pcall(function() t.label:hide() end)
  N.side_layout()
end

-- is the pointer over the chat pane (to drop a tab back into it)?
function N.over_chat(mx, my)
  if not (N.chatBox and mx) then return false end
  local ok, inside = pcall(function()
    local x, y = N.chatBox:get_x(), N.chatBox:get_y()
    local w, h = N.chatBox:get_width(), N.chatBox:get_height()
    if type(x) ~= "number" or type(w) ~= "number" then return false end
    return mx >= x and mx < x + w and my >= y and my < y + h
  end)
  return ok and inside or false
end

-- Give a tab its own pane. `keepLabel` leaves its tab in the bar until the mouse is released:
-- Qt sends the release to the label that was pressed, and that release ends the drag.
function N.chat_split(name, keepLabel)
  local t = N.tabs[name]
  if not t or name == "All" then return false end
  N.split[name] = true
  split_save()
  if not t.pane then
    t.pane = Geyser.Container:new({ name = "NChatPane_" .. safe(name), x = 0, y = 0, width = 100, height = 100 })
  end
  pcall(function() t.con:changeContainer(t.pane) end)
  pcall(function() t.con:move(0, 0) ; t.con:resize("100%", "100%") ; t.con:show() end)
  N.input_sync(t)
  if not keepLabel then label_out(name) end
  if N.current == name then N.select("All") end
  N.relayout()
  return true
end

function N.chat_join(name)
  local t = N.tabs[name]
  if not N.split[name] then return false end
  N.split[name] = nil
  split_save()
  if type(MudletBorders) == "table" then MudletBorders.remove(N.split_id(name)) end
  if t then
    if t.pane then pcall(function() t.pane:hide() end) end
    pcall(function() t.con:changeContainer(N.chatBox) end)
    N.input_sync(t)
    label_in(name)
    local ok, bh = pcall(function() return N.chatBox:get_height() end)
    if ok and type(bh) == "number" then fit_channels(nil, bh) end
    N.select(name)
  end
  N.relayout()
  return true
end

-- the chat's look, kept in the profile directory; every tab printed again in it
-- every tab styled, placed and printed again: after a reload or a new font
function N.chat_redraw()
  if not N.chatBox then return end
  for _, name in ipairs(N.tabOrder or {}) do
    local t = N.tabs[name]
    if t then
      if not N.split[name] then label_in(name) end
      N.tab_style(name)
      N.split_fit(t)
    end
  end
  local ok, bh = pcall(function() return N.chatBox:get_height() end)
  if ok and type(bh) == "number" then fit_channels(nil, bh) end
  N.chat_wrap()
  replay()
end

-- a conversation opened by hand ('nanny chat tell Bob'), or again after it was closed
function N.dm_open(who)
  who = who:sub(1, 1):upper() .. who:sub(2):lower()
  local name = "@" .. who
  local t = N.tab(name)
  if t.closed then t.closed = nil ; label_in(name) end
  if N.split[name] then
    pcall(function() t.con:show() end)
  else
    N.select(name)
  end
  return t
end

-- a closed conversation leaves the list until the next tell to or from them
function N.dm_close(name)
  local t = N.tabs[name]
  if not t or not dm_of(name) then return false end
  if N.split[name] then N.chat_join(name) end
  t.closed = true
  label_out(name)
  pcall(function() t.con:hide() end)
  if N.current == name then N.select("All") end
  return true
end

function N.tab_press(name, ev)
  if type(ev) == "table" and ev.button == "RightButton" then
    if type(MudletBorders) == "table" and MudletBorders.popup and name ~= "All" then
      local items = { { "Own pane", function() N.chat_split(name) end } }
      if dm_of(name) then items[#items + 1] = { "Close", function() N.dm_close(name) end } end
      for _, it in ipairs(N.filter_tab_items and N.filter_tab_items(name) or {}) do items[#items + 1] = it end
      for _, it in ipairs(N.alerts and N.alerts.tab_items(name) or {}) do items[#items + 1] = it end
      MudletBorders.popup(items)
    end
    return
  end
  local mx, my = getMousePosition()
  N.tabDrag = { name = name, sx = mx, sy = my }
  if N.tabDragT then pcall(killTimer, N.tabDragT) end
  N.tabDragT = tempTimer(0.03, function() N.tab_drag_tick() end, true)
end

-- a tab moved this far while held is pulled out of the bar into a pane of its own
local PULL = 12
function N.tab_drag_tick()
  local d = N.tabDrag
  local mx, my = getMousePosition()
  if not d or d.torn or not mx or not d.sx then return end
  if math.abs(mx - d.sx) + math.abs(my - d.sy) < PULL or d.name == "All" then return end
  if N.tabDragT then pcall(killTimer, N.tabDragT) ; N.tabDragT = nil end
  if type(MudletBorders) ~= "table" or not MudletBorders.drag_pane then return end
  d.torn = N.chat_split(d.name, true)
  if d.torn then MudletBorders.drag_pane(N.split_id(d.name)) end
end

function N.tab_release(name, ev)
  if N.tabDragT then pcall(killTimer, N.tabDragT) ; N.tabDragT = nil end
  local d = N.tabDrag
  N.tabDrag = nil
  if type(ev) == "table" and ev.button == "RightButton" then return end
  if d and d.torn then
    MudletBorders.drag_end()
    label_out(d.name)
    return
  end
  N.select(name)
end

-- a chat line taken apart: its [tag], who (you, by your name), the verb, and what was said.
-- "Bob tells you: hi", "You whisper to Bob: hi", "[Adv] Bob: hi", "[Adv] Bob smiles."
N.SAY_VERBS = { says = true, whispers = true, shouts = true, tells = true, asks = true,
  exclaims = true, yells = true, sings = true, announces = true, mutters = true, screams = true,
  booms = true, hisses = true, growls = true, cries = true, chants = true, intones = true }
function N.chat_parts(ch, talker, text)
  local p = { tag = nil, name = "", verb = "", body = text, me = false, emote = false }
  local tag, rest = text:match("^(%b[])%s*(.*)$")
  if tag then p.tag, text = tag, rest end
  local pre, body = text:match("^(.-):%s+(.*)$")
  -- with nobody named, a colon splits only "<someone> <says>: ..."; "The pub of the hour is: ..."
  -- is the line's own announcement
  local who, said = (pre or ""):match("^(.-)%s+(%a+)$")
  local spoke = talker == "" and said and N.SAY_VERBS[said:lower()]
  -- a tell through a line: "[AS] Bob tells you: .."
  local tw, tv = (pre or ""):match("^(%a+)%s+(tells you)$")
  if not tw then tw, tv = (pre or ""):match("^(%a+)%s+(replies to you)$") end
  if tw and talker == "" then who, said, spoke = tw, tv, true end
  -- a line the game names nobody on, but a single name before the colon: "[Combat] Bob: hi"
  if not spoke and talker == "" and pre and pre:match("^%u[%a'%-]*$") then
    talker = pre
  end
  if pre and #pre <= 48 and not pre:find("[%[%]]") and (talker ~= "" or spoke or pre:sub(1, 4) == "You ") then
    p.body = body
    if pre == "You" or pre:sub(1, 4) == "You " then
      p.me, p.verb = true, pre:sub(5)
    elseif talker ~= "" and pre:sub(1, #talker):lower() == talker:lower() then
      p.name, p.verb = pre:sub(1, #talker), pre:sub(#talker + 1):gsub("^%s+", "")
    elseif spoke then
      p.name, p.verb = who, said
    else
      p.name = pre
    end
  elseif pre and talker == "" and not spoke then
    p.body = text
  else
    p.body, p.emote = text, true
    p.name = talker
    if text:sub(1, 4) == "You " then p.me = true end
  end
  local my = N.st and N.st.name
  if not p.me and my and p.name:lower() == my:lower() then p.me = true end
  if p.me then p.name = my or "You" end
  -- nobody speaks: the game's own notice on the line ("Experience points divided.")
  if p.name == "" then p.name, p.notice = p.tag and p.tag:sub(2, -2) or ch, true end
  return p
end

-- a message: a header with who, the verb and the time when the speaker or channel
-- changes or a while has passed, then what was said under it
local function put_discord(t, ch, talker, text, at, secs)
  local w = t.con.name
  local p = N.chat_parts(ch, talker, text)
  local key = p.name .. "|" .. p.verb .. "|" .. (p.tag or ch)
  secs = secs or os.time()
  -- text carries its own background: the console's colour, set on every piece
  local bg = N.DISCORD_BG
  setBgColor(w, bg[1], bg[2], bg[3])
  if key ~= t.lastKey or secs - (t.lastSecs or 0) > N.GROUP_GAP then
    if t.lastKey then echo(w, "\n") end
    local c = chan_colour(p.name)
    setFgColor(w, c[1], c[2], c[3]) ; echo(w, "● ")
    setBold(w, true) ; echo(w, p.name) ; setBold(w, false)
    setFgColor(w, 128, 132, 142)
    if p.me then echo(w, " (you)") end
    if p.verb ~= "" then echo(w, " " .. p.verb) end
    -- the channel, unless the header already is its name ("ND", not "ND [ND]")
    local tagName = p.tag and p.tag:sub(2, -2)
    if (t.name == "All" or p.tag) and tagName ~= p.name then
      local cc = chan_colour(ch)
      setFgColor(w, cc[1], cc[2], cc[3]) ; echo(w, "  " .. (p.tag or ("#" .. ch)))
    end
    setFgColor(w, 128, 132, 142) ; echo(w, "  " .. at .. "\n")
  end
  t.lastKey, t.lastSecs = key, secs
  local my = N.st and N.st.name
  local named = my and not p.me and (" " .. p.body:lower() .. " "):find("%f[%w]" .. my:lower() .. "%f[%W]")
  if named then
    setFgColor(w, 240, 178, 50) ; setBgColor(w, 64, 56, 38) ; echo(w, "▌ ")
  else
    echo(w, "  ")
  end
  local body = N.msg_echo and function() N.msg_echo(t, w, ch, talker, text, p.body) end or function() echo(w, p.body) end
  if p.emote then
    setItalics(w, true) ; setFgColor(w, 181, 186, 193) ; body() ; setItalics(w, false)
  else
    setFgColor(w, 219, 222, 225) ; body()
  end
  resetFormat(w)
  setBgColor(w, bg[1], bg[2], bg[3])
  echo(w, "\n")
  resetFormat(w)
end

local put = put_discord

-- every tab cleared and its kept messages printed again at the console's current wrap
replay = function()
  for _, t in pairs(N.tabs or {}) do
    if t.hist then
      pcall(clearWindow, t.con.name)
      t.lastKey, t.lastSecs = nil, nil
      input_intro(t)
      for _, m in ipairs(t.hist) do put(t, m[1], m[2], m[3], m[4], m[5]) end
    end
  end
end
function N.chat_replay() replay() end

-- a line's command learned from use: you sent "combat hi" and your "hi" came back on the line
N.CHAT_LEARN_SECS = 5
function N.chat_sent(cmd)
  local verb, rest = tostring(cmd or ""):match("^(%S+)%s+(.-)%s*$")
  if not verb or rest == "" then return end
  N.sentLog = N.sentLog or {}
  table.insert(N.sentLog, { verb, rest, os.time() })
  if #N.sentLog > 6 then table.remove(N.sentLog, 1) end
  -- the game answers a reply with "Ok." alone: it goes to whoever told you last, so it shows there
  local to = verb:lower() == "reply" and N.reply_target()
  if to then
    N.replyEcho = { body = rest, secs = os.time() }
    N.channel({ channel = "tell", talker = (N.st and N.st.name) or "", echo = true,
      text = "You tell " .. to .. ": " .. rest })
  end
end

-- who told you last: seen since loading, or else the newest tell to you in the conversations kept
function N.reply_target()
  if N.replyTo then return N.replyTo end
  local best, when
  for name, t in pairs(N.tabs or {}) do
    if name:sub(1, 1) == "@" then
      for _, m in ipairs(t.hist or {}) do
        if not tostring(m[3]):match("^You ") and (not when or (m[5] or 0) > when) then
          best, when = name:sub(2), m[5] or 0
        end
      end
    end
  end
  return best
end

function N.chat_learn(ch, talker, text)
  if N.chatCmd[ch] or N.CHAT_CMD[ch] or not N.sentLog then return end
  local p = N.chat_parts(ch, talker, text)
  local my = N.st and N.st.name
  if not (p.me or (my and p.name:lower() == my:lower())) or p.emote then return end
  for i = #N.sentLog, 1, -1 do
    local e = N.sentLog[i]
    if os.time() - e[3] <= N.CHAT_LEARN_SECS and e[2] == p.body then
      table.remove(N.sentLog, i)
      N.chat_cmd_set(ch, e[1])
      return
    end
  end
end

-- who told you through a line:"[AS] Bob tells you: ..", "<AS> Bob replies to you: .."
function N.line_tell_partner(text)
  local body = text:gsub("^%b[]%s*", ""):gsub("^%b<>%s*", ""):gsub("^%b()%s*", "")
  local who = body:match("^(%a+) tells you:") or body:match("^(%a+) replies to you:")
  return who and (who:sub(1, 1):upper() .. who:sub(2):lower())
end

-- a line's command from the list in chatcmds.lua, by its channel's name as it is or without
-- a "club_" or "guild_" in front or a "_line" behind
function N.listed_cmd(ch)
  local l = N.LINE_CMDS
  if not l then return nil end
  local low = ch:lower()
  return l[low] or l[(low:gsub("^club_", ""))] or l[(low:gsub("^guild_", ""))] or l[(low:gsub("_line$", ""))]
end

-- the command a line tells with:its own command, set with 'nanny chat cmd', and "to"
-- ("ASto bob hi"). Never guessed: the game answers nothing for a tell through a line, so a
-- wrong guess would fail unseen.
function N.line_cmd(ch)
  local set = N.chatCmd[ch]
  if set == "off" then return nil end
  set = set or N.listed_cmd(ch)
  return set and (set .. "to") or nil
end

-- who a tell is with: "You tell Bob: ..", "You reply to Bob: ..", "Bob tells you: .."
function N.tell_partner(talker, text)
  local who = text:match("^You tell (%S+):") or text:match("^You reply to (%S+):") or
              text:match("^(%S+) tells you:") or text:match("^(%S+) replies to you:")
  if not who and talker ~= "" and talker ~= (N.st and N.st.name) then who = talker end
  if not who then return nil end
  return who:sub(1, 1):upper() .. who:sub(2):lower()
end

function N.channel(v)
  if type(v) ~= "table" or not N.chatBox then return end
  local ch = tostring(v.channel or "?")
  local talker = tostring(v.talker or "")
  -- the game may send the line already wrapped; the pane wraps it to its own width
  local text = tostring(v.text or ""):gsub("\27%[[%d;]*m", ""):gsub("%s*\n%s*", " ")
  -- in the game's xml mode the message carries its class tags too
  if type(NannyXml) == "table" and NannyXml.untag then text = NannyXml.untag(text) end
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  local at, secs = os.date("%H:%M"), os.time()
  -- a tell goes to the conversation with that one player instead of one tab for all tells
  local own, via = ch, nil
  local tag = text:match("^(%b[])")
  if ch == "tell" then
    local who = N.tell_partner(talker, text)
    if who then own = "@" .. who end
  else
    -- a tell through a line, often cheaper or free: "[AS] Bob tells you: .."
    local who = N.line_tell_partner(text)
    if who then own, via = "@" .. who, N.line_cmd(ch) end
  end
  if own == ch and ch ~= "tell" then N.chat_learn(ch, talker, text) end
  -- what you said yourself is never news
  local mine = v.echo or N.chat_parts(ch, talker, text).me
  if not mine and own:sub(1, 1) == "@" then N.replyTo = own:sub(2) end
  -- a reply already shown from here, should the game ever echo it too
  local echoed = N.replyEcho
  if not v.echo and echoed and os.time() - echoed.secs <= 5 and text:match("^You reply to %S+: (.*)$") == echoed.body then
    N.replyEcho = nil
    return
  end
  local hidden
  for _, name in ipairs({ "All", own }) do
    hidden = N.chat_hidden and N.chat_hidden(name, ch, talker, text)
    if not hidden then N.chat_take(name, own, ch, talker, text, tag, via, v, at, secs, mine) end
  end
  if type(N.alerts) == "table" and N.alerts.chat then pcall(N.alerts.chat, ch, own, talker, text, mine, hidden) end
  -- a tell of your own brings its conversation to the front; one to you only opens it
  if own ~= ch and text:sub(1, 4) == "You " and N.current ~= own and not N.split[own] then
    N.select(own)
  end
end

-- one tab takes a message: kept, printed, and counted unless it is in sight
function N.chat_take(name, own, ch, talker, text, tag, via, v, at, secs, mine)
  local t = N.tab(name)
  if t.closed then t.closed = nil ; label_in(name) end
  -- a conversation answers the way the last tell came: through the line, or a plain tell
  if name == own and t.who and not v.echo then t.via = via or nil end
  N.chat_input(t, tag)
  -- a tab made before a reload holds lines never kept: it is never cleared to print again
  if t.hist then
    t.hist[#t.hist + 1] = { ch, talker, text, at, secs }
    if #t.hist > CHAT_KEEP then table.remove(t.hist, 1) end
  end
  put(t, ch, talker, text, at, secs)
  if N.web_put then N.web_put(t) end
  -- under All a channel's message is in sight already, and a tab in its own pane always is;
  -- so is All's copy of a message in the tab you are reading. A conversation stays unread
  -- until you open it.
  local seen = mine or name == N.current or N.split[name] or
               (N.current == "All" and not dm_of(name)) or
               (name == "All" and (own == N.current or N.split[own]))
  if not seen then
    local was = t.unread
    t.unread, t.unreadN = true, (t.unreadN or 0) + 1
    N.tab_style(name)
    -- a folded channel comes out of the fold with its first unseen message
    if N.chatFold and not was then N.chat_relist() end
  end
end

-- ================= the GMCP log ===================================================

local function build_log(box)
  N.logWin = Geyser.MiniConsole:new({ name = "NannyLogText", x = 0, y = 0, width = "100%",
    height = "100%", autoWrap = true, scrollBar = true, fontSize = 9, color = "black" }, box)
end

function N.log_toggle()
  N.logOn = not N.logOn
  if N.logOn and type(MudletBorders) == "table" and MudletBorders.open then MudletBorders.open("nanny:log") end
  N.relayout()
  say("GMCP log " .. (N.logOn and ("shown (" .. N.place.log .. ")") or "hidden"))
end

local function log(name, v)
  N.seen[name] = (N.seen[name] or 0) + 1
  if not N.logOn or not N.logWin then return end
  local w = N.logWin.name
  setFgColor(w, 120, 120, 120) ; echo(w, os.date("%H:%M:%S") .. " ")
  setFgColor(w, 230, 200, 80) ; echo(w, name .. " ")
  setFgColor(w, 220, 220, 220) ; echo(w, json(v) .. "\n")
  resetFormat(w)
end

-- ================= status: what 'score' shows =====================================
-- One XP gauge (the only score field that reads as a bar) over a block of text for the rest.

local function commas(n)
  n = tostring(tonumber(n) or n)
  while true do local s ; n, s = n:gsub("^(-?%d+)(%d%d%d)", "%1,%2") ; if s == 0 then break end end
  return n
end

-- Pixel height of one row of the card's own 10pt text, in the same coordinate system as the pane
-- boxes, so the card is sized to its content. Panes sized in these rows fit at any font/DPI.
function N.lh()
  if not N._lh then
    N._lh = 15
    if type(calcFontSize) == "function" then
      local ok, w, h = pcall(calcFontSize, 10)
      if ok and type(h) == "number" and h > 0 then N._lh = h
      elseif ok and type(w) == "number" and w > 0 then N._lh = math.floor(w * 1.8) end
    end
  end
  return N._lh
end

-- The card's parts, in text rows: a two-line title, the XP gauge, the body gauges, and the grid
-- (5 rows of about 1.33 rows' height each once cell padding is counted, plus the label's padding).
local function status_dims()
  local lh = N.lh()
  return math.floor(lh * 3.2), math.floor(lh * 1.5), math.floor(lh * 7.3), math.floor(lh * 1.25)
end

-- The card's own height, so it shows in full; any spare falls inside the card, in its colour.
local function status_card_h()
  local th, gh, gr, bh = status_dims()
  return th + gh + 3 + bh + gr
end

-- the body gauges under the XP bar: key in Char.Vitals, label, colours
N.BODY = { { "tox", "Tox", "#4f8f2f", "#18280f" }, { "full", "Full", "#a0702c", "#30210d" },
           { "soak", "Soak", "#2c8a9a", "#0d2a30" } }
N.vt = N.vt or {}

-- gauges an older copy built for a longer N.BODY: the extra ones hidden, the rest spread again
function N.body_trim(gs)
  local n = #N.BODY
  if #gs <= n then return end
  for i = #gs, n + 1, -1 do pcall(function() gs[i]:hide() end) ; gs[i] = nil end
  for i, g in ipairs(gs) do
    pcall(function() g:move(((i - 1) * 100 / n) .. "%", 0) ; g:resize((100 / n - 1) .. "%", "100%") end)
  end
end

local function style_body()
  N.body_trim(N.stBodyG or {})
  for i, g in ipairs(N.stBodyG or {}) do
    local b = N.BODY[i]
    g.front:setStyleSheet("background-color: " .. b[3] .. "; border-radius: 3px;")
    g.back:setStyleSheet("background-color: " .. b[4] .. "; border-radius: 3px;")
    g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 5px; font-size: 8pt; font-weight: bold;")
  end
end

-- Made on first use, not in build_status: a reload keeps the old card and does not rebuild it.
local function body_row()
  if N.stBody then N.body_trim(N.stBodyG or {}) return N.stBody end
  if not (N.comps.status and N.comps.status.box) then return nil end
  N.stBody = Geyser.Container:new({ name = "NannyStBody", x = 0, y = 0, width = "100%", height = 10 },
    N.comps.status.box)
  N.stBodyG = {}
  local n = #N.BODY
  for i, b in ipairs(N.BODY) do
    local g = Geyser.Gauge:new({ name = "NannyBody_" .. b[1], x = ((i - 1) * 100 / n) .. "%", y = 0,
      width = (100 / n - 1) .. "%", height = "100%" }, N.stBody)
    g:setValue(0, 1, b[2])
    N.stBodyG[i] = g
  end
  style_body()
  N.body_show({})
  return N.stBody
end

-- Tox, Full and Soak, each a percentage
function N.body_show(v)
  if type(v) ~= "table" then return end
  local tox = N.vt.tox
  for k, val in pairs(v) do N.vt[k] = val end
  if N.vt.tox ~= tox and N.guildName == "Vikings" and N.gTxt and N.render_vikings then pcall(N.render_vikings, N.gd) end
  if not body_row() then return end
  for i, b in ipairs(N.BODY) do
    local cur = tonumber(N.vt[b[1]])
    if cur then N.stBodyG[i]:setValue(math.max(0, math.min(cur, 100)), 100, b[2] .. " " .. cur .. "%") end
  end
end

-- Stylesheets are applied here rather than only at build, so a reload restyles the kept widgets.
-- The grid hugs the top of its label; Qt otherwise centres label text vertically.
local function style_status()
  if not N.stTxt then return end
  N.stTitle:setStyleSheet("background-color: #16131f; color: #e6e0f0; padding: 3px; border-bottom: 1px solid #2a2436;")
  N.stXp.front:setStyleSheet("background-color: #6a4fb0; border-radius: 3px;")
  N.stXp.back:setStyleSheet("background-color: #241a3a; border-radius: 3px;")
  N.stXpOver = false
  N.stXp.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 8px; font-weight: bold;")
  N.stTxt:setStyleSheet("background-color: #101010; color: #d0d0d0; padding: 4px; "
    .. "qproperty-alignment: 'AlignLeft | AlignTop';")
  style_body()
end

-- A card: name and level/guild/race on top, an XP bar, then a two-column grid of the rest. The
-- sizes here are placeholders; fit_status sets the real ones from the box.
local function build_status(box)
  N.stTitle = Geyser.Label:new({ name = "NannyStTitle", x = 0, y = 0, width = "100%", height = 10 }, box)
  N.stXp = Geyser.Gauge:new({ name = "NannyXp", x = 0, y = 10, width = "100%", height = 10 }, box)
  N.stTxt = Geyser.Label:new({ name = "NannyStatusText", x = 0, y = 20, width = "100%", height = 10 }, box)
  style_status()
end

-- Title and gauge at their own heights, the grid filling every pixel below them, so the card's
-- colour reaches the splitter under it.
local function fit_status(w, h)
  if not N.stTxt then return end
  local th, gh, _, bh = status_dims()
  local rows = { { N.stTitle, th }, { N.stXp, gh, gh + 3 } }
  if body_row() then rows[3] = { N.stBody, bh } end
  fit_rows(h, rows, N.stTxt)
end

local function per_hour(r)
  if r <= 0 then return "0/hr" end
  return r >= 1000 and string.format("%.0fk/hr", r / 1000) or string.format("%.0f/hr", r)
end

-- XP gained per hour this session (the game's own card shows one; GMCP does not, so compute it).
local function rate_str()
  local e = tonumber(N.st.exp) ; if not e then return "?" end
  local now = (type(getEpoch) == "function" and getEpoch()) or os.time()
  if not N.xp0 then N.xp0, N.xpT0 = e, now ; return "..." end
  local dt = now - (N.xpT0 or now)
  if dt < 30 then return "..." end
  return per_hour((e - N.xp0) / dt * 3600)
end

-- this session: XP gained, seconds since the first XP seen, and the rate once it means something
function N.xp_session()
  local e = tonumber(N.st and N.st.exp) ; if not e then return nil end
  local now = (type(getEpoch) == "function" and tonumber(getEpoch())) or os.time()
  if not N.xp0 then N.xp0, N.xpT0 = e, now end
  local dt = now - (N.xpT0 or now)
  return e - N.xp0, dt, dt >= 30 and per_hour((e - N.xp0) / dt * 3600) or nil
end

-- The server sends Char.Status whole, and leaves the next level's needs out once they are met,
-- so a message with a level replaces the kept table. Anything else is merged.
N.st = N.st or {}

-- What the server said while a level was still short, per character, kept in the profile so
-- the card is right past the target and after a restart. A paragon's level and baseexp hold
-- until the next advance; a level's NP target and base are fixed.
local function levels_file() return getMudletHomeDir() .. "/nanny_levels.lua" end
if not N.lv then
  N.lv = {}
  if type(table.load) == "function" then pcall(table.load, levels_file(), N.lv) end
end
local function level_rec(name)
  local k = tostring(name):lower()
  local L = N.lv[k]
  if type(L) ~= "table" then L = {} ; N.lv[k] = L end
  L.np = type(L.np) == "table" and L.np or {}
  return L
end
-- Paragon level P+1 is (P+1) million spent over baseexp, the server's needexp target.
-- Without baseexp the odd part of the target is the base, which stays under a million.
local function learn_level(L, s, lvl, e, np)
  local changed
  local n, b = tonumber(s.needexp or s.neededexp), tonumber(s.baseexp)
  if lvl == 19 and e and n then
    b = b or (e + n) % 1e6
    local cost = e + n - b
    if cost >= 1e6 and cost % 1e6 == 0 and (L.para ~= cost / 1e6 - 1 or L.base ~= b) then
      L.para, L.base, changed = cost / 1e6 - 1, b, true
    end
  end
  local nn, nb = tonumber(s.neednp), tonumber(s.basenp) or 0
  if lvl and np and nn then
    local t = L.np[lvl]
    if not t or t.total ~= np + nn or t.base ~= nb then L.np[lvl], changed = { base = nb, total = np + nn }, true end
  end
  if changed and type(table.save) == "function" then pcall(table.save, levels_file(), N.lv) end
end
local function xp_back(over)
  if N.stXpOver == over then return end
  N.stXpOver = over
  N.stXp.back:setStyleSheet("background-color: " .. (over and "#8a6a1a" or "#241a3a") .. "; border-radius: 3px;")
end
-- Mudlet merges each message into gmcp and never drops a key, so the fields the server sends
-- only while they apply are cleared once read: the next message then says whether they still do.
local STATUS_SOMETIMES = { "needexp", "neededexp", "baseexp", "neednp", "needgold", "basenp" }
function N.status_consume(v)
  if type(v) ~= "table" then return end
  for _, k in ipairs(STATUS_SOMETIMES) do v[k] = nil end
end
function N.status(v)
  if type(v) ~= "table" then return end
  if v.level ~= nil then N.st = {} end
  for k, val in pairs(v) do N.st[k] = val end
  local s = N.st
  local function g(k) return s[k] ~= nil and tostring(s[k]) or "?" end
  local L = s.name and level_rec(s.name)
  local lvl, e, np = tonumber(s.level), tonumber(s.exp), tonumber(s.np)
  if L then learn_level(L, s, lvl, e, np) end
  -- what counts toward the next level, and how much it takes
  -- (P+1) million to take the next paragon level and a million left after it: (P+2) million.
  -- The label counts a paragon's XP from baseexp, NP as it stands.
  local para, unit, cur, need, shown
  if L and lvl == 19 and L.para and e then
    para, unit, shown = L.para, "Paragon", 0
    cur, need = e - L.base, (L.para + 2) * 1e6
  elseif L and lvl and L.np[lvl] and np then
    local t = L.np[lvl]
    unit, shown, cur, need = "NP", t.base, np - t.base, t.total - t.base
  end
  local over = need and cur >= need
  N.xpProg = need and { cur = cur, need = need, unit = unit, shown = shown, over = over } or nil
  if N.stTitle then
    -- what the game leaves out is left out; the guild may come from its own package instead
    local sub = { "Level " .. g("level") .. (para and (" &#183; Paragon " .. para) or "") }
    local guild = N.guild_label()
    if guild then sub[#sub + 1] = tostring(guild) end
    if s.race then sub[#sub + 1] = tostring(s.race) end
    N.stTitle:echo(string.format(
      "<center><b style='font-size:13pt;'>%s</b></center>" ..
      "<center><span style='color:#9a93b0; font-size:9pt;'>%s</span></center>",
      g("name"), table.concat(sub, " &#183; ")))
  end
  if N.stXp then
    xp_back(over and true or false)
    if over then
      -- the fill ends at the target, the gold beyond it is the surplus
      N.stXp:setValue(need, math.max(cur, 1), unit .. "  " .. commas(need + shown) .. " reached  +" .. commas(cur - need))
    elseif need then
      N.stXp:setValue(math.max(cur, 0), math.max(need, 1), unit .. "  " .. commas(cur + shown) .. " / " .. commas(need + shown))
    elseif e then N.stXp:setValue(1, 1, "XP " .. commas(e)) end
  end
  if N.stTxt then
    local H = "color:#e0b64a; font-weight:bold;"   -- gold, bold, for the row headings
    N.stTxt:echo(string.format(
      "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
      "<tr><td style='%s'>Gold</td><td align='right'>%s</td></tr>" ..
      "<tr><td style='%s'>QP</td><td align='right'>%s</td></tr>" ..
      "<tr><td style='%s'>XP/hr</td><td align='right' style='color:#b8a6e6;'>%s</td></tr>" ..
      "</table>" ..
      "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt; color:#dddddd;'>" ..
      "<tr><td style='%s'>Str</td><td align='right'>%s</td><td width='16'></td><td style='%s'>Int</td><td align='right'>%s</td></tr>" ..
      "<tr><td style='%s'>Dex</td><td align='right'>%s</td><td></td><td style='%s'>Con</td><td align='right'>%s</td></tr>" ..
      "</table>",
      H, commas(s.gold or "?"), H, g("qp"), H, rate_str(),
      H, g("str"), H, g("int"), H, g("dex"), H, g("con")))
  end
  -- the guild pane's stat totals are built on these base stats
  if N.guildName and (v.str or v.con or v.int or v.dex) then N.guild("Guild." .. N.guildName, {}) end
  restyle()
end
N.commas = commas

-- ================= party: your group =============================================
-- One row per member: name (leader, follow state, away marked), with small HP and SP gauges.
-- Rows are pooled.

N.partyRows = N.partyRows or {}

-- row metrics from the font: a name line over a line of HP/SP gauges, so rows are not cramped on
-- a high-DPI display. Returns the name height, gauge height, and the full row pitch.
-- returns the name height, gauge height, fullness bar height and the full row pitch
local function party_dims()
  local lh = N.lh()
  local nameH, gH, satH = math.floor(lh * 1.2), math.floor(lh * 1.05), math.max(3, math.floor(lh * 0.22))
  return nameH, gH, satH, nameH + gH + 2 + satH + math.floor(lh * 0.5)
end

N.PARTY_NAME_CSS = "color: #e6e0f0; font-size: 9pt; padding-left: 3px;"
local function party_gauge_css(g, front, back)
  g.front:setStyleSheet(string.format("background-color: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 %s, stop:1 %s);"
    .. " border-radius: 3px;", hex_mix(front, "#ffffff", 0.15), front))
  g.back:setStyleSheet("background-color: " .. back .. "; border-radius: 3px;")
  g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 5px;")
end
local function party_row(i)
  if N.partyRows[i] then return N.partyRows[i] end
  local nameH, gH, satH = party_dims()
  local r = {}
  r.name = Geyser.Label:new({ name = "NPartyName" .. i, x = 0, y = 0, width = "100%", height = nameH }, N.partyBox)
  r.name:setStyleSheet("background-color: rgba(0,0,0,0); " .. N.PARTY_NAME_CSS)
  r.hp = Geyser.Gauge:new({ name = "NPartyHp" .. i, x = 0, y = 0, width = "49%", height = gH }, N.partyBox)
  r.sp = Geyser.Gauge:new({ name = "NPartySp" .. i, x = "51%", y = 0, width = "49%", height = gH }, N.partyBox)
  r.sat = Geyser.Gauge:new({ name = "NPartySat" .. i, x = 0, y = 0, width = "100%", height = satH }, N.partyBox)
  party_gauge_css(r.hp, "#b03030", "#3a1414")
  party_gauge_css(r.sp, "#3050b0", "#141c3a")
  r.sat.front:setStyleSheet("background-color: #b08a3a; border-radius: 1px;")
  r.sat.back:setStyleSheet("background-color: #241c10; border-radius: 1px;")
  r.sat.text:setStyleSheet("background-color: rgba(0,0,0,0);")
  N.partyRows[i] = r
  return r
end

-- the name line's hover: what each part of it means
function N.party_name_tip(m)
  local lines = {}
  if tonumber(m.leader) == 1 then lines[#lines + 1] = "★ the party's leader" end
  if tonumber(m.level) then lines[#lines + 1] = "L" .. m.level .. ": level " .. m.level end
  if tonumber(m.shares) then lines[#lines + 1] = m.shares .. " shares of the party's experience" end
  if tonumber(m.money) == 1 then lines[#lines + 1] = "$: shares money ('party share')" end
  if tonumber(m.sat) then lines[#lines + 1] = "Full: " .. m.sat .. "% (the thin bar)" end
  return table.concat(lines, "<br>")
end

-- a member's name line: leader's star, name, level, shares and money share; their state on the right
function N.party_name_html(m)
  local leader = tonumber(m.leader) == 1
  local left = (leader and "<span style='color:#e0b64a;'>★</span>&nbsp;" or "")
    .. "<b>" .. tostring(m.name or "?"):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;") .. "</b>"
  local info = {}
  if tonumber(m.level) then info[#info + 1] = "L" .. m.level end
  local sh = tonumber(m.shares)
  if sh then info[#info + 1] = sh .. (sh == 1 and " share" or " shares") end
  if tonumber(m.money) == 1 then info[#info + 1] = "<span style='color:#e0b64a;'>$</span>" end
  if #info > 0 then
    left = left .. "&nbsp;&nbsp;<span style='color:#9a93b0; font-size:8pt;'>" .. table.concat(info, " · ") .. "</span>"
  end
  local tags = {}
  if tonumber(m.never) == 1 then tags[#tags + 1] = "<span style='color:#c07a7a;'>never follows</span>"
  elseif tonumber(m.following) == 1 and not leader then tags[#tags + 1] = "<span style='color:#8fb0d8;'>following</span>" end
  if tonumber(m.here) ~= 1 then tags[#tags + 1] = "<span style='color:#f0a040;'>away</span>" end
  return "<table width='100%' cellspacing='0' cellpadding='0'><tr><td>" .. left .. "</td><td align='right'"
    .. " style='font-size:8pt;'>" .. table.concat(tags, " · ") .. "&nbsp;</td></tr></table>"
end

local function build_party(box)
  N.partyBox = box
  if N.party_backdrop then N.party_backdrop() end
end

function N.party(v)
  if type(v) ~= "table" then return end
  local ms = type(v.members) == "table" and v.members or {}
  -- out of a party the game sends an empty map, which Mudlet merges over the last members
  v.members, v.name = nil, nil
  N.partyNow = ms   -- for the mapper's mapfollow
  if not N.partyBox then return end
  local nameH, gH, satH, prow = party_dims()
  for i, m in ipairs(ms) do
    local r = party_row(i)
    local base = (i - 1) * prow
    pcall(function()
      r.name:move(0, base) ; r.name:resize("100%", nameH) ; r.name:show()
      r.hp:move(0, base + nameH) ; r.hp:resize("49%", gH) ; r.hp:show()
      r.sp:move("51%", base + nameH) ; r.sp:resize("49%", gH) ; r.sp:show()
      if r.sat then r.sat:move(0, base + nameH + gH + 2) ; r.sat:resize("100%", satH) ; r.sat:show() end
    end)
    r.name:echo(N.party_name_html(m))
    N.tip(r.name, N.party_name_tip(m))
    local function setg(gg, pct, cur, max, lbl)
      local p = tonumber(pct)
      if not p and tonumber(cur) and tonumber(max) and tonumber(max) > 0 then p = 100 * cur / max end
      p = p and math.max(0, math.min(100, p)) or 0
      local figures = tostring(cur or "?") .. (tonumber(max) and (" / " .. max) or "")
      gg:setValue(p, 100, "<table width='100%' cellspacing='0' cellpadding='0' style='font-size:8pt;'><tr><td><b>"
        .. lbl .. "</b></td><td align='right'><b>" .. figures .. "</b>&nbsp;</td></tr></table>")
    end
    setg(r.hp, m.hppct, m.hp, m.maxhp, "HP")
    setg(r.sp, m.sppct, m.sp, m.maxsp, "SP")
    if r.sat then
      local sat = tonumber(m.sat)
      r.sat:setValue(sat and math.max(0, math.min(100, sat)) or 0, 100, "")
      N.tip(r.sat.text, sat and ("Full: " .. sat .. "%") or "Fullness not sent")
    end
  end
  for i = #ms + 1, #N.partyRows do
    local r = N.partyRows[i]
    pcall(function() r.name:hide() ; r.hp:hide() ; r.sp:hide() ; if r.sat then r.sat:hide() end end)
  end
  if type(N.alerts) == "table" and N.alerts.party then pcall(N.alerts.party, ms) end
end

-- ================= guild: Guild.<Name> ============================================
-- One pane, drawn by the guild's own renderer below. Strigoi: a header (level, form),
-- gauges for guild points and the wasp, then the rest as text. Druid: a
-- header (level, tree), one HP gauge per pet, then the rest as text, arch among the buffs.
-- Alchemy: a header (minions out, concoctions held), one HP gauge per minion out, then
-- materials, concoctions and the packed minions.

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

local function guild_dims()
  local lh = N.lh()
  return math.floor(lh * 1.4), math.floor(lh * 1.35) * 7 + 8   -- a gauge row, the text block
end
-- Alchemy minions in one state
local function minions_in(state)
  local n = 0
  for _, m in pairs(type((N.gd or {}).minions) == "table" and N.gd.minions or {}) do
    if type(m) == "table" and m.state == state then n = n + 1 end
  end
  return n
end
local function packed_count() return minions_in("packed") end
-- Druid and Alchemy draw one gauge per pet or minion out: a Druid's room is kept for as many
-- pets as allowed; an Alchemist's follows the minions out, since one called out leaves Packed.
local BAR_GUILDS = { Druid = true, Alchemy = true }
-- a header and text only, with room for so many lines: a vampire's blood is in the vitals bar
local TEXT_GUILDS = { Vampire = 4, Vikings = 6, Dark = 4 }
local function bars_max()
  local n = N.guildName == "Alchemy" and minions_in("out") or (N.gd or {}).pets_max
  return math.max(1, tonumber(n) or 1)
end
local function guild_card_h()
  local row, txt = guild_dims()
  if TEXT_GUILDS[N.guildName] then
    return row + math.floor(N.lh() * 1.35) * TEXT_GUILDS[N.guildName] + 8
  end
  if N.GP_GUILDS[N.guildName] then
    return row * 2 + math.floor(N.lh() * 1.35) * N.GP_GUILDS[N.guildName] + 8
  end
  if BAR_GUILDS[N.guildName] then
    -- Alchemy: materials 3, concoctions 1, packed minions two to a line, and a spare
    local lines = N.guildName == "Alchemy" and (5 + math.max(1, math.ceil(packed_count() / 2))) or 5
    local extra = N.guildName == "Druid" and 1 or 0   -- the barkskin bar
    return row * (1 + bars_max() + extra) + math.floor(N.lh() * 1.35) * lines + 8
  end
  return row * 4 + txt   -- 4: header, GP, wasp, rotation
end
N.guild_card_h = guild_card_h

local function style_guild()
  if not N.gTxt then return end
  -- the penalty gauge an older copy built
  if N.gPen then pcall(function() N.gPen:hide() end) ; N.gPen = nil end
  N.gHead:setStyleSheet("background-color: #16131f; color: #e6e0f0; padding-left: 6px; "
    .. "qproperty-alignment: 'AlignLeft | AlignVCenter';")
  gauge_style(N.gGp, "#2f8f6a", "#10301f")
  gauge_style(N.gWasp, "#b0902a", "#3a300c")
  N.gTxt:setStyleSheet("background-color: #101010; color: #d0d0d0; padding: 4px; "
    .. "qproperty-alignment: 'AlignLeft | AlignTop'; qproperty-wordWrap: true;")
end

local function build_guild(box)
  N.gHead = Geyser.Label:new({ name = "NannyGuildHead", x = 0, y = 0, width = "100%", height = 10 }, box)
  N.gGp = Geyser.Gauge:new({ name = "NannyGuildGp", x = 0, y = 10, width = "100%", height = 10 }, box)
  N.gWasp = Geyser.Gauge:new({ name = "NannyGuildWasp", x = 0, y = 20, width = "100%", height = 10 }, box)
  N.gTxt = Geyser.Label:new({ name = "NannyGuildTxt", x = 0, y = 30, width = "100%", height = 10 }, box)
  style_guild()
end

-- One gauge per pet, made on first use in the guild pane and kept (a reload keeps the pane).
N.gPetRows = N.gPetRows or {}
local function pet_row(i)
  if N.gPetRows[i] then return N.gPetRows[i] end
  local g = Geyser.Gauge:new({ name = "NannyGuildPet" .. i, x = 0, y = 0, width = "100%", height = 10 },
    N.comps.guild.box)
  gauge_style(g, "#4f8f2f", "#18280f")
  N.gPetRows[i] = g
  return g
end

-- An icon per Strigoi power, looked up by the whole name, then its first word ("shadow_curse"
-- finds shadow). Only emoji that need no variation selector, so they draw on every platform.
N.STRIGOI_ICONS = {
  drain = "🩸", foresee = "🔮", mark = "🎯", soultick = "⏳", evaluate = "🔍", morph = "🎭",
  bane = "🐌", hemal = "🧲", phantom = "👻", phantom_claws = "🐾", phantom_rend = "💥",
  phantom_vitalash = "💗", phantom_wraith = "👻", revivus = "✨", graveveil = "🪦", shift = "🔄",
  harvest = "🌾", purge = "🍖", shadow = "🪱", timewrap = "⌛", wasp = "🐝", wither = "🥀",
  prescience = "👀", vex = "⚡", vex_of_the_mighty = "💪", vex_of_the_storm = "🌀",
  vex_of_the_sage = "📖", vex_of_the_steadfast = "⚓", vex_of_the_unbroken = "🗿",
  ["vex_of_the_sharp-eyed"] = "🦅", acidic = "🧪", rejuvenate = "💚", skullburst = "💀",
  neutrino = "💫", soulstrike = "🔱", umbra = "🌑", wildbound = "🐺", wildbound_razorwind = "💨",
  wildbound_stoneform = "🪨", wildbound_ghostveil = "👤", wildbound_ironmaw = "🦈",
  soulhail = "🧊", embrace = "🦇", extra_combat_damage = "➕",
}
-- The dark set: plain symbol glyphs, tinted. Blood for feeding and wounds, bone for death,
-- bruise for the spectral, rot for curses and acid. None has an emoji form except the skull:
-- where the font lacks a glyph, Qt falls back to the emoji font and the tint is lost.
local BLOOD, BONE, BRUISE, ROT = "#b02a2a", "#d8cfb8", "#9a7ad0", "#8aa83a"
N.STRIGOI_DARK = {
  drain = { "†", BLOOD }, foresee = { "☽", BRUISE }, mark = { "⌖", BLOOD },
  soultick = { "⧗", BONE }, evaluate = { "◉", BONE }, morph = { "☿", BRUISE },
  bane = { "⚯", ROT }, hemal = { "☩", BLOOD }, phantom = { "♆", BRUISE },
  phantom_claws = { "⋔", BONE }, phantom_rend = { "✕", BLOOD }, phantom_vitalash = { "❥", BLOOD },
  phantom_wraith = { "♆", BRUISE }, revivus = { "☥", BONE }, graveveil = { "♰", BONE },
  shift = { "⇅", BLOOD }, harvest = { "♄", BONE }, purge = { "∅", ROT }, shadow = { "☾", BRUISE },
  timewrap = { "∞", BRUISE }, wasp = { "✷", ROT }, wither = { "❧", ROT },
  prescience = { "⊙", BRUISE }, vex = { "✠", BLOOD }, vex_of_the_mighty = { "♜", BLOOD },
  vex_of_the_storm = { "☈", BRUISE }, vex_of_the_sage = { "☉", BRUISE },
  vex_of_the_steadfast = { "♖", BONE }, vex_of_the_unbroken = { "▣", BONE },
  ["vex_of_the_sharp-eyed"] = { "◎", BLOOD }, acidic = { "⁂", ROT }, rejuvenate = { "☤", BONE },
  skullburst = { "☠", BONE }, neutrino = { "✺", BRUISE }, soulstrike = { "☇", BRUISE },
  umbra = { "◐", BRUISE }, wildbound = { "♞", BONE }, wildbound_razorwind = { "≋", BONE },
  wildbound_stoneform = { "◆", BONE }, wildbound_ghostveil = { "◌", BRUISE },
  wildbound_ironmaw = { "▼", BLOOD }, soulhail = { "✻", BRUISE }, embrace = { "⛧", BLOOD },
  extra_combat_damage = { "✚", BLOOD },
}
-- U+FE0E asks for the plain glyph where a font also has a coloured emoji for it (the skull)
local TEXT_FORM = "\239\184\142"

-- The art set: a painted picture per power, tome spell and the delight, from art/spells
N.SPELL_ART = {
  -- Strigoi powers and buffs
  drain = "blooddrop", hemal = "blooddrop", foresee = "orb", mark = "eye", evaluate = "eye",
  prescience = "eye", soultick = "hourglass", timewrap = "hourglass", morph = "portal",
  bane = "thornwhip", phantom = "ghosthand", phantom_claws = "ghosthand", phantom_wraith = "ghosthand",
  phantom_rend = "swords", phantom_vitalash = "bleedheart", revivus = "phoenix", graveveil = "moonshield",
  shift = "cycle", harvest = "scythe", purge = "flask", acidic = "flask", shadow = "vortex",
  umbra = "eclipse", wasp = "wasp", wither = "bonehand", vex = "bolt", vex_of_the_mighty = "fist",
  vex_of_the_storm = "storm", vex_of_the_sage = "book", vex_of_the_steadfast = "anchor",
  vex_of_the_unbroken = "fist", ["vex_of_the_sharp-eyed"] = "eye", rejuvenate = "goldheart",
  skullburst = "skull", neutrino = "atom", soulstrike = "starburst", wildbound = "dragon",
  wildbound_razorwind = "boot", wildbound_stoneform = "fist", wildbound_ghostveil = "ghosthand",
  wildbound_ironmaw = "dragon", soulhail = "snowflake", embrace = "raven", extra_combat_damage = "swords",
  -- tome spells, by any word of their names
  fireball = "fireball", farflung = "fireball", fearful = "skull", fear = "skull", sword = "swords",
  instant = "swords", sensitive = "eye", combat = "swords", fury = "swords", heal = "cross",
  others = "cross", stamina = "boot", unnatural = "boot", water = "anchor", breathing = "anchor",
  illusion = "figures", multiplicative = "figures", delay = "hourglass", red = "hourglass",
  midas = "grail", golden = "grail", touch = "grail", curse = "demon", slow = "web", thunder = "storm",
  deafening = "storm", control = "keys", amplifier = "starburst", damage = "starburst",
  duplicator = "figures", hastiness = "boot", haste = "boot", ice = "icehand", arrow = "icehand",
  iron = "fist", fist = "fist", lightning = "bolt", mastery = "keys", rain = "storm", targeted = "storm",
  thunderbolt = "bolt",
  delight = "delight",
}
N.ART_PX = 16

-- the folder the pictures are in: beside a source copy in use, else where the package unpacked
function N.spell_art_dir()
  if N.ARTDIR ~= nil then return N.ARTDIR or nil end
  local dirs = {}
  local src = N.SRC and N.SRC ~= "" and N.SRC:match("^(.*)[/\\][^/\\]+$")
  if src then dirs[#dirs + 1] = src .. "/art/spells" end
  dirs[#dirs + 1] = getMudletHomeDir() .. "/NannyBasics/art/spells"
  for _, d in ipairs(dirs) do
    local fh = io.open(d .. "/bolt_" .. N.ART_PX .. ".png", "rb")
    if fh then fh:close() ; N.ARTDIR = d:gsub("\\", "/") ; return N.ARTDIR end
  end
  N.ARTDIR = false
end

-- the pictures behind the chat and the party, from art/panes; 'nanny backdrops on|off'
local function backdrops_file() return getMudletHomeDir() .. "/nanny_backdrops.txt" end
if N.backdropsOn == nil then
  local fh = io.open(backdrops_file(), "r")
  N.backdropsOn = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end
N.PANE_ART = {}
-- in the files' names: Qt keeps a loaded picture by its path (see make_panes.py)
N.PANE_REV = 7
function N.pane_art(name)
  if not N.backdropsOn or N.gone then return nil end
  return N.art_path(name)
end

-- a picture under art/panes, beside the loaded source or in the profile's copy
function N.art_path(name)
  if N.PANE_ART[name] ~= nil then return N.PANE_ART[name] or nil end
  N.PANE_ART[name] = false
  local src = N.SRC and N.SRC ~= "" and N.SRC:match("^(.*)[/\\][^/\\]+$")
  local dirs = { getMudletHomeDir() .. "/NannyBasics/art/panes" }
  if src then table.insert(dirs, 1, src .. "/art/panes") end
  for _, d in ipairs(dirs) do
    local path = d .. "/" .. name .. "_" .. N.PANE_REV .. ".jpg"
    local fh = io.open(path, "rb")
    if fh then fh:close() ; N.PANE_ART[name] = path:gsub("\\", "/") ; break end
  end
  return N.PANE_ART[name] or nil
end

-- a JPEG's width and height, from its first frame header; nil if it cannot be read
N.ART_SIZE = N.ART_SIZE or {}
function N.art_size(path)
  if N.ART_SIZE[path] then return N.ART_SIZE[path][1], N.ART_SIZE[path][2] end
  local fh = io.open(path, "rb")
  if not fh then return nil end
  local data = fh:read(65536) or ""
  fh:close()
  local i = 3
  while i + 8 <= #data do
    if data:byte(i) ~= 0xFF then return nil end
    local m = data:byte(i + 1)
    if m >= 0xC0 and m <= 0xCF and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
      local h = data:byte(i + 5) * 256 + data:byte(i + 6)
      local w = data:byte(i + 7) * 256 + data:byte(i + 8)
      N.ART_SIZE[path] = { w, h }
      return w, h
    end
    i = i + 2 + data:byte(i + 2) * 256 + data:byte(i + 3)
  end
  return nil
end

-- A pane picture at its own proportions, matched to the pane's width. Returns the stylesheet part and
-- the band above it: taller than the pane, it is trimmed top and bottom; shorter, it is drawn
-- `height` high at `top`. fixed: the label cannot move, so a shorter one is trimmed at the sides.
-- the most a crop may take off a picture's top, in source pixels, so a title there stays
N.ART_TOP_TRIM = { map = 60 }

function N.art_fit(name, w, h, fixed)
  local path = N.pane_art(name)
  if not path then return "", 0, h end
  local iw, ih = N.art_size(path)
  local plain = " border-image: url('" .. path .. "') 0 0 0 0 stretch stretch;"
  if not iw or not w or not h or w <= 0 or h <= 0 then return plain, 0, h end
  local sh = w * ih / iw
  local t, s = 0, 0
  local b = 0
  if sh >= h then
    local cut = ih - iw * h / w
    t = math.floor(math.min(cut / 2, N.ART_TOP_TRIM[name] or cut))
    b = math.floor(cut - t)
  elseif fixed then
    s = math.floor((iw - ih * w / h) / 2)
  else
    local ph = math.floor(sh + 0.5)
    return plain, math.floor((h - ph) / 2), ph
  end
  if b == 0 then b = t end
  return string.format(" border-image: url('%s') %d %d %d %d stretch stretch;", path, t, s, b, s), 0, h
end

-- a stylesheet's part for a pane picture; with the label's size, at the picture's own proportions
function N.pane_art_css(name, w, h)
  local css = N.art_fit(name, w, h, true)
  return css
end

-- Geyser's labels all sit in the main window, so the picture is raised over the pane's own
-- background and the members' rows raised again over it
function N.party_backdrop()
  if not N.partyBox then return end
  if not N.partyBg then
    N.partyBg = Geyser.Label:new({ name = "NPartyBg", x = 0, y = 0, width = "100%", height = "100%" }, N.partyBox)
    pcall(enableClickthrough, "NPartyBg")
  end
  local w, h
  pcall(function() w, h = N.partyBox:get_width(), N.partyBox:get_height() end)
  local css, top, ph = N.art_fit("party", w, h)
  pcall(function()
    N.partyBg:move(0, top) ; N.partyBg:resize("100%", ph)
    N.partyBg:setStyleSheet("background-color: rgba(0,0,0,0);" .. css)
  end)
  pcall(function() N.partyBg:raise() end)
  for _, r in pairs(N.partyRows or {}) do
    pcall(function() r.name:raise() end)
    for _, g in ipairs({ r.hp, r.sp, r.sat }) do
      for _, part in ipairs({ "back", "front", "text" }) do pcall(function() g[part]:raise() end) end
    end
  end
end
-- the party pane may have been built before this was defined
N.party_backdrop()

-- Mudlet cannot say what picture the main console has, so a player's own calls are noticed here
-- and the console is then theirs. Wrapped once: a reload must not wrap the wrapper.
function N.targets_main(...)
  local n, a1, a2 = select("#", ...), ...
  if n > 1 and type(a2) == "string" then return a1 == "main" or a1 == "" end
  return true
end
if not N._origSetBg and type(setBackgroundImage) == "function" then
  N._origSetBg, N._origResetBg = setBackgroundImage, resetBackgroundImage
  setBackgroundImage = function(...)
    if N.targets_main(...) then N.consoleCustom = true end
    return N._origSetBg(...)
  end
  if type(N._origResetBg) == "function" then
    resetBackgroundImage = function(...)
      local a1 = ...
      if a1 == nil or type(a1) == "boolean" or a1 == "main" or a1 == "" then N.consoleCustom = true end
      return N._origResetBg(...)
    end
  end
end

-- the picture behind the main console's text; the console's own colour goes see-through, or
-- every line of text would cover it with a box
-- The echoed command's background, as "#rrggbb"; black, Mudlet's default, where getConfig cannot say
function N.command_bg()
  local ok, hex = pcall(getConfig, "commandBackgroundColor")
  local r, g, b = tostring(ok and hex or ""):match("^#(%x%x)(%x%x)(%x%x)")
  if not r then return 0, 0, 0 end
  return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
end

-- echoed commands get see-through behind them too, or each sits in a box over the picture
function N.command_bg_clear(clear)
  if type(setCommandBackgroundColor) ~= "function" then return end
  if clear then
    if not N._cmdBg then N._cmdBg = {N.command_bg()} end
    local c = N._cmdBg
    pcall(setCommandBackgroundColor, "main", c[1], c[2], c[3], 0)
  elseif N._cmdBg then
    local c = N._cmdBg
    pcall(setCommandBackgroundColor, "main", c[1], c[2], c[3], 255)
    N._cmdBg = nil
  end
end

-- The text area's size, as the last resize event gave it; before one, its width and its rows,
-- give or take half a line
function N.console_size()
  if N._consoleH then return N._consoleW, N._consoleH end
  local okW, w = pcall(getMainConsoleWidth)
  local okR, rows = pcall(getRowCount, "main")
  local okF, _, lh = pcall(calcFontSize, "main")
  if not (okW and okR and okF) or not tonumber(w) or not tonumber(rows) or not tonumber(lh) then return nil end
  return w, math.floor((rows + 0.5) * lh)
end

-- The rows of the console picture holding its scenes, from the top and from the bottom; the plain
-- dark rows between them can grow or shrink without it showing
N.CONSOLE_ART_ENDS = { 450, 362 }

-- The console's picture matched to its width. Its scenes keep their shape at the top and the bottom
-- and the plain middle takes up the rest, which Qt's border-image does as a top, middle and bottom
-- slice. Too short for both scenes, it is trimmed top and bottom instead; a missing size draws it
-- at its own height between bands, which are the console's borders and draw nothing.
-- Mode 4 takes the stylesheet itself.
function N.console_art_style(path)
  local w, h = N.console_size()
  local iw = N.art_size(path)
  local ends = N.CONSOLE_ART_ENDS
  if iw and w and h and w > 0 then
    local scale = w / iw
    local top, bottom = math.floor(ends[1] * scale + 0.5), math.floor(ends[2] * scale + 0.5)
    if top + bottom <= h then
      return string.format("border-style: solid; border-width: %dpx 0px %dpx 0px;"
        .. " border-image: url('%s') %d 0 %d 0 stretch stretch;", top, bottom, path, ends[1], ends[2]), 4
    end
  end
  local css, top, ph = N.art_fit("console", w, h)
  if top <= 0 or not h then return css, 4 end
  return string.format("border-style: solid; border-color: rgba(0,0,0,0); border-width: %dpx 0px %dpx 0px;%s",
    top, h - top - ph, css), 4
end

function N.console_backdrop()
  if N.consoleCustom or not N._origSetBg then return end
  local path = N.pane_art("console")
  local ok, r, g, b, a = pcall(getBackgroundColor, "main")
  if path then
    local style = N.console_art_style(path)
    if style ~= N._consoleStyle then
      N._consoleStyle = style
      pcall(N._origSetBg, "main", style, 4)
    end
    if ok and tonumber(b) then pcall(setBackgroundColor, "main", r, g, b, 0) end
    N.command_bg_clear(true)
    N._consoleBgOurs = true
  -- the see-through colour is kept in the profile, so a session started with them off may still have it
  elseif N._consoleBgOurs or (ok and a == 0) then
    N._consoleStyle = nil
    if type(N._origResetBg) == "function" then pcall(N._origResetBg, "main") end
    if ok and tonumber(b) then pcall(setBackgroundColor, "main", r, g, b, 255) end
    N.command_bg_clear(false)
    N._consoleBgOurs = false
  end
end
N.console_backdrop()
if N.consoleResizeId then killAnonymousEventHandler(N.consoleResizeId) end
N.consoleResizeId = registerAnonymousEventHandler("sysWindowResizeEvent", function(_, w, h, name)
  if name ~= nil and name ~= "main" then return end
  N._consoleW, N._consoleH = tonumber(w), tonumber(h)
  -- a drag sends one per step; the picture follows once it stops
  if N._consoleBgT then pcall(killTimer, N._consoleBgT) end
  N._consoleBgT = tempTimer(0.2, function() N._consoleBgT = nil ; N.console_backdrop() end)
end)

-- the map's own pane belongs to the mapper package, which draws the picture when asked
function N.map_backdrop()
  if type(elro) == "table" and type(elro.map_backdrop) == "function" then pcall(elro.map_backdrop) end
end
N.map_backdrop()

function N.backdrops_cmd(rest)
  rest = (rest or ""):lower():gsub("%s+", "")
  if rest == "on" or rest == "off" then
    N.backdropsOn = rest == "on"
    local fh = io.open(backdrops_file(), "w")
    if fh then fh:write(rest) ; fh:close() end
    N.PANE_ART = {}
    N.party_backdrop()
    N.console_backdrop()
    N.map_backdrop()
    for _, t in pairs(N.tabs or {}) do
      if t.web then pcall(function() t.web:setStyleSheet(N.web_css(t.webMinW, t.webMinH)) end) end
    end
  end
  say("the pictures behind the text, the map, the chat and the party are " .. (N.backdropsOn and "on" or "off") ..
    ". 'nanny backdrops on|off'." .. (N.consoleCustom and " The text keeps the picture you set yourself." or ""))
end

-- which set: "art" (the default), "dark" or "emoji", kept in the profile directory
local function icons_file() return getMudletHomeDir() .. "/nanny_icons.txt" end
local ICON_SETS = { art = true, dark = true, emoji = true }
if not N.iconSet then
  local fh = io.open(icons_file(), "r")
  N.iconSet = fh and fh:read("*l") or "art"
  if fh then fh:close() end
  if not ICON_SETS[N.iconSet] then N.iconSet = "art" end
end

local function lookup(t, name)
  local k = tostring(name):lower():gsub("%s+", "_")
  return t[k] or t[k:match("^[^_]+")]
end

-- the picture for a name as an image tag, or nil outside the art set or without one
function N.art_icon(name, words)
  if N.iconSet ~= "art" then return nil end
  local dir = N.spell_art_dir()
  if not dir then return nil end
  local pic = lookup(N.SPELL_ART, name)
  if not pic and words then
    for w in tostring(name):lower():gmatch("%a+") do if N.SPELL_ART[w] then pic = N.SPELL_ART[w] ; break end end
  end
  if not pic then return nil end
  return string.format("<img src='%s/%s_%d.png' width='%d' height='%d' align='middle'>", dir, pic, N.ART_PX, N.ART_PX, N.ART_PX)
end

local function power_icon(name)
  if N.iconSet == "dark" then
    local d = lookup(N.STRIGOI_DARK, name)
    return d and (d[1] .. TEXT_FORM), d and d[2]
  end
  return lookup(N.STRIGOI_ICONS, name)
end
-- An icon as HTML for a bar: a dark glyph in bone, since its tint can vanish into the bar's colour
local function icon_html(name)
  local art = N.art_icon(name)
  if art then return art end
  local icon, tint = power_icon(name)
  if not icon then return nil end
  return tint and ("<span style='color:" .. BONE .. ";'>" .. icon .. "</span>") or icon
end

-- Timers the game sends no times for: each one's length is learned from when it starts and
-- stops, the median of the last few, kept in a file of its own in the profile directory.
-- on[name] = { t = when it started, clean = whether the start was seen }.
local TIMER_KEEP = 5
local function timer_set(file)
  local T = { learned = {}, on = {}, primed = false }
  local path = getMudletHomeDir() .. "/" .. file
  if type(table.load) == "function" then pcall(table.load, path, T.learned) end
  function T.save()
    if type(table.save) == "function" then pcall(table.save, path, T.learned) end
  end

  function T.length(name)
    local s = T.learned[name]
    if type(s) ~= "table" or #s == 0 then return nil end
    local c = {}
    for i, d in ipairs(s) do c[i] = d end
    table.sort(c)
    return c[math.ceil(#c / 2)]
  end

  -- every name known, learned or running now, in a fixed order
  function T.names()
    local seen, out = {}, {}
    for k in pairs(T.learned) do seen[k] = true end
    for k in pairs(T.on) do seen[k] = true end
    for k in pairs(seen) do out[#out + 1] = k end
    table.sort(out)
    return out
  end

  -- cur: the set of names running now. The first call of a session finds some already
  -- running, started who knows when, so those teach nothing.
  function T.update(cur)
    local now = getEpoch()
    for k in pairs(cur) do
      if not T.on[k] then T.on[k] = { t = now, clean = T.primed } end
    end
    for k, on in pairs(T.on) do
      if not cur[k] then
        if on.clean then
          local s = T.learned[k] or {}
          s[#s + 1] = math.floor(now - on.t + 0.5)
          while #s > TIMER_KEEP do table.remove(s, 1) end
          T.learned[k] = s
          if type(table.save) == "function" then pcall(table.save, path, T.learned) end
        end
        T.on[k] = nil
      end
    end
    T.primed = true
  end
  return T
end

-- Strigoi cooldowns: every name in "active" but the wasp (it has its own gauge), the totem
-- (two seconds, not worth a bar) and the *_cast_timestamp twins, matched by first word.
-- Druid buffs: barkskin, from its "on".
N.cd = N.cd or timer_set("nanny_cooldowns.lua")
N.buffs = N.buffs or timer_set("nanny_buffs.lua")
local CD_SKIP = { wasp = true, totem = true }
local function cd_skip(k)
  return CD_SKIP[k:match("^[^_]+")] or k:match("_cast_timestamp$")
end

-- Strigoi buffs the game sends no times for: harvest, from its own lines alone.
N.sbuffs = N.sbuffs or timer_set("nanny_strigoi_buffs.lua")
-- a set kept from before an update has no save of its own
if not N.sbuffs.save then
  function N.sbuffs.save()
    if type(table.save) == "function" then
      pcall(table.save, getMudletHomeDir() .. "/nanny_strigoi_buffs.lua", N.sbuffs.learned)
    end
  end
end
-- a harvest whose fade was missed (a logout) ends this long past its length, or unlearned;
-- a gain this soon after a fade is a refresh; shorter lengths are not real harvests
N.HARVEST_GRACE, N.HARVEST_MAX, N.HARVEST_REFRESH, N.HARVEST_MIN = 60, 1800, 3, 60

-- the harvest now: nil when off, else the seconds left and the length (both nil until learned)
function N.harvest_left(now)
  local run = N.sbuffs and N.sbuffs.on.harvest
  if not run or run.fadeAt then return nil end
  local len = N.sbuffs.length("harvest")
  if not len then return false end
  return math.ceil(run.t + len - (now or getEpoch())), len
end

-- drop a harvest whose fade never came, learning nothing from it
function N.harvest_expire(now)
  local run = N.sbuffs.on.harvest
  if not run then return end
  local len = N.sbuffs.length("harvest")
  local limit = len and (len + N.HARVEST_GRACE) or N.HARVEST_MAX
  if (now or getEpoch()) - run.t > limit then N.sbuffs.on.harvest = nil end
end

-- The game's own lines: a harvest that worked (worded by the stat gained) and its end. A gain
-- line restarts the bar, since a second harvest can leave the bonus as it was; one a moment
-- after another is the same harvest.
local HARVEST_LINES = "^(?:</?[a-z_]+>|> )*(?:The (?:magical )?essence of the dead (fades|fills you|empowers you)"
  .. "|You look lighter, your movements silent like the shadows!"
  .. "|Your muscles swell with strength, gaining the power of the fallen!)"
-- the stat a gain line names; a harvest may raise several, so each is added
N.HARVEST_STAT = { { "muscles swell", "Str" }, { "look lighter", "Dex" }, { "magical essence of the dead fills", "Int" },
                   { "essence of the dead empowers", "Con" } }
function N.harvest_stat(line)
  for _, p in ipairs(N.HARVEST_STAT) do
    if tostring(line or ""):find(p[1], 1, true) then return p[2] end
  end
end

-- a fade with no gain right after it: the harvest ended, and its length is learned
function N.harvest_finish(run)
  if N.sbuffs.on.harvest ~= run or not run.fadeAt then return end
  local len = run.fadeAt - run.t
  N.sbuffs.on.harvest = nil
  if run.clean and len >= N.HARVEST_MIN then
    local s = N.sbuffs.learned.harvest or {}
    s[#s + 1] = math.floor(len + 0.5)
    while #s > 5 do table.remove(s, 1) end
    N.sbuffs.learned.harvest = s
    if N.sbuffs.save then N.sbuffs.save() end
  end
  N.draw_cooldowns()
  restyle()
end

function N.harvest_line(what, line)
  if N.guildName ~= "Strigoi" then return end
  local now, on = getEpoch(), N.sbuffs.on.harvest
  if what == "fades" then
    if on and not on.fadeAt then
      on.fadeAt = now
      tempTimer(N.HARVEST_REFRESH, function() N.harvest_finish(on) end)
    end
  else
    -- a gain right after a fade refreshed the harvest: a new run, nothing learned
    if on and on.fadeAt then on = nil end
    if not on or now - on.t > 5 then
      on = { t = now, clean = true, stats = {} }
      N.sbuffs.on.harvest = on
    end
    local st = N.harvest_stat(line)
    on.stats = on.stats or {}
    if st and not on.stats[st] then on.stats[st] = true ; on.stats[#on.stats + 1] = st end
  end
  N.draw_cooldowns()
  restyle()
end

function N.track_cooldowns(active)
  N.activeSent = type(active) == "table"
  if not N.activeSent then return end
  local cur = {}
  for _, x in ipairs(active) do
    local k = tostring(x)
    if not cd_skip(k) then cur[k] = true end
  end
  N.cd.update(cur)
end

-- Without the game's list of what is active, a bar starts when a power is sent and the SP
-- drops (it went off), and ends at the length learned while the list was still sent.
-- The learned name a command stands for: its first word, and the second when two share it.
function N.cd_key(cmd)
  local w = {}
  for x in tostring(cmd or ""):lower():gmatch("%S+") do w[#w + 1] = x end
  if #w == 0 then return nil end
  local found = {}
  for k in pairs(N.cd.learned) do
    if k == w[1] or k:sub(1, #w[1] + 1) == w[1] .. "_" then found[#found + 1] = k end
  end
  if #found == 1 then return found[1] end
  for _, k in ipairs(found) do
    if w[2] and k:match("^[^_]+_([^_]+)") == w[2] then return k end
  end
end

N.CD_WAIT = 4                          -- seconds from the send for the SP to drop
function N.cd_sent(cmd)
  if N.guildName ~= "Strigoi" or N.activeSent then return end
  local k = N.cd_key(cmd)
  if k then N.cdPend = { k = k, t = getEpoch(), sp = N.cdSp } end
end

function N.cd_vitals(v)
  local sp = type(v) == "table" and tonumber(v.sp)
  if not sp then return end
  local p, now = N.cdPend, getEpoch()
  if p and now - p.t > N.CD_WAIT then N.cdPend, p = nil, nil end
  -- against the last reading, not the one at the send: a regen tick can land in between
  if p and N.cdSp and sp < N.cdSp then
    N.cd.on[p.k] = { t = p.t, clean = false, text = true }
    N.cdPend = nil
    N.draw_cooldowns()
  end
  N.cdSp = sp
end

-- A power's own line in the game starts its bar too, whatever the SP did.
N.CD_LINES = { { "You whisper an incantation, and shadowy", "shadow_curse" } }
function N.cd_line(line)
  if N.guildName ~= "Strigoi" or N.activeSent then return end
  for _, e in ipairs(N.CD_LINES) do
    if tostring(line or ""):find(e[1], 1, true) then
      local now, on = getEpoch(), N.cd.on[e[2]]
      if not (on and now - on.t < N.CD_WAIT) then N.cd.on[e[2]] = { t = now, clean = false, text = true } end
      if N.cdPend and N.cdPend.k == e[2] then N.cdPend = nil end
      N.draw_cooldowns()
    end
  end
end

-- a bar started from a send ends at its learned length
function N.cd_expire(now)
  now = now or getEpoch()
  for k, on in pairs(N.cd.on) do
    if on.text then
      local len = N.cd.length(k)
      if not len or now - on.t >= len then N.cd.on[k] = nil end
    end
  end
end

-- A bar that empties as a buff wears off: time left once its length is learned, counting up
-- until then; amber while it shimmers, dim when off.
local function buff_bar(g, name, on, shimmering)
  local run, len, now = N.buffs.on[name], N.buffs.length(name), getEpoch()
  local col
  if not on then
    col = "#2a2a2a"
    g:setValue(0, 1, name .. "  off")
  elseif run and len then
    local left = math.max(0, math.ceil(run.t + len - now))
    col = shimmering and "#b07a20" or "#4f7f3f"
    g:setValue(left, math.max(len, 1), name .. "  " .. left .. "s")
  else
    col = shimmering and "#b07a20" or "#4f7f3f"
    -- counting up only from a start that was seen
    g:setValue(1, 1, name .. ((run and run.clean) and ("  " .. math.floor(now - run.t) .. "s, learning") or "  on"))
  end
  if g.cdCol ~= col then g.cdCol = col ; gauge_style(g, col, "#161a14") end
end

local function bark_row()
  if not N.gBark then
    N.gBark = Geyser.Gauge:new({ name = "NannyGuildBark", x = 0, y = 0, width = "100%", height = 10 },
      N.comps.guild.box)
  end
  return N.gBark
end

-- barkskin from the druid's last message; the second timer redraws it between messages
function N.draw_bark()
  if not (N.comps.guild and N.comps.guild.box) then return end
  local bk = type(N.gd.barkskin) == "table" and N.gd.barkskin or {}
  buff_bar(bark_row(), "barkskin", tonumber(bk.on) == 1, tonumber(bk.shimmering) == 1)
end

-- an icon in a slot of fixed width, so text after it lines up whatever the glyph's width
local SLOT_W = 24
local function slotted(icon, text)
  if not icon then return text end
  return "<table cellspacing='0' cellpadding='0'><tr><td width='" .. SLOT_W ..
    "' align='center'>" .. icon .. "</td><td>&nbsp;" .. text .. "</td></tr></table>"
end

-- a cooldown row's text: icon and name on the left, the state on the right in its colour
local function cd_status_colour(status)
  if status == "ready" then return "#8fdc8f" end
  if status:find("^maybe") or status:find("over$") then return "#f0c060" end
  if status:find("learning") then return "#a8a2c0" end
  return "#ffffff"
end
function N.cd_text(icon, name, status)
  return "<table width='100%' cellspacing='0' cellpadding='0'><tr><td>" .. slotted(icon, name) ..
    "</td><td align='right' style='color:" .. cd_status_colour(status) .. ";'>" .. status .. "&nbsp;&nbsp;</td></tr></table>"
end
local cd_text = N.cd_text

-- ================= tome spells ====================================================
-- The game never says when a chanted spell can be chanted again, so each length is bracketed
-- from play: a refusal proves it is longer than the time since release, a chant that works
-- proves it is no longer than that. Why: basics/README.md, Tome.
local TOME_ANSWER, TOME_SLOP = 5, 2   -- seconds a chant may wait for its answer; timing jitter
local TOME_TIGHT = 5                  -- limits this close are as good as knowing the length
-- a chant that works this long after the release says nothing about the cooldown: hours later,
-- "no longer than 40000 s" is true and useless, and the bar would say maybe all day
local TOME_HI_MAX = 1800
local TOME_LINES = "^(?:</?[a-z_]+>|> )*(You feel the magic power surrounds you as you chant"
  .. "|You feel mentally exhausted, and fail to memorize"
  .. "|You point at .+ and\\b|(?:turn )?(?:the )?powers loose\\.$)"

local function tome_load()
  local t = { spells = {}, on = {} }
  if type(table.load) == "function" then pcall(table.load, getMudletHomeDir() .. "/nanny_tome.lua", t) end
  t.spells, t.on, t.hidden = t.spells or {}, t.on or {}, t.hidden or {}
  return t
end
N.tome = N.tome or tome_load()
local TM = N.tome
TM.asked = TM.asked or {}             -- chants sent and not answered yet, oldest first
TM.hidden = TM.hidden or {}           -- spells whose bar the player hid; what was learned is kept
TM.probe = TM.probe or {}             -- spells being probed this session: word -> time of last chant
N.cRows = N.cRows or {}

local function tome_save()
  if type(table.save) ~= "function" then return end
  pcall(table.save, getMudletHomeDir() .. "/nanny_tome.lua",
    { spells = TM.spells, on = TM.on, stored = TM.stored, hidden = TM.hidden })
end

local function tome_names()
  local out = {}
  for k in pairs(TM.spells) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- only spells the game has refused: nothing else proves a spell has a cooldown at all
local function tome_bars()
  local out = {}
  for _, w in ipairs(tome_names()) do
    local s = TM.spells[w]
    if (s.cd or s.lo) and not TM.hidden[w] then out[#out + 1] = w end
  end
  return out
end

local function tome_used() return TM.stored ~= nil or next(TM.spells) ~= nil end

-- Strigoi bars the player hid ('nanny cd hide'), by the game's name for them
local function cd_hidden_file() return getMudletHomeDir() .. "/nanny_cd_hidden.lua" end
if not N.cdHidden then
  N.cdHidden = {}
  if type(table.load) == "function" then pcall(table.load, cd_hidden_file(), N.cdHidden) end
end

-- the Strigoi's bars; the skip list also hides a length learned before a name joined it
local function strigoi_cds()
  local names = {}
  if N.guildName ~= "Strigoi" then return names end
  for _, k in ipairs(N.cd.names()) do
    if not cd_skip(k) and not N.cdHidden[k] then names[#names + 1] = k end
  end
  return names
end

-- the Strigoi's buffs running now: a bar only while one is on
local function strigoi_buffs()
  local names = {}
  if N.guildName ~= "Strigoi" then return names end
  for _, k in ipairs(N.sbuffs.names()) do
    if N.sbuffs.on[k] and not N.sbuffs.on[k].fadeAt and not N.cdHidden[k] then names[#names + 1] = k end
  end
  return names
end

function N.cd_cmd(rest)
  local verb, word = (rest or ""):match("^(%S*)%s*(.-)%s*$")
  local k = (word or ""):lower():gsub("%s+", "_")
  if verb == "forget" and k ~= "" then
    k = k:gsub("_bonus$", "")
    local done = false
    for _, set in ipairs({ N.sbuffs, N.cd }) do
      if set and set.learned and set.learned[k] then
        set.learned[k] = nil
        if set.save then set.save() end
        done = true
      end
    end
    N.draw_cooldowns()
    say(done and ("forgot how long " .. word .. " lasts; the next one teaches it again.")
             or ("nothing learned for '" .. word .. "'."))
    return
  end
  if (verb == "hide" or verb == "show") and k ~= "" then
    local known = N.cdHidden[k]
    for _, x in ipairs(N.cd.names()) do if x == k then known = true end end
    for _, x in ipairs(N.sbuffs.names()) do if x == k then known = true end end
    if not known then say("no Strigoi bar called '" .. word .. "'. For a tome spell: 'nanny tome " .. verb .. " <spell>'.") return end
    N.cdHidden[k] = verb == "hide" or nil
    if type(table.save) == "function" then pcall(table.save, cd_hidden_file(), N.cdHidden) end
    N.draw_cooldowns()
    say(word .. (verb == "hide" and " hidden; 'nanny cd show " .. word .. "' brings it back." or " shown again."))
    return
  end
  local h = {}
  for x in pairs(N.cdHidden) do h[#h + 1] = x:gsub("_", " ") end
  table.sort(h)
  say("hidden: " .. (#h > 0 and table.concat(h, ", ") or "none") .. ". 'nanny cd hide <name>' or 'show <name>', the name as the bar shows it.")
end

-- ================= panaceum =======================================================
-- The Strigoi's vials of stolen life: one more when a blow makes one, one less when you quaff
-- one, and the true count again whenever your inventory is listed. None are left at a new login.
N.PANA_MADE = "a sliver of stolen life"
N.PANA_USED = "^(?:</?[a-z_]+>|> )*You quaff a glowing vial of essence"
N.PANA_HEAD = "^(?:</?[a-z_]+>|> )*Inventory, excluding auto-loaders:"
N.PANA_INV = "^(?:</?[a-z_]+>)*[ *]?(\\w+) vials? of panaceum\\."
N.NUMBERS = { a = 1, an = 1, one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7,
  eight = 8, nine = 9, ten = 10, eleven = 11, twelve = 12, thirteen = 13, fourteen = 14,
  fifteen = 15, sixteen = 16, seventeen = 17, eighteen = 18, nineteen = 19, twenty = 20 }

if N.panaN == nil then N.panaN = false end

function N.pana_set(n)
  N.panaN = math.max(0, n)
  if N.strip and N.strip.draw then pcall(N.strip.draw) end
  if N.guildName == "Strigoi" then pcall(N.guild, "Guild.Strigoi", {}) end
end
-- a gain or a quaff flashes the chip, gold or red, fading back over about a second
N.PANA_FRAMES, N.PANA_DT = 8, 0.12
function N.pana_flash(kind)
  N.panaFlash = { kind = kind, left = N.PANA_FRAMES }
  if N.panaFlashT then pcall(killTimer, N.panaFlashT) end
  N.panaFlashT = tempTimer(N.PANA_DT, function()
    local f = N.panaFlash
    if f then f.left = f.left - 1 ; if f.left <= 0 then N.panaFlash = nil end end
    if not N.panaFlash and N.panaFlashT then pcall(killTimer, N.panaFlashT) ; N.panaFlashT = nil end
    N.pana_redraw()
  end, true)
end
function N.pana_redraw()
  local S = N.strip
  if S and S.style == "strip" and S.mid and S.guild_html then pcall(function() S.mid:echo(S.guild_html()) end) end
  if N.guildName == "Strigoi" and N.gHead then pcall(N.guild, "Guild.Strigoi", {}) end
end
function N.pana_login() if N.panaN then N.pana_set(0) end end
function N.pana_made() N.pana_flash("up") ; N.pana_set((N.panaN or 0) + 1) end
function N.pana_used() N.pana_flash("down") ; N.pana_set((N.panaN or 1) - 1) end

-- an inventory with no vials in it says none: decided a moment after its first line
function N.pana_head()
  N.panaSeen = false
  if N.panaT then pcall(killTimer, N.panaT) end
  N.panaT = tempTimer(1, function()
    N.panaT = nil
    if N.panaSeen == false then N.pana_set(0) end
    N.panaSeen = nil
  end)
end
function N.pana_inv(word)
  local n = tonumber(word) or N.NUMBERS[tostring(word):lower()]
  if not n then return end
  N.panaSeen = true
  N.pana_set(n)
end

-- the count as a chip, for the strip and the guild pane; nil before anything is known
function N.pana_html()
  if not N.panaN then return nil end
  local n = N.panaN
  local fg, bg = n > 0 and "#f0d890" or "#8a8496", n > 0 and "#3a2e14" or "#1c1a22"
  local extra = ""
  local f = N.panaFlash
  if f then
    -- from the flash colour back to the chip's own, one step a frame
    local k = f.left / N.PANA_FRAMES
    local hot = f.kind == "up" and { 0xff, 0xd8, 0x50 } or { 0xd0, 0x40, 0x40 }
    local base = { tonumber(bg:sub(2, 3), 16), tonumber(bg:sub(4, 5), 16), tonumber(bg:sub(6, 7), 16) }
    local mix = {}
    for i = 1, 3 do mix[i] = math.floor(base[i] + (hot[i] - base[i]) * k + 0.5) end
    bg = string.format("#%02x%02x%02x", mix[1], mix[2], mix[3])
    if k > 0.5 then fg = f.kind == "up" and "#1a1300" or "#ffffff" end
    extra = string.format("<span style='color:%s;'>&nbsp;%s</span>", f.kind == "up" and "#ffe070" or "#ff8080",
      f.kind == "up" and "+1" or "&#8722;1")
  end
  return string.format("<span style='background-color:%s; color:%s;'>&nbsp;<b>%d</b> panaceum&nbsp;</span>%s",
    bg, fg, n, extra)
end

-- ================= turkish delight ================================================
-- An autoloader eaten for as much HP as SP, more the longer since the last bite. Its cooldown
-- is bracketed like a tome spell's. Each bite's heal is read off the vitals: exact when one of
-- the two stayed below its maximum, otherwise only a floor. Nothing is ever eaten for you.
local DELIGHT_LINES = "^(?:</?[a-z_]+>|> )*(You eat your turkish delight\\."
  .. "|You are still filled with ecstasy from your last bite\\.)"
local DELIGHT_WAIT, DELIGHT_KEEP, DELIGHT_SLOP = 1.5, 30, 2   -- s for the vitals to catch up; bites kept

local function delight_load()
  local t = {}
  if type(table.load) == "function" then pcall(table.load, getMudletHomeDir() .. "/nanny_delight.lua", t) end
  t.bites = t.bites or {}
  return t
end
N.delight = N.delight or delight_load()
local DL = N.delight

local function delight_save()
  if type(table.save) ~= "function" then return end
  pcall(table.save, getMudletHomeDir() .. "/nanny_delight.lua",
    { last = DL.last, lo = DL.lo, hi = DL.hi, bites = DL.bites, hidden = DL.hidden })
end

local function delight_shown() return DL.last ~= nil and not DL.hidden end

-- the vitals now, and as they were when the last command went out: a bite's answer comes after
function N.delight_vitals(v)
  if type(v) ~= "table" then return end
  local hp, sp = tonumber(v.hp), tonumber(v.sp)
  if not (hp and sp) then return end
  DL.now = { hp = hp, sp = sp, maxhp = tonumber(v.maxhp) or hp, maxsp = tonumber(v.maxsp) or sp }
  local b = DL.bite
  if b then
    b.hp, b.sp = math.max(b.hp, hp), math.max(b.sp, sp)
    b.maxhp, b.maxsp = DL.now.maxhp, DL.now.maxsp
  end
end
function N.delight_sent() DL.before = DL.now end

function N.delight_line(text)
  local now = getEpoch()
  local e = DL.last and now - DL.last
  if text:find("^You are still") then
    if not e then return end
    DL.lo = math.max(DL.lo or 0, math.floor(e))
    if DL.hi and e > DL.hi + DELIGHT_SLOP then DL.hi = nil end
  else
    if e then
      DL.hi = math.min(DL.hi or math.huge, math.ceil(e))
      if DL.lo and e < DL.lo - DELIGHT_SLOP then DL.lo = nil end
    end
    -- the heal is read once the vitals have caught up, from their highest in the meantime
    local b4, cur = DL.before or DL.now, DL.now or DL.before
    if b4 and type(tempTimer) == "function" then
      DL.bite = { e = e, b4 = b4, hp = cur.hp, sp = cur.sp, maxhp = cur.maxhp, maxsp = cur.maxsp }
      tempTimer(DELIGHT_WAIT, function() N.delight_read() end)
    end
    DL.last = now
  end
  delight_save()
  N.draw_cooldowns()
end

-- "45s", "12m", "2h05m"
local function dur(s)
  s = math.max(0, math.floor(s))
  if s < 600 then return s .. "s" end
  if s < 3600 then return math.floor(s / 60) .. "m" end
  return string.format("%dh%02dm", math.floor(s / 3600), math.floor(s % 3600 / 60))
end

function N.delight_read()
  local b = DL.bite
  DL.bite = nil
  if not b then return end
  local gh, gs = b.hp - b.b4.hp, b.sp - b.b4.sp
  local fullh, fulls = b.hp >= b.maxhp, b.sp >= b.maxsp
  local heal, exact
  if not fullh and not fulls then heal, exact = math.max(gh, gs), true
  elseif not fullh then heal, exact = gh, true
  elseif not fulls then heal, exact = gs, true
  else heal = math.max(gh, gs) end
  if heal <= 0 then return end
  if b.e then
    DL.bites[#DL.bites + 1] = { e = math.floor(b.e), heal = heal, exact = exact or nil }
    while #DL.bites > DELIGHT_KEEP do table.remove(DL.bites, 1) end
    delight_save()
  end
  say("turkish delight healed " .. heal .. (exact and "" or " or more (you were full)")
    .. (b.e and (", " .. dur(b.e) .. " after the bite before.") or "."))
  N.draw_cooldowns()
end

-- What a bite e seconds after the last would heal. Waiting longer never heals less, so a bite
-- at or before e is a floor and an exact one at or after e a ceiling.
function N.delight_guess(e)
  local lo, hi
  for _, b in ipairs(DL.bites) do
    if b.e <= e then lo = math.max(lo or 0, b.heal) end
    if b.exact and b.e >= e then hi = math.min(hi or math.huge, b.heal) end
  end
  if lo and hi and hi < lo then hi = lo end
  return lo, hi
end

local function heal_text(lo, hi)
  if lo and hi then
    if hi - lo <= math.max(3, hi * 0.05) then return "~" .. hi end
    return lo .. "-" .. hi
  end
  if lo then return lo .. "+" end
end

function N.cd_wanted() return tome_used() or #strigoi_cds() > 0 or #strigoi_buffs() > 0 or delight_shown() end

-- the space between two groups of bars on the Cooldowns card
local CD_GAP = 4

function N.cd_card_h()
  local row = guild_dims()
  local groups = 0
  local dl = delight_shown() and 1 or 0
  for _, k in ipairs({ #strigoi_buffs(), #strigoi_cds(), #tome_bars(), dl }) do if k > 0 then groups = groups + 1 end end
  return row * ((tome_used() and 1 or 0) + #strigoi_cds() + #strigoi_buffs() + #tome_bars() + dl)
    + math.max(0, groups - 1) * CD_GAP + 4
end

-- every command going out; a line can hold several, split by the game on ';'
function N.tome_sent(_, cmd)
  for part in tostring(cmd or ""):gmatch("[^;]+") do
    local w = part:match("^%s*[Cc]hant%s+(.-)%s*$")
    if w and w ~= "" then TM.asked[#TM.asked + 1] = { word = w:lower(), t = getEpoch(), probe = N._probing } end
  end
end

-- the chant this answer belongs to, and its record; nil if none was seen recently
local function tome_take()
  local now = getEpoch()
  while TM.asked[1] and now - TM.asked[1].t > TOME_ANSWER do table.remove(TM.asked, 1) end
  local a = table.remove(TM.asked, 1)
  return a and a.word, a
end

local function tome_worked(s, e)
  if e > TOME_HI_MAX then return end
  s.hi = math.min(s.hi or math.huge, math.ceil(e))
  if e < (s.lo or 0) - TOME_SLOP then s.lo = nil
  elseif (s.lo or 0) > s.hi then s.lo = s.hi end
end

local function tome_refused(s, e)
  s.lo = math.max(s.lo or 0, math.floor(e))
  if s.hi and e > s.hi + TOME_SLOP then s.hi = nil
  elseif s.hi and s.hi < s.lo then s.hi = s.lo end
end

function N.tome_line(text)
  local now = getEpoch()
  if text:find("^You feel the magic") then
    local w = tome_take()
    TM.stored = w or "?"
    if w then
      if TM.probe[w] then TM.probe[w].miss = 0 end
      TM.spells[w] = TM.spells[w] or {}
      if TM.on[w] then tome_worked(TM.spells[w], now - TM.on[w]) ; TM.on[w] = nil end
    end
  elseif text:find("^You feel mentally") then
    local w, a = tome_take()
    if not w then return end
    if TM.probe[w] then TM.probe[w].miss = 0 end
    -- a probe's refusal every few seconds would bury the game's text
    if a.probe and type(deleteLine) == "function" then deleteLine() end
    local s = TM.spells[w] or {}
    TM.spells[w], s.cd = s, true
    if TM.on[w] then tome_refused(s, now - TM.on[w]) end
  else
    local w = TM.stored
    if not w then return end
    TM.stored = nil
    if w ~= "?" then
      TM.spells[w] = TM.spells[w] or {}
      TM.on[w] = now
    end
  end
  tome_save()
  N.draw_cooldowns()
end

-- ---- probing: chant a released spell every few seconds until a chant works ----
-- It never chants while a spell is stored, which a chant that works would replace.
local PROBE_EVERY, PROBE_MISS = 3, 2

local function learned(s) return s and s.lo and s.hi and s.hi - s.lo <= TOME_TIGHT end

local function probe_stop(w, why)
  TM.probe[w] = nil
  if why then say(why) end
  if not next(TM.probe) and N.tProbeT then pcall(killTimer, N.tProbeT) ; N.tProbeT = nil end
end

local function asked_for(w)
  for _, a in ipairs(TM.asked) do if a.word == w then return true end end
  return false
end

function N.tome_probe_tick()
  local now = getEpoch()
  -- a probe's chant with no answer at all: no tome, asleep, or a word the game does not know
  for i = #TM.asked, 1, -1 do
    local a = TM.asked[i]
    if a.probe and now - a.t > TOME_ANSWER then
      table.remove(TM.asked, i)
      local p = TM.probe[a.word]
      if p then
        p.miss = p.miss + 1
        if p.miss >= PROBE_MISS then probe_stop(a.word, "probing " .. a.word .. " stopped: the game did not answer its chant.") end
      end
    end
  end
  for w, p in pairs(TM.probe) do
    local s = TM.spells[w]
    if learned(s) then
      probe_stop(w, string.format("%s learned: its cooldown is %d to %d seconds. Probing stopped.", w, s.lo, s.hi))
    elseif TM.on[w] and TM.stored == nil and now - p.last >= PROBE_EVERY and not asked_for(w) then
      p.last = now
      N._probing = true
      send("chant " .. w, false)
      N._probing = nil
    end
  end
end

local function probe_start(w)
  TM.probe[w] = { last = 0, miss = 0 }
  if not N.tProbeT and type(tempTimer) == "function" then
    N.tProbeT = tempTimer(1, function() N.tome_probe_tick() end, true)
  end
end

-- An icon per tome spell, found by any word of its name, so whichever word is chanted
-- ("golden" or "touch") finds it. Emoji only where no variation selector is needed.
N.TOME_ICONS = {
  fireball = "🔥", farflung = "🔥", fearful = "😨", fear = "😨", sword = "🤺", instant = "🤺",
  sensitive = "👀", combat = "😤", fury = "😤", heal = "🩹", others = "🩹", stamina = "🏃",
  unnatural = "🏃", water = "🐟", breathing = "🐟", illusion = "🪞", multiplicative = "🪞",
  delay = "⌛", red = "⌛", midas = "🪙", golden = "🪙", touch = "🪙", curse = "🧿",
  slow = "🐌", thunder = "🔊", deafening = "🔊", control = "🎯",
  amplifier = "📢", damage = "📢", duplicator = "🔁", hastiness = "💨", haste = "💨",
  ice = "🧊", arrow = "🧊", iron = "👊", fist = "👊", lightning = "⚡", mastery = "🎓",
  rain = "☔", targeted = "☔", thunderbolt = "💥",
}
-- the dark set's plain glyphs, drawn in bone on the bar like the Strigoi's
N.TOME_DARK = {
  fireball = "✹", farflung = "✹", fearful = "⊗", fear = "⊗", sword = "†", instant = "†",
  sensitive = "◉", combat = "✶", fury = "✶", heal = "✚", others = "✚", stamina = "⇑",
  unnatural = "⇑", water = "≈", breathing = "≈", illusion = "❖", multiplicative = "❖",
  delay = "⧖", red = "⧖", midas = "◈", golden = "◈", touch = "◈", curse = "☋",
  slow = "∿", thunder = "❂", deafening = "❂", control = "⌖",
  amplifier = "⊕", damage = "⊕", duplicator = "⧉", hastiness = "»", haste = "»",
  ice = "✧", arrow = "✧", iron = "■", fist = "■", lightning = "↯", mastery = "♛",
  rain = "⁞", targeted = "⁞", thunderbolt = "☇",
}
local function tome_icon(w)
  local art = N.art_icon(w, true)
  if art then return art end
  local k = tostring(w):lower()
  local t = N.iconSet == "dark" and N.TOME_DARK or N.TOME_ICONS
  local icon = t[k]
  if not icon then
    for x in k:gmatch("%a+") do if t[x] then icon = t[x] ; break end end
  end
  if icon and N.iconSet == "dark" then
    return "<span style='color:" .. BONE .. ";'>" .. icon .. TEXT_FORM .. "</span>"
  end
  return icon
end

-- value, max, text, colour and ground of one spell's bar
local function tome_bar(w, now)
  local on, s = TM.on[w], TM.spells[w] or {}
  local e, lo, hi, g = on and now - on, s.lo or 0, s.hi, "#16182a"
  if hi and hi > TOME_HI_MAX then hi = nil end      -- learned before that limit; tells nothing
  local icon = tome_icon(w)
  local function label(t) return cd_text(icon, w, t) end
  if not on or (hi and e >= hi) then return 1, 1, label("ready"), "#3a8f3a", g, true end
  local sure = hi and hi - lo <= TOME_TIGHT and hi or lo
  if e < sure then return e, hi or lo, label(math.ceil(sure - e) .. "s"), "#4a5a9a", g end
  if hi then return e, hi, label("maybe, sure in " .. math.ceil(hi - e) .. "s"), "#b07a20", g end
  return 0, 1, label(math.floor(e) .. "s, learning"), "#4a5a9a", g
end

-- the same for a Strigoi power, whose start and stop the game reports
local function strigoi_bar(k, now)
  local on, len = N.cd.on[k], N.cd.length(k)
  local icon, dark = icon_html(k), N.iconSet == "dark"
  local label, ground = k:gsub("_", " "), dark and "#140e1a" or "#16182a"
  local running = dark and "#3b2a55" or "#4a5a9a"
  if not on then return 1, 1, cd_text(icon, label, "ready"), dark and "#6e1c1c" or "#3a8f3a", ground, true end
  if len then
    local left = math.ceil(on.t + len - now)
    if left < 0 then return len, len, cd_text(icon, label, -left .. "s over"), running, ground end
    return len - left, len, cd_text(icon, label, left .. "s"), running, ground
  end
  return 0, 1, cd_text(icon, label, math.floor(now - on.t) .. "s, learning"), running, ground
end

-- a Strigoi buff: empties as it wears off once its length is learned, counts up until then
local function sbuff_bar(k, now)
  local run, len = N.sbuffs.on[k], N.sbuffs.length(k)
  local icon, col, ground = icon_html(k), "#2f6f9a", "#101c26"
  if len then
    local left = math.ceil(run.t + len - now)
    -- still on past what was learned: the length varies, so say by how much
    if left < 0 then return 0, len, cd_text(icon, k .. " bonus", -left .. "s over"), col, ground end
    return left, len, cd_text(icon, k .. " bonus", left .. "s"), col, ground
  end
  -- counting up only from a start that was seen
  local up = run.clean and (math.floor(now - run.t) .. "s, learning") or "on"
  return 1, 1, cd_text(icon, k .. " bonus", up), col, ground
end

-- the turkish delight: its cooldown like a tome spell's, then the heal a bite now would give
local function delight_bar(now)
  local e, lo, hi, g = now - DL.last, DL.lo or 0, DL.hi, "#1e1612"
  local icon = N.art_icon("delight")
    or N.iconSet == "dark" and ("<span style='color:" .. BONE .. ";'>❦" .. TEXT_FORM .. "</span>") or "🍬"
  local heal = heal_text(N.delight_guess(e))
  local name = "delight" .. (heal and ("  <span style='color:#c8b8a0;'>heals " .. heal .. "</span>") or "")
  local function label(t) return cd_text(icon, name, t) end
  if hi and e >= hi then return 1, 1, label("ready"), "#3a8f3a", g, true end
  local sure = hi and hi - lo <= TOME_TIGHT and hi or lo
  if e < sure then return e, sure, label(dur(sure - e)), "#8a5a3a", g end
  if hi then return e, hi, label("maybe, sure in " .. dur(hi - e)), "#b07a20", g end
  return 0, 1, label(dur(e) .. " since, learning"), "#8a5a3a", g
end

local function cd_row(i)
  if N.cRows[i] then return N.cRows[i] end
  local g = Geyser.Gauge:new({ name = "NannyCd" .. i, x = 0, y = 0, width = "100%", height = 10 },
    N.comps.cooldowns.box)
  N.cRows[i] = g
  return g
end

-- running: a glossy fill; ready: a calm tint of its colour with a bright edge, the eye kept for what runs
local function cd_style(g, col, ground, ready, flash)
  local front
  if ready and not flash then
    front = string.format("background-color: %s; border-left: 3px solid %s; border-radius: 3px;",
      hex_mix(ground, col, 0.28), hex_mix(col, "#ffffff", 0.35))
  else
    front = string.format("background-color: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 %s, stop:1 %s);"
      .. " border-radius: 3px;", hex_mix(col, "#ffffff", flash and 0.45 or 0.18), col)
  end
  g.front:setStyleSheet(front)
  g.back:setStyleSheet("background-color: " .. ground .. "; border-radius: 3px;")
  g.text:setStyleSheet("background-color: rgba(0,0,0,0); padding-left: 4px; font-weight: bold;")
end

local function cd_set(g, v, max, text, col, ground, ready)
  if text ~= g.cdText then g.cdText = text ; g:setValue(v, math.max(max, 1), text) end
  -- the ground too: rows are reused by position, and the delight's differs
  local look = col .. "/" .. ground .. (ready and ":ready" or "")
  if look == g.cdCol then return end
  local was = g.cdCol
  g.cdCol = look
  -- a row that was running flashes once as it comes ready
  local flash = ready and type(was) == "string" and not was:find(":ready", 1, true)
  cd_style(g, col, ground, ready, flash)
  if flash and type(tempTimer) == "function" then
    tempTimer(0.7, function() if g.cdCol == look then pcall(cd_style, g, col, ground, true) end end)
  end
end

-- A bar per cooldown, filling as it recharges: full when ready.
function N.draw_cooldowns()
  if not (N.comps.cooldowns and N.tStored) then return end
  local now, n = getEpoch(), 0
  -- buffs, then the Strigoi's cooldowns, then the tome's; a gap where the group changes
  local group = {}
  for _, k in ipairs(strigoi_buffs()) do n = n + 1 ; group[n] = 1 ; cd_set(cd_row(n), sbuff_bar(k, now)) end
  for _, k in ipairs(strigoi_cds()) do n = n + 1 ; group[n] = 2 ; cd_set(cd_row(n), strigoi_bar(k, now)) end
  for _, w in ipairs(tome_bars()) do n = n + 1 ; group[n] = 3 ; cd_set(cd_row(n), tome_bar(w, now)) end
  if delight_shown() then n = n + 1 ; group[n] = 4 ; cd_set(cd_row(n), delight_bar(now)) end
  N.cdGroup = group
  local stored = TM.stored == "?" and "a spell" or TM.stored
  local head = "<span style='color:#e0b64a; font-size:8pt; font-weight:bold;'>STORED</span>&nbsp;&nbsp;"
    .. (stored and ("<b>" .. esc(stored) .. "</b>") or "<span style='color:#7a7490;'>nothing</span>")
  if head ~= N.tHead then N.tHead = head ; N.tStored:echo(head) end
  local shape = n .. tostring(tome_used()) .. table.concat(group)
  if shape ~= N.cdShape then N.cdShape, N.cdShown = shape, n ; N.relayout() end
end

local function build_cooldowns(box)
  N.tStored = Geyser.Label:new({ name = "NannyTomeStored", x = 0, y = 0, width = "100%", height = 10 }, box)
  N.tStored:setStyleSheet("background-color: #16131f; color: #e6e0f0; padding-left: 6px; border-radius: 3px; "
    .. "qproperty-alignment: 'AlignLeft | AlignVCenter';")
end

local function fit_cooldowns(_, h)
  if not N.tStored then return end
  local row, rows = guild_dims(), {}
  if tome_used() then rows[1] = { N.tStored, row - 2, row }
  else pcall(function() N.tStored:hide() end) end
  for i, g in ipairs(N.cRows) do
    if i <= (N.cdShown or 0) then
      local next_g = (N.cdGroup or {})[i + 1]
      rows[#rows + 1] = { g, row - 2, row + ((next_g and next_g ~= N.cdGroup[i]) and CD_GAP or 0) }
    else pcall(function() g:hide() end) end
  end
  fit_rows(h, rows)
end

function N.tome_cmd(rest)
  local verb, word = rest:match("^(%S+)%s*(.-)%s*$")
  word = (word or ""):lower()
  if verb == "relearn" then
    local any_spell = false
    for w, s in pairs(TM.spells) do
      if word == "" or w == word then s.lo, any_spell = nil, true end
    end
    if not any_spell then say("no bar called '" .. word .. "'.") return end
    tome_save()
    N.draw_cooldowns()
    say((word == "" and "every spell" or word) .. ": try it early, the bar will say maybe from the release.")
    return
  elseif verb == "forget" and word ~= "" then
    if not TM.spells[word] then say("no bar called '" .. word .. "'.") return end
    TM.spells[word], TM.on[word], TM.hidden[word] = nil, nil, nil
    probe_stop(word)
    tome_save()
    N.draw_cooldowns()
    say("forgot " .. word .. ".")
    return
  elseif (verb == "hide" or verb == "show") and word ~= "" then
    if not TM.spells[word] then say("no spell called '" .. word .. "' has been chanted.") return end
    TM.hidden[word] = verb == "hide" or nil
    tome_save()
    N.draw_cooldowns()
    say(word .. (verb == "hide" and " hidden; what was learned is kept. 'nanny tome show " .. word .. "' brings it back."
      or " shown again."))
    return
  elseif verb == "probe" and word ~= "" then
    if word == "off" then
      for w in pairs(TM.probe) do probe_stop(w) end
      say("probing stopped.")
      return
    end
    if learned(TM.spells[word]) then say(word .. " is already learned; 'nanny tome relearn " .. word .. "' first.") return end
    probe_start(word)
    say("probing " .. word .. ": after you release it, it is chanted every " .. PROBE_EVERY .. " seconds until a chant"
      .. " works, never while a spell is stored. It stops once the cooldown is known; 'nanny tome probe off' stops it now.")
    return
  end
  say("stored: " .. tostring(TM.stored or "nothing") .. ". 'nanny help tome' for the commands.")
  for _, w in ipairs(tome_names()) do
    local s = TM.spells[w]
    say(w .. ": " .. (s.hi and ("at most " .. s.hi .. "s") or "no upper limit yet") ..
      (s.lo and (", more than " .. s.lo .. "s") or "") ..
      ((s.cd or s.lo) and "" or ", never refused so no bar") ..
      (TM.hidden[w] and ", hidden" or "") .. (TM.probe[w] and ", probing" or ""))
  end
end

function N.delight_cmd(rest)
  local verb = (rest or ""):match("^(%S*)")
  if verb == "hide" or verb == "show" then
    DL.hidden = verb == "hide" or nil
    delight_save()
    N.draw_cooldowns()
    say("the turkish delight bar is " .. (DL.hidden and "hidden; what was learned is kept." or "shown."))
    return
  elseif verb == "forget" then
    DL.last, DL.lo, DL.hi, DL.bites = nil, nil, nil, {}
    delight_save()
    N.draw_cooldowns()
    say("forgot all about the turkish delight.")
    return
  end
  if not DL.last then say("no bite of turkish delight seen yet.") return end
  local e = getEpoch() - DL.last
  say("last bite " .. dur(e) .. " ago. Cooldown: " .. (DL.lo and ("more than " .. dur(DL.lo)) or "never refused yet")
    .. (DL.hi and (", at most " .. dur(DL.hi)) or "") .. ".")
  local h = heal_text(N.delight_guess(e))
  if h then say("a bite now would heal " .. h .. ".") end
  for i = math.max(1, #DL.bites - 9), #DL.bites do
    local b = DL.bites[i]
    say(string.format("  after %s: %d%s", dur(b.e), b.heal, b.exact and "" or " or more"))
  end
end

-- The rotation strip, made on first use: a reload keeps the pane built by the copy before it.
local function rot_row()
  if not N.gRot then
    N.gRot = Geyser.Label:new({ name = "NannyGuildRot", x = 0, y = 0, width = "100%", height = 10 },
      N.comps.guild.box)
    N.gRot:setStyleSheet("background-color: #1a1a24; color: #d0d0d0; padding-left: 6px; "
      .. "qproperty-alignment: 'AlignLeft | AlignVCenter';")
    N.gRot:setClickCallback(function(ev) N.rot_click(ev) end)
    N.rot_draw()
  end
  return N.gRot
end

local function fit_guild(w, h)
  if not N.gTxt then return end
  N.gW, N.gH = w, h
  local row = guild_dims()
  local strigoi = { N.gGp, N.gWasp, rot_row() }
  local rows = { { N.gHead, row - 2, row } }
  if TEXT_GUILDS[N.guildName] then
    local all = { N.gBark }
    for _, list in ipairs({ strigoi, N.gPetRows }) do
      for _, gg in ipairs(list) do all[#all + 1] = gg end
    end
    for _, gg in pairs(all) do pcall(function() gg:hide() end) end
  elseif N.GP_GUILDS[N.guildName] then
    rows[#rows + 1] = { N.gGp, row - 2, row }
    local all = { N.gBark, N.gWasp, rot_row() }
    for _, gg in ipairs(N.gPetRows) do all[#all + 1] = gg end
    for _, gg in pairs(all) do pcall(function() gg:hide() end) end
  elseif BAR_GUILDS[N.guildName] then
    for _, gg in ipairs(strigoi) do pcall(function() gg:hide() end) end
    for i, r in ipairs(N.gPetRows) do
      if i <= (N.gPetsShown or 0) then rows[#rows + 1] = { r, row - 2, row }
      else pcall(function() r:hide() end) end
    end
    if N.gBark then
      if N.guildName == "Druid" then rows[#rows + 1] = { N.gBark, row - 2, row }
      else pcall(function() N.gBark:hide() end) end
    end
  else
    for _, r in ipairs(N.gPetRows) do pcall(function() r:hide() end) end
    if N.gBark then pcall(function() N.gBark:hide() end) end
    for _, gg in ipairs(strigoi) do rows[#rows + 1] = { gg, row - 2, row } end
  end
  fit_rows(h, rows, N.gTxt)
end

local function list(t, empty)
  if type(t) ~= "table" or #t == 0 then return empty end
  local out = {}
  for i, x in ipairs(t) do out[i] = esc(type(x) == "table" and json(x) or x) end
  return table.concat(out, " &#183; ")
end

-- soultick as total, per beat and per combat beat; older games sent the beat counts instead
function N.soultick(sk)
  if type(sk) ~= "table" then return 0, nil, nil end
  if sk.total ~= nil then
    return tonumber(sk.total) or 0, tonumber(sk.per_heartbeat), tonumber(sk.per_combat_heartbeat)
  end
  local gp, hb, chb = tonumber(sk.guild_points) or 0, tonumber(sk.hb) or 0, tonumber(sk.combat_hb) or 0
  return gp, hb > 0 and gp / hb or nil, chb > 0 and gp / chb or nil
end

-- a stat word as its step on the game's scale ("crippled" is -5), its colour and
-- step; nil for a number, the word itself for one off the scale
N.STAT_SCALE = { crippled = -5, impaired = -4, weakened = -3, diminished = -2, hindered = -1, normal = 0,
                 boosted = 1, enhanced = 2, augmented = 3, empowered = 4, exceptional = 5 }
function N.stat_word(w)
  if type(w) ~= "string" or tonumber(w) then return nil end
  local n = N.STAT_SCALE[w:lower()]
  if not n then return esc(w), "#8a8496", 0 end
  if n == 0 then return "0", "#8a8496", 0 end
  return (n > 0 and "+" or "&#8722;") .. math.abs(n), n > 0 and "#a8e0a0" or "#f0a8a0", n
end

N.gd = N.gd or {}
function N.guild(name, v)
  if type(v) ~= "table" then return end
  local gname = name:match("^Guild%.(.+)$") or name
  if gname ~= N.guildName then
    N.gd, N.guildName = {}, gname
    N.draw_cooldowns()                 -- another guild's bars must not stay on the card
    N.relayout()                       -- first message (or a new guild): place the pane, retitle it
  end
  -- Owl is Guild.Druid.Owl's own message, kept under Guild.Druid by Mudlet
  for k, val in pairs(v) do if k ~= "Owl" then N.gd[k] = val end end
  if gname == "Strigoi" then N.track_cooldowns(v.active) end
  local g = N.gd
  if gname == "Vampire" then N.blood(g.bp, g.maxbp) end
  restyle()
  if not N.gTxt then return end
  if N.guildName == "Vampire" then return N.render_vampire(g) end
  if N.guildName == "Vikings" and N.render_vikings then return N.render_vikings(g) end
  if N.guildName == "Khorne" and N.render_khorne then return N.render_khorne(g) end
  if N.guildName == "Dark" and N.render_dark then return N.render_dark(g) end
  if N.guildName == "Druid" then return N.render_druid(g) end
  if N.guildName == "Alchemy" then return N.render_alchemy(g) end
  local pana = N.pana_html()
  N.gHead:echo(string.format("<b>Level %s</b> &#183; %s%s",
    esc(g.level or "?"), esc(g.form or "?"), pana and ("&nbsp;&nbsp;" .. pana) or ""))
  -- toward the next level, at the costs 'foresee' prints
  local pts = tonumber(g.points)
  local done, whole, words
  if type(N.foresee) == "table" then done, whole, words = N.foresee.progress(g.level, pts, g.next) end
  if done then N.gGp:setValue(math.max(done, 0), math.max(whole, 1), words)
  elseif pts then N.gGp:setValue(1, 1, "GP " .. commas(pts)) end
  local w = type(g.wasp) == "table" and g.wasp
  if w and tonumber(w.out) == 1 then
    N.gWasp:setValue(tonumber(w.hp) or 0, 100, "Wasp  " .. tostring(w.hp or "?") .. "%")
  else
    N.gWasp:setValue(0, 1, "Wasp: not out")
  end
  N.draw_cooldowns()
  -- Char.Status sends the base stats; the guild its change in words
  local function stat(k)
    local word, col = N.stat_word(g[k])
    return (tonumber(N.st[k]) and (tostring(N.st[k]) .. " ") or "") ..
      string.format("<span style='color:%s;'>%s</span>", col or "#9a93b0", word or "?")
  end
  local sk = type(g.soultick) == "table" and g.soultick or {}
  -- growth since the soulmark as the game's 'soultick' shows it: total, then per (combat) beat
  local gp, per, perc = N.soultick(sk)
  local tick = commas(gp) .. " gp"
  if per and per > 0 then tick = tick .. " &#183; " .. commas(math.floor(per)) .. " per beat" end
  if perc and perc > 0 then tick = tick .. " &#183; " .. commas(math.floor(perc)) .. " per combat beat" end
  -- at a heartbeat of about 2 s: 1800 beats an hour
  local gph = (per and per > 0) and per_hour(per * 1800) or "..."
  local H = "color:#e0b64a; font-weight:bold;"
  N.gTxt:echo(string.format(
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    "<tr><td style='%s'>Soultick</td><td>%s</td></tr>" ..
    "<tr><td style='%s'>GP/hr</td><td style='color:#b8a6e6;'>%s</td></tr>" ..
    "</table>" ..
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt; color:#dddddd;'>" ..
    "<tr><td style='%s'>Str</td><td align='right'>%s</td><td width='16'></td><td style='%s'>Int</td><td align='right'>%s</td></tr>" ..
    "<tr><td style='%s'>Dex</td><td align='right'>%s</td><td></td><td style='%s'>Con</td><td align='right'>%s</td></tr>" ..
    "</table>",
    H, tick, H, gph,
    H, stat("str"), H, stat("int"), H, stat("dex"), H, stat("con")))
end

-- A buff as a tag: lit while on, amber while it is about to wear off, dim when off.
local function tag(name, on, fading)
  local c = (fading and "#e0a030") or (on and "#70c070") or "#555555"
  return string.format("<span style='color:%s;%s'>%s</span>", c, on and " font-weight:bold;" or "", name)
end

local DRUID_SHOWN = { arch_druid = true }   -- the arch tag among the buffs

-- Guild.Druid: level, points, tree, arch (whether you are the arch druid now), harmony,
-- staff {held, wielded, fireflies}, wand {held}, barkskin {on, shimmering}, pets, effects.
-- The spells stored in the wand, from 'help druids gmcp' (shape not yet seen): any list or
-- mapping under wand but "held", as names, or "name xN" for counts.
local function wand_spells(w)
  local out = {}
  for k, val in pairs(w) do
    if k ~= "held" then
      if type(val) == "table" then
        if #val > 0 then
          for _, s in ipairs(val) do out[#out + 1] = esc(type(s) == "table" and json(s) or s) end
        else
          for name, n in pairs(val) do
            out[#out + 1] = esc(name) .. ((tonumber(n) or 1) > 1 and (" &#215;" .. n) or "")
          end
        end
      elseif type(k) == "number" then out[#out + 1] = esc(val)
      else out[#out + 1] = esc(k) .. " " .. esc(val) end
    end
  end
  table.sort(out)
  return out
end

function N.render_druid(g)
  -- an Elder is also sent gexp (percent) and place (among all druids by guild points)
  local head = (g.level ~= nil and ("<b>Level " .. esc(g.level) .. "</b> &#183; ") or "")
    .. "<b>" .. esc(g.tree or "?") .. "</b>"
  if g.gexp ~= nil then head = head .. " &#183; gexp " .. esc(tostring(g.gexp):gsub("%%$", "")) .. "%" end
  if g.place ~= nil then head = head .. " &#183; #" .. esc(g.place) end
  N.gHead:echo(head)
  local pets = type(g.pets) == "table" and g.pets or {}
  local max = bars_max()
  if max ~= N.gPetsMax then N.gPetsMax = max ; N.relayout() end   -- room for another pet row
  for i = 1, math.min(#pets, max) do
    local p, row = pets[i], pet_row(i)
    local hp = math.max(0, math.min(tonumber(p.hp) or 0, 100))
    row:setValue(hp, 100, esc(p.name or "?") .. "  " .. hp .. "%" ..
      (tonumber(p.here) == 1 and "" or "  (away)"))
  end
  if N.gPetsShown ~= math.min(#pets, max) then
    N.gPetsShown = math.min(#pets, max)
    if N.gW then fit_guild(N.gW, N.gH) end
  end
  local bk = type(g.barkskin) == "table" and g.barkskin or {}
  N.buffs.update(tonumber(bk.on) == 1 and { barkskin = true } or {})
  N.draw_bark()
  local st = type(g.staff) == "table" and g.staff or {}
  local hm = tonumber(g.harmony) or 0
  local staff = tonumber(st.wielded) == 1 and "staff (wielded)" or (tonumber(st.held) == 1 and "staff" or nil)
  local gear = {}
  gear[#gear + 1] = staff and tag(staff, true) or tag("no staff", false)
  local wand = type(g.wand) == "table" and g.wand or {}
  if tonumber(wand.held) == 1 then
    local spells = wand_spells(wand)
    gear[#gear + 1] = tag("wand", true) .. (#spells > 0 and (": " .. table.concat(spells, ", ")) or "")
  else
    gear[#gear + 1] = tag("no wand", false)
  end
  local buffs = {
    tag("arch", tonumber(g.arch) == 1),
    tag("fireflies", tonumber(st.fireflies) == 1),
    tag(hm > 1 and ("harmony " .. hm) or "harmony", hm > 0),
  }
  local H = "color:#e0b64a; font-weight:bold;"
  -- effects the pane already shows elsewhere
  local fx = {}
  for _, e in ipairs(type(g.effects) == "table" and g.effects or {}) do
    if not DRUID_SHOWN[e] then fx[#fx + 1] = e end
  end
  fx = list(fx, nil)
  N.gTxt:echo(string.format(
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    (g.points ~= nil and "<tr><td style='%s'>Points</td><td>%s</td></tr>" or "%s%s") ..
    "<tr><td style='%s'>Buffs</td><td>%s</td></tr>" ..
    "<tr><td style='%s'>Gear</td><td>%s</td></tr>" ..
    "<tr><td style='%s'>Pets</td><td>%d/%d</td></tr>" ..
    (fx and "<tr><td style='%s'>Effects</td><td>%s</td></tr>" or "%s%s") ..
    "</table>",
    g.points ~= nil and H or "", g.points ~= nil and commas(tonumber(g.points) or 0) or "",
    H, table.concat(buffs, " &#183; "),
    H, table.concat(gear, " &#183; "),
    H, #pets, max,
    fx and H or "", fx or ""))
end

-- Guild.Vampire, from 'help vampire_gmcp' (no live payload seen yet): bp, maxbp (into the
-- vitals bar), gen, potency, age (online, in minutes), veil, celerity, toggles (bpinfo,
-- autosuck, shape, wimpy in BP with 0 off, and for the eldest hide shape). A flag may come as
-- 1/0, true/false or "on"/"off"; toggles as a mapping or as a list of what is on. Anything
-- else is shown as it comes, so a field the help does not name is still seen.
local function flag(x)
  if type(x) == "boolean" then return x end
  if type(x) == "number" then return x ~= 0 end
  local s = tostring(x or ""):lower()
  return s == "1" or s == "on" or s == "yes" or s == "true"
end
local function age_text(m)
  m = tonumber(m)
  if not m then return nil end
  local d, h = math.floor(m / 1440), math.floor(m % 1440 / 60)
  if d > 0 then return d .. "d " .. h .. "h" end
  return h > 0 and (h .. "h " .. math.floor(m % 60) .. "m") or (math.floor(m) .. "m")
end
local VAMP_KNOWN = { bp = true, maxbp = true, gen = true, potency = true, age = true, blood_age = true,
  veil = true, celerity = true, potence = true, toggles = true }
local TOGGLE_ORDER = { "bpinfo", "autosuck", "shape", "wimpy", "hideshape" }

local function vampire_toggles(t)
  if type(t) ~= "table" then return nil end
  local out, byKey = {}, {}
  if #t > 0 then                                     -- a list of what is on
    for _, x in ipairs(t) do out[#out + 1] = tag(esc(x), true) end
    return table.concat(out, " &#183; ")
  end
  for k, val in pairs(t) do byKey[tostring(k):lower():gsub("[^%w]", "")] = { k, val } end
  local function one(key)
    local e = byKey[key]
    if not e then return end
    byKey[key] = nil
    local name, val = tostring(e[1]):gsub("_", " "), e[2]
    if key == "wimpy" then
      local n = tonumber(val) or 0
      out[#out + 1] = tag(n > 0 and ("wimpy " .. n .. " bp") or "wimpy off", n > 0)
    else
      out[#out + 1] = tag(esc(name), flag(val))
    end
  end
  for _, key in ipairs(TOGGLE_ORDER) do one(key) end
  local rest = {}
  for key in pairs(byKey) do rest[#rest + 1] = key end
  table.sort(rest)
  for _, key in ipairs(rest) do one(key) end
  return #out > 0 and table.concat(out, " &#183; ") or nil
end

function N.render_vampire(g)
  local head = { "<b>" .. (g.gen ~= nil and ("Gen " .. esc(g.gen)) or "Vampire") .. "</b>" }
  if tonumber(g.bp) then head[#head + 1] = esc(g.bp) .. "/" .. esc(g.maxbp or "?") .. " BP" end
  local age = age_text(g.age)
  if age then head[#head + 1] = "<span style='color:#9a93b0;'>age " .. age .. "</span>" end
  N.gHead:echo(table.concat(head, " &#183; "))
  local H = "color:#e0b64a; font-weight:bold;"
  local pw = { tag("veil", flag(g.veil)), tag("celerity", flag(g.celerity)) }
  if g.potence ~= nil then pw[#pw + 1] = tag("potence", flag(g.potence)) end
  local rows = {
    string.format("<tr><td style='%s'>Powers</td><td>%s</td></tr>", H, table.concat(pw, " &#183; ")),
  }
  -- potency and blood age come as the sentences 'score' prints
  for _, x in ipairs({ { "Potency", g.potency }, { "Blood", g.blood_age } }) do
    if (x[2] or "") ~= "" then
      rows[#rows + 1] = string.format("<tr><td style='%s'>%s</td><td style='color:#9a93b0;'>%s</td></tr>", H, x[1], esc(x[2]))
    end
  end
  local tg = vampire_toggles(g.toggles)
  if tg then rows[#rows + 1] = string.format("<tr><td style='%s'>Toggles</td><td>%s</td></tr>", H, tg) end
  local other = {}
  for k, val in pairs(g) do
    if not VAMP_KNOWN[k] then other[#other + 1] = esc(k) .. " " .. esc(type(val) == "table" and json(val) or val) end
  end
  table.sort(other)
  if #other > 0 then
    rows[#rows + 1] = string.format("<tr><td style='%s'>Other</td><td>%s</td></tr>", H, table.concat(other, " &#183; "))
  end
  N.gTxt:echo("<table width='100%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    table.concat(rows) .. "</table>")
end

local function cap(s) s = tostring(s or "?") ; return s:sub(1, 1):upper() .. s:sub(2) end

-- Guild.Alchemy: materials {earth, wind, water, metal, mercury}, concoctions {name = count} in
-- concoction_slots {max, held}, and minions {name = {state "out"|"packed"|"none", hp, and when out
-- follow, here, fighting, foe, chore, guiding, camp}}, at most slots.max of them out.
function N.render_alchemy(g)
  local sl = type(g.slots) == "table" and g.slots or {}
  local cs = type(g.concoction_slots) == "table" and g.concoction_slots or {}
  local mins = type(g.minions) == "table" and g.minions or {}
  local max = bars_max()
  -- a new slot, or a minion packed or called out, changes the pane's height
  if max ~= N.gPetsMax or packed_count() ~= N.gPackedN then
    N.gPetsMax, N.gPackedN = max, packed_count()
    N.relayout()
  end
  N.gHead:echo(string.format("<b>Slots %s/%s</b> &#183; Held %s/%s",
    esc(sl.out or 0), esc(sl.max or "?"), esc(cs.held or 0), esc(cs.max or "?")))
  local names = {}
  for nm in pairs(mins) do names[#names + 1] = nm end
  table.sort(names)
  local shown, packed = 0, {}
  for _, nm in ipairs(names) do
    local m = type(mins[nm]) == "table" and mins[nm] or {}
    if m.state == "out" and shown < max then
      shown = shown + 1
      local hp = math.max(0, math.min(tonumber(m.hp) or 0, 100))
      local doing = (tonumber(m.fighting) == 1 and ("  fighting " .. esc(m.foe ~= "" and m.foe or "?")))
        or ((m.chore or "") ~= "" and ("  " .. esc(m.chore))) or ""
      pet_row(shown):setValue(hp, 100, cap(nm) .. "  " .. hp .. "%" .. doing ..
        (tonumber(m.here) == 0 and "  (away)" or "") .. (tonumber(m.follow) == 0 and "  (staying)" or ""))
    elseif m.state == "packed" then
      packed[#packed + 1] = { nm, math.max(0, math.min(tonumber(m.hp) or 0, 100)) }
    end
  end
  if N.gPetsShown ~= shown then
    N.gPetsShown = shown
    if N.gW then fit_guild(N.gW, N.gH) end
  end
  local mt = type(g.materials) == "table" and g.materials or {}
  local function mat(k) return commas(tonumber(mt[k]) or 0) end
  local pots = {}
  for nm, n in pairs(type(g.concoctions) == "table" and g.concoctions or {}) do
    pots[#pots + 1] = esc(nm) .. " &#215;" .. esc(n)
  end
  table.sort(pots)
  local H = "color:#e0b64a; font-weight:bold;"
  -- the packed minions two to a line, HP amber below 75% and red below 40%
  local function cell(p)
    if not p then return "<td></td><td></td>" end
    local c = (p[2] < 40 and "#d06060") or (p[2] < 75 and "#e0a030") or "#dddddd"
    return string.format("<td>%s</td><td align='right' style='color:%s;'>%d%%</td>", esc(p[1]), c, p[2])
  end
  local prow = {}
  for i = 1, #packed, 2 do
    prow[#prow + 1] = string.format("<tr><td style='%s'>%s</td>%s<td width='16'></td>%s</tr>",
      H, i == 1 and "Packed" or "", cell(packed[i]), cell(packed[i + 1]))
  end
  if #prow == 0 then prow[1] = string.format("<tr><td style='%s'>Packed</td><td>none</td></tr>", H) end
  N.gTxt:echo(string.format(
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt; color:#dddddd;'>" ..
    "<tr><td style='%s'>Earth</td><td align='right'>%s</td><td width='16'></td><td style='%s'>Wind</td><td align='right'>%s</td></tr>" ..
    "<tr><td style='%s'>Water</td><td align='right'>%s</td><td></td><td style='%s'>Metal</td><td align='right'>%s</td></tr>" ..
    "<tr><td style='%s'>Mercury</td><td align='right'>%s</td><td></td><td></td><td></td></tr>" ..
    "</table>" ..
    -- the varying rows last, so their wrap moves nothing above them
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt;'>" ..
    "<tr><td style='%s'>Concoctions</td><td>%s</td></tr>" ..
    "</table>" ..
    "<table width='100%%' cellspacing='0' cellpadding='1' style='font-size:10pt; color:#dddddd;'>" ..
    "%s</table>",
    H, mat("earth"), H, mat("wind"), H, mat("water"), H, mat("metal"), H, mat("mercury"),
    H, #pots > 0 and table.concat(pots, " &#183; ") or "none", table.concat(prow)))
end

-- ================= Strigoi power rotation =========================================
-- One power at a time, only with a foe: the next one goes out when the last shows up in the
-- stack, or the game refuses it. Variants, mode and key are kept in the profile.

local ROT_WAIT, ROT_SOON, ROT_PAUSE, ROT_BLOCK, ROT_STALE, ROT_ANSWER = 3, 3, 1, 10, 10, 1
local ROT_REFUSED = "^(?:</?[a-z_]+>|> )*(The power cannot take hold again while"
  .. "|You call upon the shadows, but the curse"
  .. "|You are mentally weak to do that\\."
  .. "|Something far powerful than you won't allow that so fast\\."
  .. "|You are busy\\.)"

N.rot = N.rot or {}
local R = N.rot
local function rot_file() return getMudletHomeDir() .. "/nanny_rotation.lua" end
if not R.saved then
  R.saved = {}
  if type(table.load) == "function" then pcall(table.load, rot_file(), R.saved) end
  R.saved.variants = R.saved.variants or {}
  R.saved.mode = R.saved.mode or "off"
end
R.saved.openers = R.saved.openers or {}
local function rot_save()
  if type(table.save) == "function" then pcall(table.save, rot_file(), R.saved) end
end
-- once: the harvest lengths learned while the game's data ended each harvest early
if not R.saved.harvestRelearn then
  N.sbuffs.learned.harvest = nil
  if N.sbuffs.save then N.sbuffs.save() end
  R.saved.harvestRelearn = true
  rot_save()
end

local function rot_clear()
  R.soon, R.passed, R.capped, R.blocked, R.holdUntil, R.note = 0, 0, false, nil, nil, nil
end
if R.soon == nil then rot_clear() end
R.i = R.i or 1

local function rot_list() return R.saved.variants[R.saved.current or ""] or {} end
local function rot_step()
  R.i = R.i % math.max(#rot_list(), 1) + 1
  R.soon = 0
end
local function first_word(s) return tostring(s):lower():match("^%s*(%S+)") or "" end
local function copy_list(t)
  local out = {}
  for i, x in ipairs(type(t) == "table" and t or {}) do out[i] = x end
  return out
end

-- What was pushed onto a first-in-first-out stack between two looks at it.
local function stack_new(old, new)
  for k = 0, #old do
    local same = true
    for j = 1, math.min(#old - k, #new) do
      if old[k + j] ~= new[j] then same = false ; break end
    end
    if same then
      local out = {}
      for j = #old - k + 1, #new do out[#out + 1] = new[j] end
      return out
    end
  end
end

-- the rotation in a line: mode, list, and what goes out next (or why nothing does)
function N.rot_html()
  local S, list = R.saved, rot_list()
  if #list == 0 then return "<span style='color:#777777;'>Rotation: none set. 'nanny rot' for how.</span>" end
  local COL = { off = "#777777", key = "#e0b64a", auto = "#70c070" }
  local detail
  if R.blocked then detail = "<span style='color:#d06060;'>blocked: " .. esc(R.blocked) .. "</span>"
  elseif R.note then detail = "<span style='color:#e0a030;'>" .. esc(R.note) .. "</span>"
  elseif R.pending then detail = "sent: " .. esc(R.pending.cmd)
  else detail = "next: " .. esc(list[(R.i - 1) % #list + 1]) end
  return string.format("<b style='color:%s;'>%s</b> &#183; %s &#183; %s",
    COL[S.mode] or "#777777", S.mode, esc(S.current), detail)
end

function N.rot_draw()
  if N.gRot then N.gRot:echo(N.rot_html()) end
  restyle()
end

local function rot_trace(s)
  if R.trace then cecho("\n<grey>[rot " .. string.format("%.1f", getEpoch() % 1000) .. "] " .. s .. "<reset>\n") end
end

-- the openers of the rotation picked, in order
local function open_list()
  local out = {}
  for c in tostring(R.saved.openers[R.saved.current or ""] or ""):gmatch("[^,]+") do
    c = c:gsub("^%s+", ""):gsub("%s+$", "")
    if c ~= "" then out[#out + 1] = c end
  end
  return out
end
local function is_power(cmd) return N.STRIGOI_ICONS[first_word(cmd)] ~= nil end
-- on cooldown as the guild's "active" list shows it, matched by first word ("shadow_leeches")
local function on_cooldown(cmd)
  local word = first_word(cmd)
  for k in pairs(N.cd and N.cd.on or {}) do
    if tostring(k):lower():match("^[^_%s]+") == word then return true end
  end
  return false
end
local function in_stack(cmd)
  local word = first_word(cmd)
  for _, x in ipairs(copy_list(N.gd.stack)) do
    if first_word(x) == word then return true end
  end
  return false
end

-- A curse the openers start fights with is kept for the next foe when this one will not live
-- through much of it: below ROT_KEEP_HP, by the pace of the fight so far. Any power whose timer
-- still runs on this foe waits too.
local ROT_KEEP_HP, ROT_KEEP_SHARE = 80, 0.5
local function rot_held(cmd)
  if not is_power(cmd) then return false end
  local word = first_word(cmd)
  if N.tm and N.tm[word] then return true, "still on the foe" end
  local opening = false
  for _, c in ipairs(open_list()) do if first_word(c) == word then opening = true end end
  local f = R.fight
  if not opening or not (f and f.hp) or f.hp >= ROT_KEEP_HP then return false end
  local dt, lost = getEpoch() - f.t0, f.hp0 - f.hp
  if dt <= 0 or lost <= 0 then return false end
  local len = N.timer_len and N.timer_len(word)
  if not len then return true, "kept for the next foe" end
  local left = f.hp * dt / lost
  if left < ROT_KEEP_SHARE * len then
    return true, string.format("kept: ~%ds left of the foe, %ds curse", math.floor(left), len)
  end
  return false
end

local function rot_go()
  local list = rot_list()
  if N.guildName ~= "Strigoi" or R.saved.mode == "off" or not R.foe or R.pending or #list == 0 then return end
  if R.holdUntil and getEpoch() < R.holdUntil then return end
  R.holdUntil = nil
  R.i = (R.i - 1) % #list + 1
  -- a new foe: the openers first in their order, a Strigoi power only if the stack lacks it
  local cmd, opener, ops = nil, false, open_list()
  while R.openAt and R.openAt <= #ops do
    local c = ops[R.openAt]
    if not (is_power(c) and (in_stack(c) or on_cooldown(c))) then cmd, opener = c, true ; break end
    rot_trace("skip opener " .. c .. (is_power(c) and in_stack(c) and ": in the stack" or ": on cooldown"))
    R.openAt = R.openAt + 1
  end
  if not cmd then
    R.openAt = nil
    -- never the same power twice running, even when it is the only one the game will take
    if #list > 1 and list[R.i] == R.last then rot_step() end
    -- past the powers held back; if every one is, the first goes anyway
    local start = R.i
    for _ = 1, #list do
      local held, why = rot_held(list[R.i])
      if not held then break end
      rot_trace("skip " .. list[R.i] .. ": " .. why)
      rot_step()
      if #list > 1 and list[R.i] == R.last then rot_step() end
    end
    if rot_held(list[R.i]) then R.i = start end
    cmd = list[R.i]
  end
  -- not a power: the stack never shows it, so the next message ends its wait
  R.pending = { cmd = cmd, word = first_word(cmd), stack = copy_list(N.gd.stack), beats = 0, t = getEpoch(),
                opener = opener, free = opener and not is_power(cmd) }
  send(cmd, false)
  rot_trace("sent: " .. cmd)
  N.rot_draw()
end
local function rot_auto() if R.saved.mode == "auto" then rot_go() end end

-- The power out is done with, whether or not the stack ever showed it.
local function rot_done()
  local p = R.pending
  R.last, R.pending = p.cmd, nil
  if p.opener then R.soon, R.openAt = 0, R.openAt and R.openAt + 1 else rot_step() end
end

local function rot_no_reply()
  rot_trace("no reply: " .. R.pending.cmd)
  R.note = "no reply: " .. R.pending.cmd
  rot_done()
end

-- How many refusals make a whole pass: the last power is not tried again.
local function rot_pass_len()
  local list = rot_list()
  for _, c in ipairs(list) do
    if c == R.last and #list > 1 then return #list - 1 end
  end
  return #list
end

-- A Guild.Strigoi message: did the power land? It shows a message after the SP is spent, so
-- silence is only given up on after several, or a power still landing would be sent twice.
function N.rot_guild(v)
  local p = R.pending
  if not p then return rot_auto() end
  if p.free then
    rot_done()
    rot_auto()
    return N.rot_draw()
  end
  if type(v.stack) == "table" then
    local fresh = stack_new(p.stack, v.stack)
    p.stack = copy_list(v.stack)
    for _, x in ipairs(fresh) do
      rot_trace("stack got: " .. tostring(x) .. " (waiting for " .. p.cmd .. ")")
      if first_word(x) == p.word then
        rot_clear()
        rot_done()
        rot_auto()
        return N.rot_draw()
      end
    end
  end
  p.beats = p.beats + 1
  if p.beats >= ROT_WAIT then rot_no_reply() ; rot_auto() end
  N.rot_draw()
end

-- Char.Vitals: a power that lands spends SP, a beat before the stack would show it. A drop
-- after the send ends the wait; the game no longer sends the stack at all.
function N.rot_vitals(v)
  local sp = type(v) == "table" and tonumber(v.sp)
  if not sp then return end
  local last, p = R.lastSp, R.pending
  R.lastSp = sp
  if not (p and last and sp < last) or p.free then return end
  rot_trace("SP " .. last .. " -> " .. sp .. ": " .. p.cmd .. " landed")
  rot_clear()
  rot_done()
  -- the next goes at the next beat: sent at once, the game is still busy with this one
  N.rot_draw()
end

-- Hides the rest of a wrapped sentence (at most three lines in all), then a bare prompt.
local function hide_tail(done, n)
  tempLineTrigger(1, 1, function()
    if done then
      if line:match("^>%s*$") then deleteLine() end
    else
      deleteLine()
      hide_tail(n >= 2 or line:match("%.%s*$") ~= nil, n + 1)
    end
  end)
end

-- too soon, or still busy with the last: the same command again at the next beat
function N.rot_soon(text)
  return text:find("^Something") or text:find("^You are busy")
end

-- "Too soon" also means a room without magic: a few tries on one power, then the rest get one
-- each, and a whole list of refusals after that stops hiding the line and slows to a probe.
function N.rot_refusal(text)
  if not R.pending then return end
  -- it answers what the player just typed, and the power out may yet land
  if R.typedAt and getEpoch() - R.typedAt < ROT_ANSWER then
    rot_trace("not ours, just typed: " .. text)
    return
  end
  rot_trace("refused " .. R.pending.cmd .. ": " .. text)
  if not R.blocked then
    deleteLine()
    hide_tail(line:match("%.%s*$") ~= nil, 1)
  end
  local opener = R.pending.opener
  R.pending = nil
  -- an opener is extra: too soon gets the usual retries, anything else drops it for the next
  if opener then
    if N.rot_soon(text) and R.soon + 1 < ROT_SOON then
      R.soon = R.soon + 1
      return N.rot_draw()
    end
    R.soon, R.openAt = 0, R.openAt and R.openAt + 1
    rot_go()
    return N.rot_draw()
  end
  if R.blocked then
    R.holdUntil = getEpoch() + ROT_BLOCK
    rot_step()
    return N.rot_draw()
  end
  local soon = N.rot_soon(text) ~= nil
  if soon and not R.capped then
    R.soon = R.soon + 1
    if R.soon < ROT_SOON then return N.rot_draw() end
    R.capped = true
  end
  R.passed = R.passed + 1
  rot_step()
  if R.passed >= rot_pass_len() then
    if R.capped then R.blocked = text end
    R.holdUntil = getEpoch() + (R.capped and ROT_BLOCK or ROT_PAUSE)
    R.passed, R.capped = 0, false
    return N.rot_draw()
  end
  rot_go()
  N.rot_draw()
end

-- Every command going out, the rotation's own included.
function N.rot_sent(_, cmd)
  cmd = (tostring(cmd or ""):gsub("%s+$", ""))
  if not (R.pending and cmd == R.pending.cmd) then R.typedAt = getEpoch() end
end

-- Char.Foe: no foe stops everything; a new one lifts what the last one blocked.
function N.rot_foe(v)
  local name = type(v) == "table" and v.name ~= "" and v.name or nil
  local hp = name and N.foe_health(v)
  -- the fight's pace: health at its start and now; a healthier one of the same name starts afresh
  if name and name == R.foe and R.fight and hp and hp <= R.fight.hp + 5 then R.fight.hp = hp
  elseif name then R.fight = { t0 = getEpoch(), hp0 = hp or 100, hp = hp or 100 }
  else R.fight = nil end
  if name == R.foe then return end
  R.foe = name
  rot_trace("foe: " .. tostring(name))
  -- a power that killed the foe never reaches the stack in time
  if not name and R.pending then rot_done() end
  R.openAt = name and 1 or nil
  rot_clear()
  rot_auto()
  N.rot_draw()
end

-- the connection dropped: no foe, nothing waiting for an answer, no chant left to try
function N.rot_lost()
  R.foe, R.pending, R.fight, R.openAt, R.lastSp = nil, nil, nil, nil, nil
  rot_clear()
  for w in pairs(TM.probe) do probe_stop(w) end
  N.rot_draw()
end

function N.rot_tick()
  local now = getEpoch()
  if R.pending and now - R.pending.t > ROT_STALE then rot_no_reply() ; N.rot_draw() end
  if R.holdUntil and now >= R.holdUntil then rot_auto() end
end

function N.rot_press()
  if R.saved.mode == "key" then rot_go() end
end

local function rot_mode(m)
  R.saved.mode, R.pending = m, nil
  rot_clear()
  rot_save()
  rot_auto()
  N.rot_draw()
end

local function rot_names()
  local names = {}
  for k in pairs(R.saved.variants) do names[#names + 1] = k end
  table.sort(names)
  return names
end

local function rot_use(name)
  R.saved.current, R.pending, R.i, R.last = name, nil, 1, nil
  rot_clear()
  rot_save()
  N.rot_draw()
end

-- The strip: left click steps the mode, right click the variant.
function N.rot_click(ev)
  if type(ev) == "table" and ev.button == "RightButton" then
    local names = rot_names()
    if #names == 0 then return end
    local at_i = 0
    for i, k in ipairs(names) do if k == R.saved.current then at_i = i end end
    rot_use(names[at_i % #names + 1])
  else
    rot_mode(({ off = "key", key = "auto", auto = "off" })[R.saved.mode] or "off")
  end
end

local function rot_bind()
  if N.rotKey then pcall(killKey, N.rotKey) ; N.rotKey = nil end
  local k = R.saved.key
  if k and type(tempKey) == "function" and type(mudlet) == "table" and mudlet.key and mudlet.key[k] then
    N.rotKey = tempKey(mudlet.key[k], "NannyBasics.rot_press()")
  end
end

function N.rot_cmd(arg)
  local verb, rest = arg:match("^(%S+)%s*(.*)$")
  local S = R.saved
  if verb == "set" then
    local name, cmds = rest:match("^(%S+)%s+(.+)$")
    if not name or name:find(",", 1, true) then
      say("the first word is the rotation's name: nanny rot set <name> <command>, <command>, ...")
      return
    end
    local list = {}
    for c in cmds:gmatch("[^,]+") do
      c = c:gsub("^%s+", ""):gsub("%s+$", "")
      if c ~= "" then list[#list + 1] = c end
    end
    S.variants[name] = list
    rot_use(name)
    say("rotation " .. name .. ": " .. table.concat(list, ", ") .. ".")
  elseif verb == "use" then
    if not S.variants[rest] then say("no rotation called '" .. rest .. "'.") return end
    rot_use(rest)
  elseif verb == "del" then
    if not S.variants[rest] then say("no rotation called '" .. rest .. "'.") return end
    S.variants[rest], S.openers[rest] = nil, nil
    if S.current == rest then rot_use(rot_names()[1]) else rot_save() end
    say("rotation " .. rest .. " deleted.")
  elseif verb == "off" or verb == "key" or verb == "auto" then
    rot_mode(verb)
  elseif verb == "go" then
    N.rot_press()
  elseif verb == "open" then
    if not S.current then say("pick a rotation first.") return end
    if rest == "" then say("usage: nanny rot open <command>, <command>, ...  or nanny rot open off") return end
    S.openers[S.current] = rest ~= "off" and rest or nil
    rot_save()
    say(S.openers[S.current] and ("rotation " .. S.current .. " opens each fight with " ..
        table.concat(open_list(), ", ") .. ", in that order: a Strigoi power only if your stack lacks it, " ..
        "anything else always.") or ("rotation " .. S.current .. ": no opener."))
  elseif verb == "trace" then
    R.trace = not R.trace
    say("rotation trace " .. (R.trace and "on." or "off."))
  elseif verb == "bind" then
    local k = rest:upper()
    if k == "OFF" then S.key = nil
    elseif type(mudlet) == "table" and mudlet.key and mudlet.key[k] then S.key = k
    else say("usage: nanny rot bind <key, such as F5> or nanny rot bind off") return end
    rot_save()
    rot_bind()
    say(S.key and ("key " .. S.key .. " sends the next power while the mode is key.") or "key unbound.")
  else
    say("rotation mode: " .. S.mode .. (S.key and (", key " .. S.key) or "") .. ".")
    for _, k in ipairs(rot_names()) do
      say((k == S.current and "* " or "  ") .. k .. ": " .. table.concat(S.variants[k], ", ") ..
          (S.openers[k] and ("  (opens with " .. S.openers[k] .. ")") or ""))
    end
    say("'nanny rot set <name> <command>, <command>, ...' saves a rotation, 'nanny rot use <name>' " ..
        "picks one, 'nanny rot del <name>' deletes one, 'nanny rot open <command>, <command>, ...' starts " ..
        "each fight with those in order, a Strigoi power only if your stack lacks it ('nanny rot open off' " ..
        "stops that)." ..
        "\n  'nanny rot off|key|auto': auto sends powers on its own during a fight; key sends one " ..
        "for each 'nanny rot go'.\n  'nanny rot bind F5' puts that on a key. On the guild pane's " ..
        "strip, left click steps the mode and right click the rotation.")
  end
end

-- ================= wiring =========================================================

function N.on_event(_, ev)
  local name = ev:gsub("^gmcp%.", "")
  local v = at(name)
  log(name, v)
  if name == "Char.Vitals" then N.vitals(v) ; N.delight_vitals(v) ; N.rot_vitals(v) ; N.cd_vitals(v)
  elseif name == "Char.Foe" then
    if N.foehp then N.foehp.foe(v) end
    N.foe_show(v) ; N.rot_foe(v) ; if N.killfx then N.killfx.foe(v) end
  elseif name == "Comm.Channel.Text" then N.channel(v)
  elseif name == "Char.Status" then
    N.status(v) ; N.status_consume(v)
    if N.foehp then N.foehp.status(v) end
    if N.killfx then N.killfx.status(v) end
  elseif name == "Group.Info" or name == "Party.Info" then N.party(v)
  elseif name == "Guild.Druid.Owl" then N.owl(v)
  elseif N.STRIP_GUILDS[name:match("^Guild%.(.+)$") or ""] then
    N.stripG[name:match("^Guild%.(.+)$")] = type(v) == "table" and v or nil ; restyle()
  elseif N.GUILD_PANES[name:match("^Guild%.(.+)$") or ""] then
    N.guild(name, v)
    if name == "Guild.Strigoi" and type(v) == "table" then N.rot_guild(v) end
  end
end

-- Guild.Druid.Owl: what the owl sees while it watches where the druid is not, "with the line
-- it saw" (shape not yet seen). Into a chat tab of its own, and All.
function N.owl(v)
  local line = type(v) == "string" and v or
    (type(v) == "table" and (v.line or v.text or v.message or v.msg))
  if type(v) == "table" and not line then
    for _, x in pairs(v) do if type(x) == "string" then line = x ; break end end
  end
  if not line then return end
  N.channel({ channel = "Owl", talker = "", text = "[Owl] " .. tostring(line) })
end

function N.hello()
  if type(sendGMCP) ~= "function" then return end
  sendGMCP("Core.Supports.Add " .. yajl.to_string(N.WANT))
end

function N.register()
  for _, id in ipairs(N.handlers or {}) do pcall(killAnonymousEventHandler, id) end
  N.handlers = {}
  for _, e in ipairs(N.EVENTS) do
    N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("gmcp." .. e, N.on_event)
  end
  -- any other package the game sends, into the log only, to see what it holds
  N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("gmcp", function(_, ev)
    local name = tostring(ev or ""):gsub("^gmcp%.", "")
    for _, e in ipairs(N.EVENTS) do
      if name == e or name:sub(1, #e + 1) == e .. "." then return end
    end
    log(name, at(name))
  end)
  N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("sysProtocolEnabled",
    function(_, proto) if proto == "GMCP" then N.hello() end end)
  N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("sysDisconnectionEvent",
    function() N.rot_lost() end)
  -- a new login carries no vials of panaceum
  N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("sysConnectionEvent",
    function() N.pana_login() end)
  -- a pane dropped on another edge needs sizes suited to its new place
  N.handlers[#N.handlers + 1] = registerAnonymousEventHandler("MudletBordersChanged",
    function() N.relayout() end)
  -- resize is handled by the border coordinator, which repositions every owner's panes.
end

-- ================= updating =======================================================
-- 'nanny update' takes the newest package (N.newest says from where). It downloads FIRST and swaps
-- only once it is on disk, so a failed download changes nothing. The swap runs from timers: the alias belongs to the package
-- being removed, but functions and timers live on in the Lua state. Same shape as mapupdate.
N.MPKG_URL = "https://github.com/Mudlet/mudlet-package-repository/raw/refs/heads/main/packages/"
N.RELEASE_URL = "https://api.github.com/repos/NannyMUD/NannyMUD-mudlet/releases/latest"

-- Whether a package of that name is installed (true when Mudlet cannot say).
local function installed(name)
  if type(getPackages) ~= "function" then return true end
  for _, p in ipairs(getPackages() or {}) do if p == name then return true end end
  return false
end

-- the package a file installs as: Mudlet names it after the file
function N.package_of(path)
  return (path or ""):match("([^/\\]+)%.mpackage$") or "NannyBasics"
end

-- Whether the file is a whole package: a zip, down to the record that ends one.
function N.package_whole(path)
  local fh = io.open(path, "rb")
  local s = fh and fh:read("*a") or ""
  if fh then fh:close() end
  return s:sub(1, 4) == "PK\3\4" and s:sub(-1024):find("PK\5\6", 1, true) ~= nil
end

function N.update_swap(path)
  if N._updBusy then say("an install is already running; wait a few seconds.") return end
  if not N.package_whole(path) then
    cecho("\n<red>[nanny]: " .. path .. " is not a whole package. Nothing was changed.\n<reset>")
    return
  end
  N._updBusy = true
  local name = N.package_of(path)
  say("installing " .. path .. "...")
  local function try(left)
    local ok, err = pcall(installPackage, path)
    if ok and installed(name) then
      N._updBusy = nil
      cecho("<green>[nanny]: updated " .. name .. ".\n<reset>")
    elseif left > 0 then
      tempTimer(2, function() try(left - 1) end)
    else
      N._updBusy = nil
      cecho("\n<red>[nanny]: the install failed" .. (ok and "" or ": " .. tostring(err)) ..
            ".\n  Drag " .. path .. " onto Mudlet to finish by hand.\n<reset>")
      -- the old one is out and the new one is not in
      local gone = name == "NannyBasics" and N or name == "ElrohirMapper" and elro
      if type(gone) == "table" and gone.leave then gone.leave() end
    end
  end
  tempTimer(0.1, function()
    if installed(name) then pcall(uninstallPackage, name) end
    tempTimer(1, function() try(1) end)
  end)
end

-- Download url to <profile>/nanny_update/<name>, then call done(path), or fail(why). Each answers
-- once at most, and a new download under the same name drops the one before it.
N.fetching = N.fetching or {}
local function fetch(name, url, done, fail)
  local dir = getMudletHomeDir() .. "/nanny_update"
  if lfs and lfs.mkdir then pcall(lfs.mkdir, dir) end
  local path = dir .. "/" .. name
  if N.fetching[name] then N.fetching[name]() end
  os.remove(path)
  local open, hd, he = true, nil, nil
  local function over()
    open = false
    N.fetching[name] = nil
    pcall(killAnonymousEventHandler, hd) ; pcall(killAnonymousEventHandler, he)
  end
  N.fetching[name] = over
  hd = registerAnonymousEventHandler("sysDownloadDone", function(_, file)
    if open and file == path then over() ; done(path) end
  end)
  he = registerAnonymousEventHandler("sysDownloadError", function(_, why, file)
    if open and (not file or file == path) then over() ; if fail then fail(why) end end
  end)
  downloadFile(path, url)
end

-- What a downloaded JSON file holds, nil when it is not JSON.
function N.read_json(path)
  local f = io.open(path, "r")
  local body = f and f:read("*a") or ""
  if f then f:close() end
  local ok, t = pcall(yajl.to_value, body)
  return ok and type(t) == "table" and t or nil
end

-- Read this project's newest release, then call done(version, { package name = url }), or fail(why).
function N.release(done, fail)
  fetch("release.json", N.RELEASE_URL, function(path)
    local t = N.read_json(path)
    if not t or type(t.tag_name) ~= "string" or type(t.assets) ~= "table" then
      return fail("the newest release could not be read")
    end
    local urls = {}
    for _, a in ipairs(t.assets) do
      local name = type(a) == "table" and tostring(a.name):match("^(.+)%.mpackage$")
      if name then urls[name] = a.browser_download_url end
    end
    done((t.tag_name:gsub("^v", "")), urls)
  end, fail)
end

-- Where the newest of each named package is: done({ name = { version, url } }, why).
-- One that Mudlet's package repository lists comes from there and only there; one it does not
-- list comes from this project's newest release. `why` says what kept the release from being read.
function N.newest(names, done, fail)
  N.repo_versions(function(v)
    local new, missing = {}, false
    for _, name in ipairs(names) do
      if v[name] then new[name] = { version = v[name], url = N.MPKG_URL .. name .. ".mpackage" }
      else missing = true end
    end
    if not missing then return done(new) end
    N.release(function(version, urls)
      for _, name in ipairs(names) do
        if not new[name] and urls[name] then
          new[name] = { version = version, url = urls[name] }
        end
      end
      done(new)
    end, function(why) done(new, why) end)
  end, fail)
end

-- Read the package repository's listing, then call done({ package name = version }), or fail(why).
function N.repo_versions(done, fail)
  -- not mpkg.packages.json: mpkg takes a failed download of any file so named for its own
  fetch("listing.json", N.MPKG_URL .. "mpkg.packages.json", function(path)
    local t = N.read_json(path)
    if not t or type(t.packages) ~= "table" then return fail("the package list could not be read") end
    local v = {}
    for _, p in ipairs(t.packages) do
      if type(p) == "table" and type(p.mpackage) == "string" and type(p.version) == "string" then
        v[p.mpackage] = p.version
      end
    end
    done(v)
  end, fail)
end

-- One command updates both packages; `alone` is set when the mapper's update calls this, so the
-- two do not call each other back.
function N.update(alone, file)
  local now = os.time()
  if N._updAt and now - N._updAt < 30 then
    say("an update ran " .. (now - N._updAt) .. " s ago; try again in half a minute.")
    return
  end
  N._updAt = now
  -- a local build (testing): swap it in, no download, the other package left alone
  if file and file ~= "" then
    file = file:gsub("\\", "/")
    local fh = io.open(file, "rb")
    if not fh then say("no such file: " .. file) return end
    fh:close()
    N.update_swap(file)
    return
  end
  if type(installPackage) ~= "function" or type(uninstallPackage) ~= "function"
     or type(downloadFile) ~= "function" or type(yajl) ~= "table" then
    say("this Mudlet cannot update packages from a script. Get the new one by hand:\n  "
      .. "https://github.com/NannyMUD/NannyMUD-mudlet/releases/latest")
    return
  end
  say("looking for a newer NannyBasics...")
  local function failed(why)
    cecho("\n<red>[nanny]: the download failed (" .. tostring(why) .. "). Nothing was changed.\n<reset>")
  end
  N.newest({ "NannyBasics" }, function(v, why)
    local new = v.NannyBasics
    if why then
      failed(why)
    elseif not new then
      say("no NannyBasics was found to download. Nothing was changed.")
    elseif not N.newer(new.version, N.VERSION) then
      say("you have the newest NannyBasics, " .. tostring(N.VERSION) .. ".")
    else
      say("downloading NannyBasics " .. new.version .. "...")
      -- the file name is the package name to Mudlet
      fetch("NannyBasics.mpackage", new.url, N.update_swap, failed)
    end
  end, failed)
  if not alone and installed("ElrohirMapper") and type(elro) == "table"
     and type(elro.cmd_update) == "function" then
    elro.cmd_update("", true)
  end
end

-- "0.10.2" > "0.9.9": compared part by part as numbers
local function newer(a, b)
  local pa, pb = {}, {}
  for n in tostring(a):gmatch("%d+") do pa[#pa + 1] = tonumber(n) end
  for n in tostring(b):gmatch("%d+") do pb[#pb + 1] = tonumber(n) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x > y end
  end
  return false
end
N.newer = newer

-- Once per session: look for newer versions of this package and the mapper, and say so. Only
-- the first of the two to get here asks (NannyMUDUpdates is shared). Silent when up to date and on any error.
function N.check_latest()
  if type(downloadFile) ~= "function" or type(yajl) ~= "table" then return end
  NannyMUDUpdates = NannyMUDUpdates or {}
  if NannyMUDUpdates.checked then return end
  NannyMUDUpdates.checked = true
  local mapper = type(elro) == "table" and installed("ElrohirMapper")
  N.newest({ "NannyBasics", mapper and "ElrohirMapper" or nil }, function(v)
    local out = {}
    local function look(name, have)
      if have and v[name] and newer(v[name].version, have) then
        out[#out + 1] = name .. " " .. v[name].version .. " (you have " .. tostring(have) .. ")"
      end
    end
    if mapper then look("ElrohirMapper", elro.VERSION) end
    look("NannyBasics", N.VERSION)
    if #out > 0 then
      cecho("\n<yellow>[nanny]: there is a newer " .. table.concat(out, " and ") .. ". Type 'nanny update'.\n<reset>")
    end
  end, function() end)
end

-- ================= encoding =======================================================
-- 'nanny encoding on': a player's text reaches us in whatever their client sent, UTF-8 or a
-- one-byte set. Latin-1 decoding keeps every byte, so a stretch that is valid UTF-8 can be decoded
-- again, and the 0x80-0x9F controls read as Windows-1252.
local function enc_file() return getMudletHomeDir() .. "/nanny_encoding.txt" end

N.CP1252 = { [0x80] = 0x20AC, [0x82] = 0x201A, [0x83] = 0x0192, [0x84] = 0x201E, [0x85] = 0x2026,
  [0x86] = 0x2020, [0x87] = 0x2021, [0x88] = 0x02C6, [0x89] = 0x2030, [0x8A] = 0x0160,
  [0x8B] = 0x2039, [0x8C] = 0x0152, [0x8E] = 0x017D, [0x91] = 0x2018, [0x92] = 0x2019,
  [0x93] = 0x201C, [0x94] = 0x201D, [0x95] = 0x2022, [0x96] = 0x2013, [0x97] = 0x2014,
  [0x98] = 0x02DC, [0x99] = 0x2122, [0x9A] = 0x0161, [0x9B] = 0x203A, [0x9C] = 0x0153,
  [0x9E] = 0x017E, [0x9F] = 0x0178 }

local function utf8_char(cp)
  local f = math.floor
  if cp < 0x80 then return string.char(cp)
  elseif cp < 0x800 then return string.char(0xC0 + f(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then
    return string.char(0xE0 + f(cp / 0x1000), 0x80 + f(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  end
  return string.char(0xF0 + f(cp / 0x40000), 0x80 + f(cp / 0x1000) % 0x40,
                     0x80 + f(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

-- s (UTF-8, as Mudlet hands a line over) as a list of code points
local function codepoints(s)
  local out, i, n = {}, 1, #s
  while i <= n do
    local b = s:byte(i)
    local len = b >= 0xF0 and 4 or b >= 0xE0 and 3 or b >= 0xC0 and 2 or 1
    local cp = b
    if len > 1 and i + len - 1 <= n then
      cp = b % (len == 2 and 0x20 or len == 3 and 0x10 or 0x08)
      for k = 1, len - 1 do cp = cp * 0x40 + s:byte(i + k) % 0x40 end
    else
      len = 1
    end
    out[#out + 1] = cp
    i = i + len
  end
  return out
end

-- The repairs a Latin-1-decoded line needs, in order: { { from, to }, ... }.
function N.mojibake(s)
  local cps, subs, i = codepoints(s), {}, 1
  while i <= #cps do
    local c, len, cp = cps[i], 0, nil
    if c >= 0xC2 and c <= 0xDF then len = 2
    elseif c >= 0xE0 and c <= 0xEF then len = 3
    elseif c >= 0xF0 and c <= 0xF4 then len = 4 end
    if len > 0 and i + len - 1 <= #cps then
      -- the second byte's range rules out overlong forms, surrogates and code points past U+10FFFF
      local lo, hi = 0x80, 0xBF
      if c == 0xE0 then lo = 0xA0 elseif c == 0xED then hi = 0x9F
      elseif c == 0xF0 then lo = 0x90 elseif c == 0xF4 then hi = 0x8F end
      cp = c % (len == 2 and 0x20 or len == 3 and 0x10 or 0x08)
      for k = 1, len - 1 do
        local x = cps[i + k]
        if x < (k == 1 and lo or 0x80) or x > (k == 1 and hi or 0xBF) then cp = nil ; break end
        cp = cp * 0x40 + x % 0x40
      end
    end
    if cp then
      local from = {}
      for k = 0, len - 1 do from[#from + 1] = utf8_char(cps[i + k]) end
      subs[#subs + 1] = { table.concat(from), utf8_char(cp) }
      i = i + len
    else
      if N.CP1252[c] then subs[#subs + 1] = { utf8_char(c), utf8_char(N.CP1252[c]) } end
      i = i + 1
    end
  end
  return subs
end

-- the trigger's work: swap only the broken pieces, so the line keeps its colours
local function enc_line()
  if not line:find("[\194\195]") then return end
  for _, p in ipairs(N.mojibake(line)) do
    if selectString(p[1], 1) > -1 then replace(p[2], true) end
  end
  deselect()
end

local function enc_trigger()
  if N.encTrig then killTrigger(N.encTrig) ; N.encTrig = nil end
  if N.encOn then N.encTrig = tempRegexTrigger("[^\\x00-\\x7f]", enc_line) end
end

-- Mudlet's own name for Latin-1, from its list
local function latin1_name()
  if type(getServerEncodingsList) ~= "function" then return nil end
  for _, e in ipairs(getServerEncodingsList() or {}) do
    local k = tostring(e):upper():gsub("[^%w]", "")
    if k == "ISO88591" or k == "LATIN1" then return e end
  end
end

-- on: read the game as Latin-1 and repair; off: back to the encoding there was before
function N.encoding(on)
  if on then
    local lat = latin1_name()
    if not lat or type(setServerEncoding) ~= "function" then
      say("this Mudlet cannot set the server encoding.")
      return false
    end
    local cur = type(getServerEncoding) == "function" and getServerEncoding() or nil
    if cur and cur ~= lat then N.encPrev = cur end
    setServerEncoding(lat)
  elseif N.encOn and N.encPrev and type(setServerEncoding) == "function" then
    setServerEncoding(N.encPrev)
  end
  N.encOn = on
  local fh = io.open(enc_file(), "w")
  if fh then fh:write((on and "on" or "off") .. "\n" .. (N.encPrev or "") .. "\n") ; fh:close() end
  enc_trigger()
  return true
end

-- on unless the player turned it off
do
  local fh = io.open(enc_file(), "r")
  N.encOn = true
  if fh then
    N.encOn = fh:read("*l") ~= "off"
    N.encPrev = fh:read("*l")
    fh:close()
  end
  if N.encPrev == "" then N.encPrev = nil end
end

-- ================= help ===========================================================
-- 'nanny help' reads these tables; help_md.lua writes the README's reference from them.
-- A row is { command, one-line summary, full text }; a page is a title and paragraphs,
-- "Head|text" being a paragraph under a heading.

local HELP = {}
HELP.sections = {
  { title = "Panes and layout", rows = {
    { "nanny place <pane> <cell>", "move a pane by name",
      "Move a pane to a cell, the same as dragging it by its title strip. Bare 'nanny place' lists the cells; 'nanny layout' says where each pane is now." },
    { "nanny hide <pane>", "close a pane",
      "Close a pane, the same as the X on its title strip. The panes: vitals, chat, score, cooldowns, party, guild and log." },
    { "nanny show <pane>", "bring a closed pane back",
      "Bring a closed pane back, the same as its entry in the right-click menu of any strip or bar." },
    { "nanny layout", "where each pane is", "Where each pane is, and whether the GMCP log is shown." },
    { "nanny lag [on|off]", "how long each move takes to come back",
      "'on' prints, after each move, the time from your command leaving to the new room arriving, in milliseconds: '[north: 85 ms]'. A speedwalk's moves are timed one by one. This is mostly the game's side and the network: a room the game has to build the first time you enter it shows here, and NannyBasics' own share is under 'nanny profile'. Bare, the number of moves, the average and the slowest; 'off' stops. Lasts until you restart." },
    { "nanny profile [on|off]", "where the time goes while you walk",
      "'on' starts timing what NannyBasics does: the banner, the strip, the Tab words, the chat, the xml mode and the layout of the panes. Walk or speedwalk, then bare 'nanny profile' lists each with its calls, total, average and longest time in milliseconds, the most costly first; a row includes what it calls. 'off' stops. With the mapper, its phases of each move are listed too, as map.*, map.total being a move's whole." },
    { "nanny chat", "how the chat pane works",
      "The chat pane lists the channels down the left, each with a count of the messages you have not seen (none for what is in sight: everything under All, your own lines), and groups messages under who said them: a coloured name with the verb, the channel under All, and the time, then each line under it, until someone else speaks or five minutes pass. What you say, tell, whisper and shout shows under your name, and a line that names you is marked in gold. See 'nanny chat tell', 'nanny chat cmd', 'nanny chat font' and 'nanny chat split'." },
    { "nanny chat tell <name>", "a conversation with one player",
      "Each player you tell or who tells you gets a tab of their own, '@Bob', instead of one tab for every tell, listed under DIRECT MESSAGES. Selected, the tab has a box under its messages ('Message @Bob'): what you type there is told to that player and nobody else, and what you were typing stays with its tab when you switch, so a reply cannot go to the wrong one. Alt+Enter on the main input line sends what you typed there to the selected tab the same way, without leaving the main line. A tell you send brings its conversation to the front; one to you opens it with a count but leaves you where you are. A tell through a club's line ('[AS] Bob tells you: ..') goes to the conversation too. Once you have told the client the line's command ('nanny chat cmd <line tab> AS'), the conversation answers the same way ('ASto bob ..') until a plain tell comes; until then it answers with a plain tell. The game sends nothing back for a tell through a line, so what you typed shows from the client. Click CHANNELS to fold the channels away: All and the conversations stay, and a channel shows again while it has messages you have not seen. 'nanny chat tell <name>' opens one before anyone has spoken; right-click a conversation, or 'nanny chat close <name>', to close it until the next tell. Every other tab but All has the box too, see 'nanny chat cmd'; a tab in a pane of its own has an input line of its own." },
    { "nanny chat cmd <tab> <command>|off", "what a tab's input line sends",
      "What you type in a chat tab's own input line goes out with the tab's command in front: 'say' in the say tab, 'shout' in the shout tab, for the clubs' lines their own commands ('Ex' for the explorers, 'TC' for treasure), and for a line it does not know the word in its tag, so the [AS] tab sends 'AS <text>'. It also learns from use: talk on a line once from the main input ('combat hi') and when your words come back on the line, that command is kept, also for answering tells that came through the line. Where it is still wrong, 'nanny chat cmd <tab> <command>' sets it; 'off' takes the line away. Bare 'nanny chat cmd <tab>' says what it sends now, and bare 'nanny chat cmd' lists every command learned or set, to pass on for the package's list. Remembered across restarts." },
    { "nanny chat font <name>|default", "the chat's font",
      "The chat sets its messages in a clean monospace font, the first you have of Cascadia Mono, JetBrains Mono and Consolas, and its channel list and box in the system's own (Segoe UI on Windows). 'nanny chat font <name>' picks another for the messages, any case, and names close ones when it finds none; 'default' goes back. Mudlet sets console text in cells of one width, so a font that is not monospace looks broken up there. Remembered across restarts." },
    { "nanny chat html [on|off]", "the chat's messages drawn as html, or in the console",
      "The messages are drawn as html, in the system's font with a little space between messages; links in them open. The mouse wheel steps back through older ones and forward again; there is no scrollbar. Press and drag to mark text, down to a letter; the release copies it, and across several messages each comes as a line with the time and who said it. A click clears the mark. A right-click copies what is shown or all the tab keeps, or shows the console, where Mudlet's own right-click menu copies what you select there, until a click on a tab. 'off' shows the plain console instead, which keeps every message all the while; 'on' goes back. On from the start; remembered across restarts." },
    { "nanny chat filter [del <n>]", "what the chat hides",
      "Right-click a message for a menu: copy it, or hide it and every one like it (the same words from the same speaker, any numbers in them) in All, in its own tab, or in both; a click on a message copies it. A notice, a line on a channel nobody says ('Experience points divided.'), also offers to hide every notice on that channel. Right-click a channel in the list to leave it out of All ('nanny chat all <channel> off|on' does the same) or hide its notices. Hidden messages leave the tabs at once and are not counted unread. Bare, 'nanny chat filter' lists what is hidden, numbered; 'del <n>' takes one away, and what comes after shows again. In the html view a right-click offers the newest messages shown to pick from. Remembered across restarts." },
    { "nanny chat split|join <tab>", "a chat tab in a pane of its own, or back",
      "'split' gives a chat tab a pane of its own, which you place like any other pane; 'join' puts it back among the tabs. The same by mouse: drag a tab out of the tab bar, or right-click it for 'Own pane'; drag the pane's strip onto the chat pane, or right-click the strip for 'Back into Chat'. Its messages still show under All. Remembered across restarts." },
    { "nanny reset", "every pane back to its default place and size",
      "Put every pane back in its default place and size, closed ones too. The score and guild panes go back to closed, as they start for a new player; a pane's right-click menu opens them." },
    { "nanny off", "hide the whole panel",
      "Hide the whole panel, map and panes, so the text has the whole window: for a second session in MultiView. It stays off across restarts of this profile until 'nanny on'." },
    { "nanny on", "bring the panel back", "Bring the panel back after 'nanny off'." },
  } },
  { title = "Screen", rows = {
    { "nanny peek [off|<profile>|any|less|all|size <n>]", "(experimental) a small pane with your other profile's text",
      "Experimental: still being worked on, and it may change. For playing two characters: a small pane with the latest lines of another profile open in the same Mudlet, in their colours, with its health and spell points on top. What you type in the line below them is done in that profile, its aliases included; Alt+Shift+Enter does the same with what you typed on the main line, so you need not click into the pane. What your own window shows too, or nearly the same, is left out, but not how that character's own commands went, nor a hit on that character (in the game's xml mode); 'nanny peek all' shows everything, 'nanny peek less' goes back. It needs NannyBasics in both. With several open, part of a profile's name picks one ('nanny peek helper') and 'any' takes the first that answers. It has the main window's font; 'nanny peek size 11' sets how large. The pane moves and closes like the others; 'nanny peek' also hides it and brings it back." },
    { "nanny rows [on|off]", "the game's pager fills the window",
      "The game shows long texts a page at a time, as many rows as its 'stty rows' says. This sets that from the height of the main window, at login and when the height changes, while an ordinary prompt waits. On from the start; 'nanny rows off' leaves the rows as they are, for you to set with 'stty rows <number>'. The columns are never touched. Bare, the rows now. The settings window has the same choice." },
    { "nanny backdrops [on|off]", "pictures behind the chat and the party",
      "A painted picture behind the chat's messages (a hall with a fireplace and a writing desk) and one behind the party (a campfire under a ruined arch), dark enough that the text stays easy to read. On from the start; 'nanny backdrops off' goes back to plain backgrounds." },
    { "nanny glow [off|on|<0 to 2>]", "a soft glow on tabs and headers",
      "On a Mudlet that can make labels glow, the panel's small labels (the chat tabs, the pane headers, the banner, the timers) glow softly in their own colours, to match a main window drawn with bloom. 'nanny glow 1' is stronger, 'nanny glow off' turns it off; it starts at 0.7. On any other Mudlet the command only says it cannot." },
    { "nanny banner [on|off|time|ping|chips|marks|notes|fullnotes|mobs|buttons on|off|clock [off]]", "the room banner at the top",
      "A strip at the top of the main window for the room you are in: the area, the room's name and number in a colour for the kind of place, an icon for a healing, holy, unholy or shop room, and the exits. The compass exits form a rose, with a caption beside it naming the area for each one that leaves it; up, down and the rest are buttons beside it. A gold exit leads to a room your map does not have yet, a blue one into another area. With the mapper, an exit the room does not list but your map has learned ('enter tent', 'climb mountain') shows in purple; a click sends its command, or each of them, and a right-click offers to delete it from the map, when the map learned it wrong. With the mapper, an icon also shows the room's notes and one the monsters seen there (hover to read them). While the vitals strip shows the compass rose ('nanny vitals rose on') the banner is a single thin line without exits, and each icon also says what it stands for: the first note, the first monster seen. At the right end, a cog that opens the settings ('nanny settings'), and the game's clock with a picture of the sun at dawn, by day and at dusk, and of the moon in its phase at night. 'nanny banner clock' runs the clock through the day and the moon's phases to show the pictures; 'nanny banner clock night half moon, waning' holds one, 'nanny banner clock off' goes back to the game's time. 'nanny banner ping on' adds the network latency beside the clock, Mudlet's own measure from a command to the game's reply, for when Mudlet's corner display is hidden; 'ping off' takes it away. 'time', 'chips', 'marks', 'notes' and 'mobs' with on or off show or leave out the clock, the terrain chips, the room's marks (from mapmark), the notes and the monsters, on from the start; 'fullnotes on' writes the notes themselves on the banner's line, as much as fits beside the room's name, off from the start; 'buttons on' puts every exit as a button on the banner's line, also while the compass rose is in the strip, off from the start. The compass rose is in one place, chosen with 'nanny rose strip|banner|off' or in the settings window: in the strip from the start, and while it is not in the banner, the banner is one line. The banner is on from the start, the latency off." },
    { "nanny rose [strip|banner|off]", "where the compass rose is",
      "The room's exits as a compass you click, with up, down and the others beside it, in one place: the strip's right end (from the start), the banner, or nowhere. Bare, where it is now. The settings window has the same choice." },
    { "nanny vitals [classic|strip|guild|foe|rose on|off]", "how HP, SP and the foe are shown",
      "'classic' is the foe's gauge over HP and SP side by side. 'strip' is three columns: you (name, level and guild with the body gauges beside them, and on hover your race, gold, quest points and stats; HP and SP, a thin bar for your progress to the next level and one for your guild's), your guild (what it is doing now: for the Strigoi the wasp and guild points per combat beat, a card per stat with the guild's change to it, and while a harvest is on, what it gave and a thin bar counting it down), and the foe's name and health on a gauge as tall as HP; under it for the Strigoi a row with the rotation (click it as on the guild pane) and experience per hour this session, for anyone else the session so far: experience gained and per hour, and on hover the time since it was first seen. Hover a thin bar for its figures. A hit leaves a pale ghost on the HP or foe gauge, from the new level to the old, which then drains away, and the change shows by the figures, summed while hits come close together. 'rose on' adds the room's exits to the strip's right end as a compass rose you click to walk, coloured as on the banner, with up, down and others beside it, a blue caption naming the area for each exit that leaves it and a purple one for each special exit ('enter', or with the mapper one the room does not list but your map knows, such as 'enter tent'), in a space of its own so the strip does not shift from room to room; on from the start, 'rose off' takes it away. 'guild off' and 'foe off' leave those cards out of the strip, and the others take their room; both on from the start, and the settings window has a check for each card. In both styles a yellow tick on the HP gauge marks where your wimpy makes you flee, learned whenever you type 'wimpy', 'score' or 'toggle'. Bare, the style in use. The strip from the start." },
    { "nanny complete [on|off|forget [all]]", "Tab words for the room you are in",
      "Tab on the command line completes the word you are typing from the game's recent text; this puts the room's own words first. They are: exits the room has besides the compass ones, and with the mapper those it does not list but your map knows, whole ('cl' and Tab gives 'climb mountain'); the monsters your map has seen there; the words of the room's description; and what your exa, look at, search and read answered there, which the room keeps for your next visit, with the thing you looked at. The room's words that fit what you are typing show in a small box at the bottom right of the text, just above the input line, exits first; after exa, look at, search, get and the like with nothing typed yet, it lists the room's things, what looking found first. Mudlet's own Tab goes through them in an order of its own. Common words such as 'there' and 'obvious' are never offered. Bare, whether it is on and the words for this room. 'forget' clears what looking found here, 'forget all' everywhere. On from the start." },
    { "nanny click [on|off]", "clickable exits and monsters",
      "Each way on the exits line is a link that walks there. In the game's xml mode a monster is one too: a left click runs the first command of its menu, a right click shows the whole menu ('nanny menu'). On from the start." },
    { "nanny menu [monster <command>, ... | default]", "what clicking a monster offers",
      "Bare, the menus. 'nanny menu monster look at $, kill $, consider $' sets the monster menu: the first command is the left click, $ is the monster, and a command without $ gets it at the end. 'default' goes back to look and kill." },
  } },
  { title = "Settings and alerts", rows = {
    { "nanny import [<profile> [all] [confirm] | undo]", "another profile's choices into this one",
      "Bare, the profiles that have NannyBasics settings. With a profile, what it would take, changing nothing: your own colours and colour switches, the chat tabs, filters and font, the banner, the strip, the panes, the clicks and menus and the sounds. The game's colour list stays this character's own. 'confirm' takes them and reloads the profile, so the choices show at once. 'all' also takes one character's state: the rotation, the tome, cooldowns, levels and foe notes. 'nanny import undo' puts back what was there before the last import. Copying the files by hand works only while the profile is closed: a running one writes its own back." },
    { "nanny settings [party]", "the settings window",
      "A window of its own for the sounds, the party alerts and the strip's cards, each choice a click: [✓] turns one on or off, ‹ and › step through the sounds, ▶ plays one, [−] and [+] change a number. The cog at the banner's right end opens it, and so does 'Settings…' in the right-click menu of any pane's strip; close it when done. Each change is kept at once. 'party' puts the party alerts first, as 'Party alerts…' in the party pane's menu does. The party alerts: a member under a share of their health (30% from the start) warns once, and again only after they climb well above it; a member who is no longer in your room after a few seconds (3 from the start, as a follower arrives a beat after the leader) is left behind, unless they never follow. Each can sound, colour the member's name in the party pane while it lasts (red for low, amber for behind) and put a line in the main window. 'Show damage on their HP bars', on from the start, leaves what a hit took pale on the member's bar for a moment before it drains away. The strip's cards: the guild card, the foe card and the compass rose can each be left out, as 'nanny vitals' does." },
    { "nanny sound [on|off|test <name>]", "sounds for tells, channels and the party",
      "Off from the start. Once on, tells sound; a channel sounds only once you pick a sound for it, in the settings or from its tab's right-click menu ('Sound: ▸', which also turns sounds on). The sounds: ping, chime, bell, knock, alarm and drop, which come with the package; 'speak it', which has Mudlet read the alert aloud ('Tell from Bob'); and your own .wav, .mp3 and .ogg files, put in the folder nanny_sounds in your profile's folder. The same alert sounds at most once every two seconds, and nothing sounds for your own messages or for ones the chat hides. Bare, the settings window." },
  } },
  { title = "The game's data", rows = {
    { "nanny", "what has arrived from the game",
      "Which kinds of data the game has sent so far, and how often. The game sends its data to this package by itself, with nothing to turn on; Mudlet's own GMCP setting has to be on, as it is by default." },
    { "nanny log", "show or hide the GMCP log",
      "Show or hide the GMCP log, the raw data as it arrives. Hidden by default." },
    { "nanny hello", "ask the game for its data again",
      "Ask the game again for every kind of data NannyBasics reads; useful after a toggle in the game." },
    { "nanny encoding [on|off]", "repair å, ä and ö in other players' text",
      "Players' text reaches you in whatever encoding their own client uses, so some players' letters come out wrong. With this on, the game is read as Latin-1, which keeps every byte, and UTF-8 and Windows text is turned back into the right letters; what you type goes out as Latin-1. On from the start; 'off' puts back the encoding your profile had before." },
  } },
  { title = "Guilds", rows = {
    { "nanny rot [set|use|del|off|key|auto|go|bind|open|trace]", "a Strigoi power rotation",
      "For the Strigoi: repeating a power costs you, so you mix several. Bare, your lists, the mode and the commands. 'set <name> <power>, <power>, ...' saves a list, written exactly as you would type the powers, and picks it; 'use <name>' picks one, 'del <name>' deletes one. 'off', 'key' and 'auto' set the mode: stopped, one power each time you press, or on its own. 'go' sends the next power in key mode, and 'bind <key>' puts that on a key such as F5 ('bind off' removes it). 'open <power>' starts each new fight with that power ('open off' stops). 'trace' prints every send, landing and refusal, or stops. It needs the foe gauge and the guild pane, and nothing goes out without a foe." },
    { "nanny news [all|version]", "what changed in each release",
      "Bare, what is not released yet and what the latest release brought, each with the help that tells more. 'all' lists every release, a version number one of them." },
    { "nanny xml [on|off [ansi|plain]|hits on|mine|off|numbers on|off|defaults on|off|colour <class> <colour> [on <colour>]|colours]", "the game's xml mode, in your own colours",
      "'on' and 'off' switch the game's xml mode; off goes back to the game's colours, or with 'off plain' to plain text without any, which is remembered ('off ansi' undoes it). The mode marks what each piece of text is; the client cuts the marks and colours the text in your own colours, read from the game's 'colour list' each time the mode comes on. If you set none you get a built-in set of colours, with the hits coloured too; 'defaults off' leaves the text plain, and 'defaults on' also uses that set where your own list says nothing. A new player gets the mode and these colours by themselves. 'hits on' colours each hit by its damage tier, yours on a warm scale and those on you on a cool one, 'hits mine' only yours; off if you have colours of your own, since it paints over your attack colour. 'numbers on' also puts the tier in front of the hit. 'colour say gold' gives a class a colour of your own over the game's: any Mudlet colour name (showColors() lists them) or #rrggbb, 'on <colour>' for a background, 'reset' to undo; 'colours' lists yours. Bare, where it all stands. 'nanny help xml' explains more." },
    { "nanny tome [probe|hide|show|relearn|forget] [spell]", "what the Cooldowns card has learned",
      "Bare, the spell you have stored and what the Cooldowns card has learned about each spell's cooldown. 'probe <spell>' learns a cooldown for you: after each release the spell is chanted every few seconds until a chant works, never while a spell is stored, and the game's refusals are hidden; it stops by itself once the cooldown is known, 'probe off' stops it at once. 'hide <spell>' hides a bar and keeps what was learned, 'show <spell>' brings it back. 'relearn' (or 'relearn <spell>') after something shortened your cooldowns: the bar says maybe from the release, and a few early tries find the new length. 'forget <spell>' wipes what was learned about a spell." },
    { "nanny cd [hide|show|forget] [name]", "hide a Strigoi bar on the Cooldowns card",
      "'hide <name>' takes a Strigoi power or buff off the Cooldowns card, named as its bar shows it ('nanny cd hide prescience'); its timing is still learned. 'show <name>' brings it back. 'forget <name>' drops the length learned for it, so the next one teaches it afresh ('nanny cd forget harvest'). Bare, the bars hidden. Tome spells and the turkish delight have their own: 'nanny tome hide', 'nanny delight hide'." },
    { "nanny foe [forget [name|all]]", "the foe's health between its shapes",
      "The game sends only the foe's shape, which is its health to a tenth: undamaged from 90%, superior from 80%, down to deplorable under 10%. Each hit's experience is a fixed share of the foe's health, one rate while the foe has more than half its experience and another after, so the experience since the shape last changed, at the rate learned from the shapes before, places it within the shape's band, and the gauge moves with each hit. In the strip, the share of its health each round took shows by the foe's name ('-3.4%'), the round's hits, spells and helpers summed, once a rate is known. It never leaves the shape's band, so it is at most a tenth wrong, and each new shape sets it right. The rates are kept by the foe's name, so the next fight with the same foe is smooth from the first hit. Bare, the foe's figure and rates; 'forget' drops the foe's (or one named), 'forget all' every one. If the game sends the foe's health, that is shown instead." },
    { "nanny fx [kill on|off|trace on|off|test [xp]]", "a burst on the foe's gauge when you kill",
      "When your foe leaves the fight and your experience rises at that moment, it was a kill. Each hit gives experience too, so the kill's is only what came as the foe left and in the second and a half after: the foe's gauge flashes white to gold, shards fly off it, SLAIN swells over it with the foe's name, and the experience gained pops up by it; in the strip style it bursts into stars that fly to your XP bar, which glows as they land; the more experience, the bigger the stars. A fight that ends any other way, such as fleeing, gets nothing. At the right end of the foe's gauge, in the strip, the experience the fight has given so far counts up, the kill's included; once it is over it stays, grey, as the last fight's until the next one gives some. 'kill off' and 'kill on' turn it off and on. 'trace on' prints each experience gain, the foe leaving, and what was counted as the kill beside the whole fight's, until 'trace off' or the next start. 'test' plays it once, 'test 50000' as for that much experience. Bare, whether it is on. On from the start." },
    { "nanny delight [hide|show|forget]", "the turkish delight's cooldown and heal",
      "The Cooldowns card shows a bar for the turkish delight once you have eaten it: its cooldown, learned from when the game refuses a bite and when one works, and how much a bite would heal now. Each bite's heal is read off your HP and SP, which it raises alike; when both end up full it is only a floor. A bite heals more the longer you waited, so the guess comes from the bites you have had. Nothing is ever eaten for you. Bare, what has been learned and the last bites. 'hide' and 'show' the bar, 'forget' wipes it all." },
    { "nanny icons [art|dark|emoji]", "the cooldown icons",
      "The icons on the cooldown bars, the Strigoi's powers and the tome's spells alike: painted pictures (art, the default), dark symbols, or emoji. A spell with no picture of its own keeps its emoji." },  } },
  { title = "The package", rows = {
    { "nanny help [command or word]", "this list; a command in full, or a search",
      "Bare, this list. 'nanny help <command>' gives that command in full ('nanny help rot'); any other word lists every command and page that mentions it. The pages: 'nanny help mouse' (what dragging and clicking do) and 'nanny help xml' (the game's xml mode and your colours)." },
    { "nanny update [file]", "install the newest version",
      "Download the newest version and swap it in, the map too if you have it. If the download fails nothing is changed; your layout is kept. With a file, install that package file instead. Shortly after Mudlet starts you are told when there is a newer one." },
    { "nanny src [path|off]", "development: load the code from a file",
      "For development: load nannybasics.lua from this path instead of the package's own copy, so 'nanny reload' picks up edits; 'off' goes back to the built-in copy from the next start." },
    { "nanny reload", "development: load the code again", "Load the file set with 'nanny src' again." },
  } },
}
HELP.pages = {
  mouse = { title = "Dragging and clicking", paras = {
    "Moving a pane|Drag a pane by its title strip: onto another pane to stack with it, near a pane's edge to split that space, or to an empty edge of the window to open a panel there.",
    "Resizing|Drag the thin bars between panes, and at a panel's inner edge.",
    "Closing|The X at the right end of a title strip closes that pane. Right-click any strip or bar for a menu that shows closed panes again or resets the layout.",
    "Chat tabs|Drag a tab out of the chat's tab bar to give it a pane of its own, placed where you drop it; right-clicking the tab does the same. Drag that pane's strip back onto the chat pane, or right-click the strip, to put it back among the tabs.",
    "The rotation strip|On the Strigoi guild pane, left click steps the mode, right click picks the next list.",
    "Sizes, places and closed panes are remembered across restarts.",
  } },
  xml = { title = "The game's xml mode", paras = {
    "What it is|xml mode marks what each piece of text is (a monster, an exit, a tell) instead of colouring it. The client cuts the marks out and colours the text itself, and the mapper uses them to note monsters per room. 'nanny xml on' turns it on, and so does 'mapmobs on'.",
    "Your colours|Each time the mode comes on the client asks the game for your 'colour list', out of sight, and paints in those colours. If you set none, you get a built-in set; 'nanny xml defaults off' leaves the text plain. The mode belongs to your character, not to Mudlet: before you play with another client, type 'toggle ansi on' in the game, or it shows the marks. Change a colour in the game ('colour say yellow') and 'nanny xml off', 'nanny xml on' picks it up.",
    "Your own triggers|They still work: a highlight a trigger of yours puts on a line wins over the colour the client would paint. One thing changes: a line can start with a mark the client cuts away afterwards, so a trigger pattern beginning with '^' may no longer match; leave the '^' out. A line coloured differently from before: 'nanny xml classes' names the classes of each line and the colour each gets, so you can set that class in the game ('colour <class> <colour>').",
    "Hits|For telling at a glance how hard a fight is going. 'nanny xml hits on' colours each hit by its damage tier, from the sound the game sends after it (so it also turns the game's sound support on, 'toggle msp'): your hits from light yellow up to deep pink, the hits on you from pale blue up to magenta, so the two stay apart; a miss is tier 0, a muted tan or grey. 'nanny xml hits mine' colours only yours, 'nanny xml numbers on' also puts the tier in front ('7: You hit ...'). On with the built-in colours, off if you have colours of your own, since it paints over your attack colours; turn off a script of your own that does the same. A hit left in its usual colour: 'nanny xml hits trace' shows how each hit and sound paired.",
  } },
}
HELP.page_order = { "mouse" }

-- the word after 'nanny' that names a row, or "nanny" for the bare command
local function help_word(row) return row[1]:match("^nanny%s+(%a+)") or "nanny" end

function HELP.all_rows()
  local out = {}
  for _, s in ipairs(HELP.sections) do for _, r in ipairs(s.rows) do out[#out + 1] = r end end
  return out
end

-- what 'nanny help <arg>' shows: the list, a page, a command in full, a search, or nothing
function HELP.lookup(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^nanny%s+", "")
  if arg == "" then return { kind = "list" } end
  for name, p in pairs(HELP.pages) do
    if arg == name or (#arg >= 4 and name:sub(1, #arg) == arg) then return { kind = "page", page = p } end
  end
  local exact = {}
  for _, r in ipairs(HELP.all_rows()) do if help_word(r) == arg then exact[#exact + 1] = r end end
  if #exact > 0 then return { kind = "detail", rows = exact } end
  local rows, pages = {}, {}
  for _, r in ipairs(HELP.all_rows()) do
    if (r[1] .. " " .. r[2] .. " " .. r[3]):lower():find(arg, 1, true) then rows[#rows + 1] = r end
  end
  for _, name in ipairs(HELP.page_order) do
    local p = HELP.pages[name]
    if (p.title .. " " .. table.concat(p.paras, " ")):lower():find(arg, 1, true) then pages[#pages + 1] = name end
  end
  if #rows == 0 and #pages == 0 then return { kind = "none", word = arg } end
  return { kind = "found", rows = rows, pages = pages, word = arg }
end
N.HELP = HELP

local function wrap(text, width)
  local lines, cur = {}, ""
  for w in tostring(text):gmatch("%S+") do
    if cur == "" then cur = w
    elseif #cur + 1 + #w <= width then cur = cur .. " " .. w
    else lines[#lines + 1] = cur ; cur = w end
  end
  if cur ~= "" then lines[#lines + 1] = cur end
  return lines
end

-- 'nanny news [all|<version>]': bare, what is not released yet and the latest release
function N.news(arg)
  local all = N.CHANGES or {}
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local list = {}
  for _, c in ipairs(all) do
    if arg == "all" then list[#list + 1] = c
    elseif arg == "" then
      list[#list + 1] = c
      if c.version ~= "next" then break end
    elseif c.version == arg then list[1] = c end
  end
  if #list == 0 then
    local vs = {}
    for _, c in ipairs(all) do vs[#vs + 1] = c.version end
    say("no such version; there are " .. table.concat(vs, ", ") .. ".")
    return
  end
  local ok, width = pcall(getWindowWrap, "main")
  if not ok or type(width) ~= "number" or width < 40 then width = 80 end
  cecho("\n<cyan>NannyBasics " .. N.VERSION .. "<reset>: what is new\n")
  for _, c in ipairs(list) do
    cecho("\n<cyan>" .. (c.version == "next" and "Not released yet" or (c.version .. "  " .. (c.date or ""))) .. "<reset>\n")
    for _, it in ipairs(c.items) do
      local text = it[1] .. (it[2] and ("  (" .. it[2] .. ")") or "")
      -- echo: an item's '<area>' is text, where cecho would take it for a colour
      for i, l in ipairs(wrap(text, width - 4)) do echo((i == 1 and "  - " or "    ") .. l .. "\n") end
    end
  end
  cecho("<grey>  'nanny news all' for every release, 'nanny news 0.9.0' for one.<reset>\n")
end

function N.help(arg)
  local ok, width = pcall(getWindowWrap, "main")
  if not ok or type(width) ~= "number" or width < 40 then width = 80 end
  local col = width >= 90 and 34 or 26
  local function short_row(cmd, text)
    local own = #cmd + 2 >= col
    if own then cecho("<yellow>  " .. cmd .. "<reset>\n") end
    for i, l in ipairs(wrap(text, width - col - 1)) do
      if i == 1 and not own then
        cecho(string.format("<yellow>  %s<reset>%s%s\n", cmd, string.rep(" ", col - 2 - #cmd), l))
      else
        cecho(string.rep(" ", col) .. l .. "\n")
      end
    end
  end
  local function para(text, indent)
    for _, l in ipairs(wrap(text, width - #indent)) do cecho(indent .. l .. "\n") end
  end
  local r = HELP.lookup(arg)
  if r.kind == "list" then
    cecho("\n<cyan>NannyBasics " .. N.VERSION .. "<reset>: commands\n")
    for _, s in ipairs(HELP.sections) do
      cecho("\n<cyan>" .. s.title:upper() .. "<reset>\n")
      for _, row in ipairs(s.rows) do short_row(row[1], row[2]) end
    end
    cecho("\n")
    short_row("nanny help <command>", "that command in full")
    short_row("nanny help <word>", "every entry that mentions the word")
    short_row("nanny help mouse|xml", "dragging and clicking; xml mode")
  elseif r.kind == "detail" then
    for _, row in ipairs(r.rows) do
      cecho("\n<yellow>  " .. row[1] .. "<reset>\n")
      para(row[3], "    ")
    end
  elseif r.kind == "page" then
    cecho("\n<cyan>NannyBasics<reset>: " .. r.page.title .. "\n\n")
    for _, p in ipairs(r.page.paras) do
      local h, body = p:match("^(.-)|(.+)$")
      if h then cecho("<yellow>  " .. h .. "<reset>\n") ; para(body, "    ") else para(p, "  ") end
      cecho("\n")
    end
  elseif r.kind == "found" then
    cecho(string.format("\n<cyan>[nanny]: help that mentions '%s':<reset>\n", r.word))
    for _, row in ipairs(r.rows) do short_row(row[1], row[2]) end
    for _, name in ipairs(r.pages) do short_row("nanny help " .. name, HELP.pages[name].title) end
  else
    cecho(string.format("\n<yellow>[nanny]: nothing in the help mentions '%s'. 'nanny help' lists the commands.<reset>\n", r.word))
  end
  cecho("\n")
end

-- nanny [help | log | hello | reload | update | encoding | place <what> <where> | layout | ...]
function N.cmd(arg)
  arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local verb, rest = arg:match("^(%S+)%s*(.*)$")
  if arg == "log" then
    N.log_toggle()
  elseif verb == "help" then
    N.help(rest)
  elseif verb == "profile" and N.prof_cmd then
    N.prof_cmd(rest, say)
  elseif verb == "lag" and N.lag_cmd then
    N.lag_cmd(rest, say)
  elseif verb == "chat" then
    local how, word = rest:match("^(%a+)%s+(.+)$")
    local name
    for n in pairs(N.tabs or {}) do if word and n:lower() == word:lower() then name = n end end
    if (how == "split" or how == "join") and not name then
      say("no chat tab called '" .. tostring(word) .. "' yet; it appears with its first message.")
    elseif how == "split" then
      if name == "All" then say("'All' stays in the chat pane.")
      elseif N.split[name] then say(name .. " already has its own pane.")
      else N.chat_split(name) ; say(name .. " has its own pane; drag its strip onto Chat to put it back.") end
    elseif how == "join" then
      if N.chat_join(name) then say(name .. " is back in the chat pane.") else say(name .. " is already in the chat pane.") end
    elseif how == "tell" and word:match("^%a+$") then
      local t = N.dm_open(word)
      say("a conversation with " .. t.who .. ": what you type in its line is told to them.")
    elseif how == "close" then
      local n = word:sub(1, 1) == "@" and word or ("@" .. word)
      for k in pairs(N.tabs or {}) do if k:lower() == n:lower() then n = k end end
      if N.dm_close(n) then say("closed; it opens again with the next tell.") else say("no conversation called '" .. word .. "'.") end
    elseif how == "cmd" then
      local tab, cmd = word:match("^(%S+)%s+(.+)$")
      tab = tab or word
      for k in pairs(N.tabs or {}) do if k:lower() == tab:lower() then tab = k end end
      if cmd then
        N.chat_cmd_set(tab, cmd)
        say(cmd == "off" and (tab .. " has no input line now.") or ("what you type in " .. tab .. "'s line goes out as '" .. cmd .. " <text>'."))
      else
        local t = N.tabs and N.tabs[tab]
        say(tab .. ": " .. ((t and t.cmd) and ("'" .. t.cmd .. " <text>'") or "no input line") ..
          ". 'nanny chat cmd " .. tab .. " <command>|off' changes it.")
      end
    elseif how == "font" then
      local f, near = word, nil
      if word:lower() ~= "default" then f, near = N.font_find(word) end
      if word:lower() ~= "default" and not f then
        say("no font called '" .. word .. "'" .. ((near and #near > 0) and (". Close: " .. table.concat(near, ", ", 1, math.min(#near, 8))) or "") .. ".")
      else
        N.chatFontName = (word:lower() ~= "default") and f or false
        if N.chatFontName then N.fontBad[N.chatFontName] = nil end
        local fh = io.open(N.chatfont_file(), "w")
        if fh then fh:write(N.chatFontName or "", "\n") ; fh:close() end
        N.chat_redraw()
        say("chat font: " .. tostring(N.chat_font() or "the game's") .. ".")
      end
    elseif how == "html" and (word == "on" or word == "off") and N.web_set then
      N.web_set(word == "on")
      say(word == "on" and "the chat draws its messages as html: the wheel steps back through them. 'nanny chat html off' goes back."
        or "the chat draws its messages in the console again.")
    elseif (how == "all" or how == "filter" or rest == "filter") and N.chat_filter_cmd then
      N.chat_filter_cmd(how or rest, word, say)
    elseif rest == "html" then
      say("chat html: " .. (N.webOn and "on" or "off") .. ". 'nanny chat html on|off' changes it.")
    elseif rest == "cmd" then
      local rows = {}
      for ch, c in pairs(N.chatCmd) do rows[#rows + 1] = "  " .. ch .. " = " .. c end
      table.sort(rows)
      if #rows == 0 then
        say("no line commands learned or set yet; the list in the package covers the rest.")
      else
        say("line commands learned or set here (beyond the package's list):\n" .. table.concat(rows, "\n"))
      end
    elseif rest == "font" then
      say("chat font: " .. tostring(N.chat_font() or "the game's") .. ". 'nanny chat font <name>|default' changes it.")
    else
      say("'nanny chat split <tab>' gives a tab its own pane, 'nanny chat join <tab>' puts it back; 'nanny chat font <name>' changes the font; 'nanny chat tell <name>' opens a conversation; 'nanny chat cmd <tab> <command>' sets what a tab's input line sends.")
    end
  elseif verb == "place" then
    local what, where = rest:match("^(%S+)%s+(%S+)$")
    if what then N.place_comp(what, where)
    else say("usage: nanny place <vitals|chat|score|cooldowns|party|guild|log> <cell>  (cells: " ..
             table.concat(type(MudletBorders) == "table" and MudletBorders.cells() or {}, ", ") .. ")") end
  elseif verb == "hide" or verb == "show" then
    if rest == "" then say("usage: nanny " .. verb .. " <vitals|chat|score|party|guild|log>") return end
    N.show_comp(rest, verb == "show")
  elseif verb == "layout" then
    local parts = {}
    for _, nm in ipairs(N.order) do
      local cell = type(MudletBorders) == "table" and MudletBorders.where("nanny:" .. nm) or N.place[nm]
      parts[#parts + 1] = nm .. "=" .. tostring(cell or "hidden")
    end
    say("layout: " .. table.concat(parts, ", ") .. (N.logOn and "  (log shown)" or "  (log hidden)"))
  elseif verb == "update" then
    N.update(false, rest)
  elseif verb == "news" then
    N.news(rest)
  elseif verb == "xml" then
    if N.colours and N.colours.cmd then N.colours.cmd(rest) else say("xml colours are not loaded.") end
  elseif verb == "backdrops" then
    N.backdrops_cmd(rest)
  elseif verb == "glow" then
    if N.glow and N.glow.cmd then N.glow.cmd(rest) else say("the glow is not loaded.") end
  elseif verb == "rot" then
    N.rot_cmd(rest)
  elseif verb == "tome" then
    N.tome_cmd(rest)
  elseif verb == "delight" then
    N.delight_cmd(rest)
  elseif verb == "cd" then
    N.cd_cmd(rest)
  elseif arg == "hello" then
    N.hello()
    say("asked the game for: " .. table.concat(N.WANT, ", "))
  elseif arg == "reset" then
    if type(MudletBorders) == "table" then MudletBorders.reset() ; N.relayout() end
    say("every pane back in its default place and size, closed ones too.")
  elseif arg == "off" then
    if type(MudletBorders) == "table" then MudletBorders.suspend() end
    say("right-side UI off for this session (map and panes); the text has the whole window. "
      .. "'nanny on' brings it back. Stays off across restarts of this profile.")
  elseif arg == "on" then
    if type(MudletBorders) == "table" then MudletBorders.resume() ; N.relayout() end
    say("right-side UI on.")
  elseif verb == "src" then
    -- development: load nannybasics.lua from this path instead of the package; "off" stops it
    if rest == "" then
      say(N.SRC ~= "" and ("loading from " .. N.SRC) or "loading the built-in copy (no source file set).")
    else
      local path = rest == "off" and "" or rest:gsub("\\", "/")
      if path ~= "" and not path:lower():match("%.lua$") then
        say("'nanny src' takes the nannybasics.lua source file. To install a package file, use "
          .. "'nanny update " .. path .. "'.")
        return
      end
      local fh = io.open(src_file(), "w")
      if fh then fh:write(path) ; fh:close() end
      N.SRC = path
      say(path == "" and "back to the built-in copy from the next start." or
          ("loading from " .. path .. "; 'nanny reload' now."))
    end
  elseif verb == "icons" then
    if not ICON_SETS[rest] then
      say("icons: " .. N.iconSet .. ". 'nanny icons art', 'nanny icons dark' or 'nanny icons emoji' to switch.")
      return
    end
    if rest == "art" then N.ARTDIR = nil end
    N.iconSet = rest
    local fh = io.open(icons_file(), "w")
    if fh then fh:write(rest) ; fh:close() end
    if N.guildName == "Strigoi" then N.guild("Guild.Strigoi", {}) end
    say("icons: " .. rest .. ".")
  elseif verb == "encoding" then
    if rest == "on" or rest == "off" then
      if not N.encoding(rest == "on") then return end
    end
    say(N.encOn and "encoding repair on: the game is read as Latin-1, and other players' " ..
        "UTF-8 and Windows text is turned back into å, ä and ö. 'nanny encoding off' undoes it."
        or "encoding repair off. 'nanny encoding on' repairs å, ä and ö sent by other players' clients.")
  elseif N.verbs and verb and N.verbs[verb] then
    N.verbs[verb](rest)
  elseif arg == "reload" then
    if N.SRC == "" then say("no source file set: 'nanny src <path to nannybasics.lua>' first.") return end
    local ok, err = N.load_file()
    if not ok then cecho("\n<red>[nanny]: reload failed: " .. tostring(err) .. "\n<reset>") end
  else
    local names = {}
    for k, n in pairs(N.seen) do names[#names + 1] = k .. " x" .. n end
    table.sort(names)
    say("received: " .. (#names > 0 and table.concat(names, ", ") or "nothing yet") ..
        "\n  A pane that stays empty has had nothing from the game yet. Mudlet's own GMCP setting has to be on." ..
        "\n  'nanny help' lists the commands. This is NannyBasics " .. N.VERSION .. ".")
  end
end

-- ================= startup ========================================================

N._lh = nil   -- recompute the text-row height on each load (code or font may have changed)
component("vitals", { build = build_vitals, hint_h = 2 * N.BAR })
component("channels", { build = build_channels, fit = fit_channels, refresh = build_channels })
component("status", { build = build_status, hint_h = status_card_h(), fit = fit_status })
component("cooldowns", { build = build_cooldowns, hint_h = N.cd_card_h(), fit = fit_cooldowns })
component("party", { build = build_party, fit = function() if N.party_backdrop then N.party_backdrop() end end })
component("guild", { build = build_guild, hint_h = guild_card_h(), fit = fit_guild })
component("log", { build = build_log })
style_guild()
style_status()   -- a reload keeps the old widgets; give them the current styles
if not N.tabs["All"] then N.tab("All") end
N.select(N.current or "All")
if N.pulseTimer then killTimer(N.pulseTimer) ; N.pulseTimer = nil end
N.vitals(at("Char.Vitals"))
N.foe_show(at("Char.Foe"))
-- Need fields still in gmcp at load were left by a copy that did not clear them, so they are
-- stale: drop them, as a restart would. Then draw the last message as read.
local cs = at("Char.Status")
if type(cs) == "table" then
  for _, k in ipairs(STATUS_SOMETIMES) do
    if cs[k] ~= nil then N.status_consume(cs) ; N.status_consume(N.st) ; break end
  end
end
N.status(next(N.st) and N.st or cs)
N.party(at("Party.Info") or at("Group.Info"))
for k, v in pairs(type(at("Guild")) == "table" and at("Guild") or {}) do
  if N.GUILD_PANES[k] then N.guild("Guild." .. k, v) end
end
for k in pairs(N.STRIP_GUILDS) do
  if type(at("Guild." .. k)) == "table" then N.stripG[k] = at("Guild." .. k) ; restyle() end
end
-- re-render the card every 20s so XP/hr stays live (and decays) between Char.Status messages
if N.rateTimer then killTimer(N.rateTimer) ; N.rateTimer = nil end
N.rateTimer = tempTimer(20, function() if next(N.st) then N.status(N.st) end end, true)
-- count the Strigoi cooldown bars and the barkskin bar down between messages
if N.cdTimer then killTimer(N.cdTimer) ; N.cdTimer = nil end
N.cdTimer = tempTimer(1, function()
  if (N.guildName == "Strigoi" and (next(N.cd.on) or next(N.sbuffs.on))) or next(TM.on) or delight_shown() then
    N.draw_cooldowns()
  end
  if N.guildName == "Druid" and next(N.buffs.on) then N.draw_bark() end
  if N.guildName == "Strigoi" and N.sbuffs.on.harvest then N.harvest_expire() ; restyle() end
  if N.guildName == "Strigoi" and next(N.cd.on) then N.cd_expire() end
  N.rot_tick()
end, true)
N.draw_cooldowns()
N.relayout()
N.register()
if N.encOn then N.encoding(true) end
if N.rotTrig then killTrigger(N.rotTrig) end
N.rotTrig = tempRegexTrigger(ROT_REFUSED, function() N.rot_refusal(matches[2]) end)
-- a reload may know a tab's command better (the list, a fix): each tab works it out again
-- and every tab is drawn again in the current look
for _, t in pairs(N.tabs or {}) do pcall(N.chat_input, t) end
if N.tabs and next(N.tabs) then pcall(N.chat_redraw) end
if N.rotSentId then killAnonymousEventHandler(N.rotSentId) end
N.rotSentId = registerAnonymousEventHandler("sysDataSendRequest", function(...) N.rot_sent(...) end)
if N.cdSentId then killAnonymousEventHandler(N.cdSentId) end
N.cdSentId = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) N.cd_sent(cmd) end)
for _, t in ipairs(N.cdLineTrigs or {}) do killTrigger(t) end
N.cdLineTrigs = {}
for _, e in ipairs(N.CD_LINES) do
  N.cdLineTrigs[#N.cdLineTrigs + 1] = tempTrigger(e[1], function() N.cd_line(line) end)
end
if N.tomeTrig then killTrigger(N.tomeTrig) end
N.tomeTrig = tempRegexTrigger(TOME_LINES, function() N.tome_line(matches[2]) end)
if N.harvestTrig then killTrigger(N.harvestTrig) end
N.harvestTrig = tempRegexTrigger(HARVEST_LINES, function() N.harvest_line(matches[2], matches[1]) end)
if N.delightTrig then killTrigger(N.delightTrig) end
N.delightTrig = tempRegexTrigger(DELIGHT_LINES, function() N.delight_line(matches[2]) end)
for _, k in ipairs({ "panaMadeT", "panaUsedT", "panaHeadT", "panaInvT" }) do
  if N[k] then killTrigger(N[k]) end
end
N.panaMadeT = tempRegexTrigger(N.PANA_MADE, function() N.pana_made() end)
N.panaUsedT = tempRegexTrigger(N.PANA_USED, function() N.pana_used() end)
N.panaHeadT = tempRegexTrigger(N.PANA_HEAD, function() N.pana_head() end)
N.panaInvT = tempRegexTrigger(N.PANA_INV, function() N.pana_inv(matches[2]) end)
if N.delightSentId then killAnonymousEventHandler(N.delightSentId) end
N.delightSentId = registerAnonymousEventHandler("sysDataSendRequest", function() N.delight_sent() end)
N.delight_vitals(at("Char.Vitals"))
if N.tomeSentId then killAnonymousEventHandler(N.tomeSentId) end
N.tomeSentId = registerAnonymousEventHandler("sysDataSendRequest", function(...) N.tome_sent(...) end)
if N.chatSentId then killAnonymousEventHandler(N.chatSentId) end
N.chatSentId = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) N.chat_sent(cmd) end)
rot_bind()
-- Ctrl+Enter and Shift+Enter are Mudlet's own in a command line; Alt+Enter reaches a binding
if N.chatKey then pcall(killKey, N.chatKey) ; N.chatKey = nil end
if type(tempKey) == "function" and type(mudlet) == "table" and mudlet.key and mudlet.keymodifier then
  N.chatKey = tempKey(mudlet.keymodifier.Alt, mudlet.key.Return, function() N.chat_from_main() end)
end
N.rot_foe(at("Char.Foe"))
if N.alias then killAlias(N.alias) end
N.alias = tempAlias("^nanny(?:\\s+(.+))?$", function() N.cmd(matches[2]) end)
if type(gmcp) == "table" then N.hello() end
say("NannyBasics " .. N.VERSION .. " loaded. Type 'nanny' for commands.")
-- once per session, not on every reload; a few seconds in, after the profile has settled
if not N._checked and type(tempTimer) == "function" then
  N._checked = true
  tempTimer(5, function() pcall(N.check_latest) end)
end
-- development: the modules the build puts after this body, read from beside the source file
if N.fromFile then
  local dir = N.SRC:match("^(.*)[/\\][^/\\]+$")
  for _, f in ipairs({ "chatcmds.lua", "banner.lua", "clicks.lua", "strip.lua", "complete.lua", "chatweb.lua", "chatfilter.lua", "profile.lua", "vikings.lua", "khorne.lua", "dark.lua", "rows.lua", "peek.lua", "timers.lua", "ones.lua", "killfx.lua", "foehp.lua", "foresee.lua", "alerts.lua", "settings.lua", "glow.lua", "import.lua", "leave.lua" }) do
    local ok, err = pcall(dofile, (dir or ".") .. "/" .. f)
    if not ok then cecho("\n<red>[nanny]: " .. f .. ": " .. tostring(err) .. "\n<reset>") end
  end
end
-- Mudlet's starter interface would draw a second map, chat and bars over ours
if type(tempTimer) == "function" then
  tempTimer(3, function()
    if type(MudletBorders) == "table" and MudletBorders.claim_screen
       and MudletBorders.claim_screen("NannyBasics") then
      say("Mudlet's starter interface has stepped aside for NannyBasics; 'baseui show' brings it back.")
    end
  end)
end
