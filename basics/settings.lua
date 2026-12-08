-- settings.lua: one floating window for the package's choices, opened by the banner's cog,
-- a pane's right-click or 'nanny settings', and closed again when done. Each row is a link.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.settings = N.settings or {}
local S = N.settings

S.W, S.H = 560, 520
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
  if not c.on then txt("   <grey>Sounds are off; the marks and lines still show.\n") end
end

function S.redraw()
  if not (S.con and N.alerts) then return end
  local ok, err = pcall(function()
    S.con:clear()
    if S.first == "party" then S.draw_party() ; S.draw_sound()
    else S.draw_sound() ; S.draw_party() end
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
