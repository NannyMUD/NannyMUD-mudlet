-- alerts.lua: sounds for tells and chosen channels, and party warnings (a member low on health,
-- or left behind) by sound, a mark on their party row and a line in the main window.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.alerts = N.alerts or {}
local A = N.alerts

A.SOUNDS = { "ping", "chime", "bell", "knock", "alarm", "drop" }
A.EXT = { wav = true, mp3 = true, ogg = true, flac = true, m4a = true }
A.GAP = 2          -- s: one alert sounds at most this often
A.LOW_BACK = 15    -- %: above the threshold a member climbs before the next warning
A.DEFAULT = {
  on = false, volume = 60, tell = "chime", channels = {},
  low  = { on = true, pct = 30, sound = "alarm", mark = true, line = true },
  away = { on = true, secs = 3, sound = "knock", mark = true, line = true },
  ghosts = true,
}

local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end
local function home() return getMudletHomeDir() end
local function file() return home() .. "/nanny_alerts.lua" end
function A.user_dir() return home() .. "/nanny_sounds" end

local function copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = copy(x) end
  return t
end
local function fill(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then dst[k] = copy(v)
    elseif type(v) == "table" and type(dst[k]) == "table" then fill(dst[k], v) end
  end
end

if not A.cfg then
  A.cfg = {}
  if type(table.load) == "function" then pcall(table.load, file(), A.cfg) end
  fill(A.cfg, A.DEFAULT)
end

function A.save()
  if type(table.save) == "function" then pcall(table.save, file(), A.cfg) end
  if type(N.settings) == "table" and N.settings.redraw then pcall(N.settings.redraw) end
end

-- ---- sounds ----

-- the bundled sounds: beside the source in development, else where the package unpacked them
function A.sound_dir()
  if A.SNDDIR then return A.SNDDIR end
  local dirs = {}
  local src = N.SRC and N.SRC:match("^(.*)[/\\][^/\\]+$")
  if src then dirs[#dirs + 1] = src .. "/sounds" end
  dirs[#dirs + 1] = home() .. "/NannyBasics/sounds"
  for _, d in ipairs(dirs) do
    local fh = io.open(d .. "/ping.wav", "rb")
    if fh then fh:close() ; A.SNDDIR = d:gsub("\\", "/") ; return A.SNDDIR end
  end
  return nil
end

-- the player's own files in nanny_sounds, as "my:<file>"
function A.own_files()
  local out = {}
  if type(lfs) ~= "table" or not lfs.dir then return out end
  pcall(function()
    for f in lfs.dir(A.user_dir()) do
      local ext = f:lower():match("%.(%w+)$")
      if ext and A.EXT[ext] then out[#out + 1] = "my:" .. f end
    end
  end)
  table.sort(out)
  return out
end

function A.can_speak() return type(ttsSpeak) == "function" end

-- every choice in order: none, the bundled sounds, speaking the alert aloud, the player's own
function A.choices()
  local list = { "none" }
  for _, s in ipairs(A.SOUNDS) do list[#list + 1] = s end
  if A.can_speak() then list[#list + 1] = "speak" end
  for _, s in ipairs(A.own_files()) do list[#list + 1] = s end
  return list
end

function A.label(s)
  if not s or s == "none" then return "none" end
  if s == "speak" then return "speak it" end
  local mine = s:match("^my:(.+)$")
  return mine and (mine:gsub("%.%w+$", "")) or s
end

-- the choice after (step 1) or before (step -1) this one, wrapping round
function A.step(cur, step)
  local list = A.choices()
  local at = 1
  for i, s in ipairs(list) do if s == cur then at = i end end
  return list[(at - 1 + step) % #list + 1]
end

function A.path(s)
  if not s or s == "none" or s == "speak" then return nil end
  local mine = s:match("^my:(.+)$")
  if mine then return (A.user_dir() .. "/" .. mine):gsub("\\", "/") end
  local d = A.sound_dir()
  return d and (d .. "/" .. s .. ".wav") or nil
end

-- play one now, whatever the settings say; words are what 'speak' says
function A.sound(s, words)
  if s == "speak" then
    if A.can_speak() and words then return (pcall(ttsSpeak, words)) end
    return false
  end
  local p = A.path(s)
  if not p or type(playSoundFile) ~= "function" then return false end
  local vol = tonumber(A.cfg.volume) or 60
  local ok = pcall(playSoundFile, { name = p, volume = vol, key = "nanny" })
  if not ok then ok = pcall(playSoundFile, p, vol) end
  return ok
end

-- play one if sounds are on, at most once per GAP for the same key
function A.play(s, words, key)
  if not A.cfg.on or not s or s == "none" then return false end
  key = key or s
  A.last = A.last or {}
  local t = now()
  if A.last[key] and t - A.last[key] < A.GAP then return false end
  A.last[key] = t
  return A.sound(s, words)
end

-- ---- chat ----

-- a message has reached its tab; hidden ones and your own never sound
function A.chat(ch, own, talker, text, mine, hidden)
  if mine or hidden then return false end
  if own:sub(1, 1) == "@" then
    if text:sub(1, 4) == "You " then return false end
    return A.play(A.cfg.tell, "Tell from " .. own:sub(2), "tell")
  end
  local s = A.cfg.channels[ch]
  if not s then return false end
  local who = talker ~= "" and (", " .. talker) or ""
  return A.play(s, ch .. who, "ch:" .. ch)
end

-- the sound a chat tab has: a conversation's is the tells' sound
local function tab_key(name) return name:sub(1, 1) == "@" and "tell" or name end
function A.chat_sound(key)
  if key == "tell" then return A.cfg.tell or "none" end
  return A.cfg.channels[key] or "none"
end
function A.set_chat_sound(key, s)
  if key == "tell" then A.cfg.tell = s
  else A.cfg.channels[key] = (s ~= "none") and s or nil end
  A.save()
end

-- a chat tab's right-click: its sound, and the settings
function A.tab_items(name)
  if name == "All" then return {} end
  local key = tab_key(name)
  return { { "Sound: " .. A.label(A.chat_sound(key)) .. " ▸", function() A.pick_menu(key) end } }
end

function A.pick_menu(key)
  if not (type(MudletBorders) == "table" and MudletBorders.popup) then return end
  local cur, items = A.chat_sound(key), {}
  for _, s in ipairs(A.choices()) do
    items[#items + 1] = { (s == cur and "● " or "    ") .. A.label(s), function()
      A.set_chat_sound(key, s)
      if s ~= "none" and not A.cfg.on then A.cfg.on = true ; A.save() end
      A.sound(s, key == "tell" and "Tell" or key)
    end }
  end
  items[#items + 1] = { "Settings…", function() if N.settings then N.settings.open() end end }
  MudletBorders.popup(items)
end

-- ---- party ----

A.st = A.st or {}   -- by member name: { here, low, away, row, timer }

local function pct(m)
  local p = tonumber(m.hppct)
  if not p and tonumber(m.hp) and tonumber(m.maxhp) and tonumber(m.maxhp) > 0 then
    p = 100 * tonumber(m.hp) / tonumber(m.maxhp)
  end
  return p
end

function A.fire(kind, name, p)
  local c = A.cfg[kind]
  local text = kind == "low" and string.format("%s is low on health (%d%%).", name, math.floor(p + 0.5))
               or (name .. " is no longer with you.")
  if c.line then cecho("\n<red>[party] <white>" .. text .. "\n<reset>") end
  A.play(c.sound, kind == "low" and (name .. " is low") or (name .. " is left behind"), kind .. ":" .. name)
end

local function stop_timer(s)
  if s.timer then pcall(killTimer, s.timer) ; s.timer = nil end
end

-- ---- the party pane's HP bars: a loss leaves a pale ghost up to the old level, which then drains ----
A.GHOST_HOLD, A.GHOST_RATE, A.GHOST_DT = 0.6, 0.8, 0.05
A.GHOST_CSS = "background-color: rgba(255,225,210,0.75); border-radius: 3px;"
A.fx = A.fx or {}

function A.ghosts_draw()
  local by = {}
  if A.cfg.ghosts then
    for _, f in pairs(A.fx) do
      if f.top and f.top > f.frac then by[f.row] = f end
    end
  end
  for i, r in ipairs(N.partyRows or {}) do
    local f = by[i]
    if f and not r.ghost then
      pcall(function()
        r.ghost = Geyser.Label:new({ name = "NPartyGhost" .. i, x = 0, y = 0, width = 0, height = "100%" }, r.hp)
        r.ghost:setStyleSheet(A.GHOST_CSS)
      end)
      pcall(enableClickthrough, "NPartyGhost" .. i)
    end
    if r.ghost then
      pcall(function()
        if f then
          r.ghost:move(string.format("%.2f%%", f.frac * 100), 0)
          r.ghost:resize(string.format("%.2f%%", (f.top - f.frac) * 100), "100%")
          r.ghost:show()
          r.hp.text:raise()   -- the figures stay readable over the ghost
        else
          r.ghost:hide()
        end
      end)
    end
  end
end

-- one frame: each ghost drains after its hold; the timer stops when none is left
function A.ghosts_tick()
  local t, busy = now(), false
  for _, f in pairs(A.fx) do
    if f.top and t >= (f.hold or 0) then
      f.top = f.top - A.GHOST_RATE * A.GHOST_DT
      if f.top <= f.frac then f.top = nil end
    end
    if f.top then busy = true end
  end
  A.ghosts_draw()
  if not busy and A.ghostTimer then killTimer(A.ghostTimer) ; A.ghostTimer = nil end
end

-- every member's HP from one party message, yours included
function A.hits(ms)
  local seen, busy = {}, false
  for i, m in ipairs(type(ms) == "table" and ms or {}) do
    local name, p = tostring(m.name or ""), pct(m)
    if name ~= "" and p then
      seen[name] = true
      local frac = math.max(0, math.min(1, p / 100))
      local f = A.fx[name]
      if not f then
        f = { frac = frac }
        A.fx[name] = f
      elseif frac < f.frac then
        f.top = math.max(f.top or f.frac, f.frac)
        f.hold = now() + A.GHOST_HOLD
      elseif f.top and frac >= f.top then
        f.top = nil
      end
      f.frac, f.row = frac, i
      if f.top then busy = true end
    end
  end
  for name in pairs(A.fx) do
    if not seen[name] then A.fx[name] = nil end
  end
  A.ghosts_draw()
  if busy and A.cfg.ghosts and not A.ghostTimer and type(tempTimer) == "function" then
    A.ghostTimer = tempTimer(A.GHOST_DT, A.ghosts_tick, true)
  end
end

-- one party message: the members in the pane's order
function A.party(ms)
  A.hits(ms)
  local me = N.st and N.st.name and tostring(N.st.name):lower()
  local seen = {}
  for i, m in ipairs(type(ms) == "table" and ms or {}) do
    local name = tostring(m.name or "")
    if name ~= "" and name:lower() ~= me then
      seen[name] = true
      local s = A.st[name]
      local first = s == nil
      if first then s = {} ; A.st[name] = s end
      s.row = i
      local lo, p = A.cfg.low, pct(m)
      if p and lo.on and p < lo.pct and not s.low then
        s.low = true
        A.fire("low", name, p)
      elseif p and s.low and (not lo.on or p >= math.min(100, lo.pct + A.LOW_BACK)) then
        s.low = nil
      end
      -- a member who never follows is apart on purpose
      local here = tonumber(m.here) == 1 or tonumber(m.never) == 1
      local aw = A.cfg.away
      if here then
        stop_timer(s) ; s.away = nil
      elseif first then
        s.away = true
      elseif s.here and aw.on then
        -- following, they arrive a beat after you: only a member still away later is behind
        stop_timer(s)
        s.timer = tempTimer(tonumber(aw.secs) or 3, function()
          s.timer = nil
          if A.st[name] == s and not s.here then
            s.away = true
            A.fire("away", name)
            A.restyle()
          end
        end)
      end
      s.here = here
    end
  end
  for name, s in pairs(A.st) do
    if not seen[name] then stop_timer(s) ; A.st[name] = nil end
  end
  A.restyle()
end

function A.row_css(s)
  local base = N.PARTY_NAME_CSS or "color: #cfcfcf; font-weight: bold; font-size: 9pt;"
  local bg = "rgba(0,0,0,0)"
  if s and s.low and A.cfg.low.on and A.cfg.low.mark then bg = "rgba(176,48,48,0.55)"
  elseif s and s.away and A.cfg.away.on and A.cfg.away.mark then bg = "rgba(190,130,30,0.45)" end
  return "background-color: " .. bg .. "; border-radius: 3px; " .. base
end

-- the party pane's name rows marked by each member's state
function A.restyle()
  local rows = N.partyRows or {}
  local by = {}
  for _, s in pairs(A.st) do if s.row then by[s.row] = s end end
  for i, r in ipairs(rows) do
    pcall(function() r.name:setStyleSheet(A.row_css(by[i])) end)
  end
end

-- ---- command ----

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end

function A.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if rest == "on" or rest == "off" then
    A.cfg.on = rest == "on" ; A.save()
    say("sounds are " .. rest .. ".")
  elseif rest:match("^test") then
    local s = rest:match("^test%s+(%S+)$") or "chime"
    if not A.sound(s, "Test") then say("could not play '" .. s .. "'.") end
  elseif rest == "" then
    if N.settings then N.settings.open("sound") end
  else
    say("'nanny sound' opens the settings; 'nanny sound on|off', 'nanny sound test [name]'.")
  end
end

N.verbs = N.verbs or {}
N.verbs.sound = A.cmd

return A
