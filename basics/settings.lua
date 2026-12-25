-- settings.lua: one floating window for the package's choices, opened by the banner's cog,
-- a pane's right-click or 'nanny settings', and closed again when done. Each row is a link.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.settings = N.settings or {}
local S = N.settings

S.W, S.H = 600, 820
S.COL = 16   -- the width of a row's name

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end

function S.build()
  if S.win then return end
  S.win = Geyser.UserWindow:new({ name = "NannySettings", titleText = "NannyBasics settings",
    x = 120, y = 120, width = S.W, height = S.H, autoDock = false })
  S.con = Geyser.MiniConsole:new({ name = "NannySettingsText", x = 0, y = 0, width = "100%",
    height = "100%", color = "black", fontSize = 10, scrollBar = true, autoWrap = true }, S.win)
end

-- section: "sound" or "party" goes first
function S.open(section)
  S.build()
  S.first = section
  pcall(function() S.win:show() end)
  S.redraw()
end

function S.close() if S.win then pcall(function() S.win:hide() end) end end

-- ---- drawing ----

local function txt(s) S.con:cecho(s) end
local function link(s, fn, hint) S.con:cechoLink(s, fn, hint or "", true) end
local function pad(s, n) s = tostring(s) ; return s .. string.rep(" ", math.max(1, n - #s)) end

local function check(on, label, fn, hint)
  link(on and "<green>[✓]" or "<grey>[ ]", fn, hint)
  link((on and "<white> " or "<grey> ") .. label, fn, hint)
end

-- a number with − and + beside it
local function number(v, unit, fn, step, lo, hi)
  link("<cyan>[−]", function() fn(math.max(lo, v - step)) end, "less")
  txt(string.format("<white> %3d%s ", v, unit))
  link("<cyan>[+]", function() fn(math.min(hi, v + step)) end, "more")
end

-- a sound choice: ‹ name › steps through them, ▶ plays it
local function picker(cur, set, words)
  local A = N.alerts
  link("<cyan>‹", function() set(A.step(cur, -1)) end, "the one before")
  txt(" <yellow>" .. pad(A.label(cur), 12))
  link("<cyan>›", function() set(A.step(cur, 1)) end, "the next one")
  txt("  ")
  if cur ~= "none" then
    link("<green>▶", function()
      if not A.sound(cur, words) then say("could not play '" .. A.label(cur) .. "'.") end
    end, "play it")
  end
end

-- the channels with a tab or a sound
local function channels()
  local A, seen, out = N.alerts, {}, {}
  for name in pairs(N.tabs or {}) do
    if name ~= "All" and name:sub(1, 1) ~= "@" then seen[name] = true end
  end
  for name in pairs(A.cfg.channels) do seen[name] = true end
  for name in pairs(seen) do out[#out + 1] = name end
  table.sort(out)
  return out
end

local function own_folder()
  local A = N.alerts
  local d = A.user_dir()
  if type(lfs) == "table" and lfs.mkdir then pcall(lfs.mkdir, d) end
  if type(openUrl) == "function" then openUrl("file:///" .. d:gsub("\\", "/")) end
end

function S.draw_sound()
  local A = N.alerts
  local c = A.cfg
  local function set(fn) return function(v) fn(v) ; A.save() end end
  txt("\n<orange> SOUNDS\n")
  txt("   ") ; check(c.on, "Play sounds", function() c.on = not c.on ; A.save() end,
    "all of them, the party's included") ; txt("\n")
  txt("   <white>" .. pad("Volume", S.COL))
  number(c.volume, "%", set(function(v) c.volume = v ; A.sound("ping") end), 10, 10, 100)
  txt("\n")
  txt("   <white>" .. pad("Tells", S.COL))
  picker(c.tell or "none", set(function(v) c.tell = v end), "Tell from Bob") ; txt("\n")
  txt("   <white>Channels\n")
  local list = channels()
  if #list == 0 then txt("     <grey>each channel shows here once it has a message\n") end
  for _, ch in ipairs(list) do
    txt("     <white>" .. pad(ch, S.COL - 2))
    picker(A.chat_sound(ch), set(function(v) A.cfg.channels[ch] = (v ~= "none") and v or nil end), ch .. ", Bob")
    txt("\n")
  end
  txt("   <grey>Your own sounds: put .wav, .mp3 or .ogg files in\n   <grey>" .. A.user_dir() .. "\n   ")
  link("<cyan>[open the folder]", own_folder, "makes it if it is not there")
  txt("  ")
  link("<cyan>[look again]", function() S.redraw() end, "after adding files")
  txt("\n")
end

-- NannySounds' own choices, when it is installed
function S.draw_game_sounds()
  local G = NannySounds
  if type(G) ~= "table" or type(G.cfg) ~= "table" or not G.save_cfg then return end
  local c = G.cfg
  local function apply(key, v)
    c[key] = v
    G.save_cfg()
    if (key == "volume" or key == "ambvol") and G.amb_restart then G.amb_restart()
    elseif (key == "on" or key == "ambience") and G.amb_update then G.amb_update() end
    S.redraw()
  end
  local function toggle(key, label, hint)
    check(c[key], label, function() apply(key, not c[key]) end, hint)
  end
  txt("\n<orange> GAME SOUNDS <grey>(NannySounds)\n")
  txt("   ") ; toggle("on", "Play the game's sounds", "fights, deaths, wielding, emotes and the place you are in") ; txt("\n")
  txt("   <white>" .. pad("Volume", S.COL)) ; number(c.volume, "%", function(v) apply("volume", v) end, 5, 0, 100) ; txt("\n")
  txt("   <white>" .. pad("Others' fights", S.COL)) ; number(c.others, "%", function(v) apply("others", v) end, 5, 0, 100)
  txt("  <grey>of the volume\n")
  txt("   ") ; toggle("combat", "Fights", "hits, misses and spells")
  txt("   ") ; toggle("events", "Events", "deaths, wielding, wearing, logins and sales")
  txt("   ") ; toggle("souls", "Emotes") ; txt("\n")
  txt("   ") ; toggle("voices", "Voices", "grunts and cries in your own fight")
  txt("   ") ; toggle("reverb", "Echo", "sounds as heard in the kind of place you are in") ; txt("\n")
  txt("   ") ; toggle("ambience", pad("Ambience", S.COL - 4), "the sound of the place you are in")
  number(c.ambvol, "%", function(v) apply("ambvol", v) end, 5, 0, 100) ; txt("  <grey>of the volume\n")
  txt("   <grey>More with 'nanny sfx'.\n")
end

local function alert_rows(kind, title, num)
  local A = N.alerts
  local c = A.cfg[kind]
  local function save() A.save() end
  txt("   ") ; check(c.on, pad(title, S.COL - 4), function() c.on = not c.on ; save() end)
  num() ; txt("\n")
  txt("       <grey>sound ") ; picker(c.sound, function(v) c.sound = v ; save() end,
    kind == "low" and "Bob is low" or "Bob is left behind")
  txt("\n       ")
  check(c.mark, "mark their row", function() c.mark = not c.mark ; save() ; A.restyle() end,
    "colours their name in the party pane while it lasts")
  txt("   ")
  check(c.line, "a line in the main window", function() c.line = not c.line ; save() end)
  txt("\n")
end

function S.draw_party()
  local A = N.alerts
  local c = A.cfg
  txt("\n<orange> PARTY ALERTS\n")
  alert_rows("low", "Low health", function()
    txt("<grey>under ")
    number(c.low.pct, "%", function(v) c.low.pct = v ; A.save() end, 5, 5, 95)
  end)
  alert_rows("away", "Left behind", function()
    txt("<grey>after ")
    number(c.away.secs, " s", function(v) c.away.secs = v ; A.save() end, 1, 1, 30)
  end)
  txt("   <grey>A member who never follows is never left behind.\n")
  txt("   ") ; check(c.ghosts, "Show damage on their HP bars", function()
    c.ghosts = not c.ghosts ; A.save() ; A.ghosts_draw()
  end, "what a hit took stays pale on the bar for a moment, then drains away") ; txt("\n")
  if not c.on then txt("   <grey>Sounds are off; the marks and lines still show.\n") end
end

-- the vitals strip's cards; yours always shows
function S.draw_strip()
  local V = N.strip
  if type(V) ~= "table" or not V.set_card then return end
  txt("\n<orange> STRIP\n")
  local rows = {
    { "guild", "Guild card", "what your guild is doing: its level, points, buffs and the harvest" },
    { "foe", "Foe card", "the foe's health, the fight's experience and the running timers" },
  }
  for _, r in ipairs(rows) do
    txt("   ") ; check(V.card_on(r[1]), r[2], function() V.set_card(r[1], not V.card_on(r[1])) ; S.redraw() end, r[3])
    txt("\n")
  end
  txt("   <grey>Your own card, with HP and SP, always shows. A card left out gives its room to the others.\n")
  if V.style ~= "strip" then txt("   <grey>These are for the strip style: 'nanny vitals strip'.\n") end
end

-- the room banner's parts; the room's name always shows
function S.draw_banner()
  local B = N.banner
  if type(B) ~= "table" or not B.set_part then return end
  txt("\n<orange> BANNER\n")
  local rows = {
    { "time", "Clock", "the game's time of day, its weekday and the moon" },
    { "ping", "Latency", "the time from a command to the game's reply" },
    { "chips", "Terrain chips", "an icon for a healing, holy, unholy or shop room" },
    { "marks", "Marks", "the room's names from mapmark, which walk you back here" },
    { "notes", "Notes", "the mapper's notes on the room, the first one beside its icon" },
    { "fullnotes", "Notes in full", "the notes' text on the banner's line, as much as fits beside the room's name" },
    { "mobs", "Monsters", "the monsters the mapper has seen in the room" },
    { "buttons", "Exit buttons", "every way out of the room as a button on the banner's line, also while the rose is elsewhere" },
  }
  for _, r in ipairs(rows) do
    txt("   ") ; check(B.part_on(r[1]), r[2], function() B.set_part(r[1], not B.part_on(r[1])) ; S.redraw() end, r[3])
    txt("\n")
  end
end

function S.draw_pager()
  local R = N.rows
  if type(R) ~= "table" or not R.set then return end
  txt("\n<orange> PAGER\n")
  txt("   ") ; check(R.on, "Pages as tall as the window", function() R.set(not R.on) ; S.redraw() end,
    "sets the game's 'stty rows' from the window's height; the columns are never touched")
  txt("\n")
end

-- the compass rose in one place: the strip, the banner, or none
function S.draw_rose()
  local B = N.banner
  if type(B) ~= "table" or not B.set_rose then return end
  txt("\n<orange> COMPASS ROSE\n")
  txt("   <grey>The room's exits as a compass you click, with up, down and the others beside it.\n   ")
  local where = B.rose_where()
  for _, w in ipairs({ "strip", "banner", "off" }) do
    local label = w == "off" and "Nowhere" or ("In the " .. w)
    link(where == w and "<green>(•)" or "<grey>( )", function() B.set_rose(w) ; S.redraw() end, B.ROSE_WORDS[w])
    link((where == w and "<white> " or "<grey> ") .. label .. "   ", function() B.set_rose(w) ; S.redraw() end, B.ROSE_WORDS[w])
  end
  txt("\n")
end

function S.redraw()
  if not (S.con and N.alerts) then return end
  local ok, err = pcall(function()
    S.con:clear()
    if S.first == "party" then S.draw_party() ; S.draw_sound()
    else S.draw_sound() ; S.draw_party() end
    S.draw_game_sounds()
    S.draw_strip()
    S.draw_rose()
    S.draw_banner()
    S.draw_pager()
    txt("\n ")
    link("<cyan>[close]", S.close, "close this window")
    txt("\n")
  end)
  if not ok then say("settings: " .. tostring(err)) end
end

N.verbs = N.verbs or {}
N.verbs.settings = function(rest)
  local w = (rest or ""):lower():match("^%s*(%a*)")
  S.open((w == "party" or w == "sound") and w or nil)
end

return S
