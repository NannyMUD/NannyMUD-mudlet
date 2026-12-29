-- peek.lua: 'nanny peek', a small pane with the latest lines of another open profile, in their
-- colours, and a line to type to it. The pane asks for them every few seconds; a profile nobody
-- asks reads nothing and takes no commands.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.peek = N.peek or {}
local P = N.peek

P.ID = "nanny:peek"
P.EVERY = 0.3      -- s between two looks at the main window
P.MOST = 12        -- lines copied per look; copying goes letter by letter
P.KEEP = 30        -- lines sent at first, and the most it may fall behind before it skips ahead
P.ASK = 5          -- s between two requests
P.GONE = 12        -- s without a request, or without an answer, that end it
P.SIZE = 10          -- the text size until one is chosen
P.ROWS = 14        -- the pane's height in lines, to begin with
P.HOLD = 1         -- s a line waits, for this window to show the same
P.RECENT = 12      -- s back in this window it is compared with
P.BACK = 600       -- ...and the most lines of it; a walk shows many
P.SAME = 0.6       -- the share of its word pairs found there that makes it the same
P.ANSWER = 4       -- s after a command typed in the pane when everything shows
P.DID = 3          -- s after a command of its own when what the other character does shows
P.AGAIN = 60       -- s in which a line the pane showed already is not shown again
P.HURT = 10        -- s a hit on this character is remembered, until the look that sends it
P.INPUT_H = 32     -- the strip the input line sits in
P.LINE = "NannyPeekInput"
P.WRAP = 76        -- a line this long with the next word on it was broken by the game

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function now() return type(getEpoch) == "function" and getEpoch() or os.time() end
local function file() return getMudletHomeDir() .. "/nanny_peek.txt" end
local function own() return type(getProfileName) == "function" and tostring(getProfileName()) or "" end

-- ---- the profile that is looked at ----

local function text_at(n)
  moveCursor("main", 0, n)
  return getCurrentLine() or ""
end

-- true when the game broke the line only because the next word did not fit; a finished sentence
-- is left alone, since what follows may be another message
local function goes_on(s, after)
  if not s or #s < 60 or after:match("^%s") then return false end
  if s:match("[.!?][\"')]*%s*$") then return false end
  return #s + 1 + #(after:match("^%S+") or "") >= P.WRAP
end

local function dull(s) return s:match("^%s*[>~]*%s*$") ~= nil end   -- empty, or a bare prompt

-- Mudlet drops old lines in blocks, which moves every number: find the last one sent again
local function refind(last)
  for n = last, math.max(0, last - 200), -1 do
    if text_at(n) == P.lastText then return n end
  end
  return math.max(-1, last - P.KEEP)
end

-- the command a line echoes ("> link rat"), when it was sent a moment ago
local function echoed(s)
  local c = s:gsub("^[%s>]+", ""):gsub("%s+$", "")
  local t = P.sentCmds[c]
  return t and now() - t < P.DID and c or nil
end

-- Notes the lines that tell of a hit on this character: the game's xml mode marks an attack on you
-- as <attacked>. A long one goes on in the next line, and only all of it says whether it missed.
function P.xml_line(info)
  if not P.sendT then return end
  if info.text:find("^[> ]*Class: '") then return end   -- the game's list of colours shows each in its own
  for i, s in ipairs(info.spans) do
    if s[3] == "attacked" then
      local half = info.carried.attacked and s[1] == 0 and P.half or {}
      half[#half + 1] = info.text:sub(s[1] + 1, s[1] + s[2])
      P.half = nil
      local open = false
      for _, c in ipairs(i == #info.spans and NannyXml.stack or {}) do open = open or c == "attacked" end
      if open then P.half = half
      elseif not table.concat(half, " "):lower():find("%f[%a]miss") then
        for _, t in ipairs(half) do if t:find("%a") then P.hurt[t] = now() end end
      end
    end
  end
end

local function hurts(s)
  for t, at in pairs(P.hurt) do
    if now() - at > P.HURT then P.hurt[t] = nil
    elseif s:find(t, 1, true) then return true end
  end
  return false
end

local function plain(s) return (s:gsub("<[%d,:]+>", ""):gsub("</?%l>", "")) end
local function bare(s) return (plain(s):gsub("^[%s>]+", ""):gsub("%s+$", "")) end

-- the lines that came since the last look, and in P.echoes those that always show there. The
-- bottom one may still grow (a prompt, then the
-- command typed at it), so it waits until it was the same twice.
function P.read()
  local out, last, before = {}, getLastLineNumber("main"), nil
  local hit = {}
  P.echoes = {}
  if last < 0 then return out end
  if last < P.at then P.at = refind(last) end
  if last - P.at > P.KEEP then P.at = last - P.KEEP end
  while P.at < last and #out < P.MOST do
    local n = P.at + 1
    local s = text_at(n)
    if n == last and (dull(s) or s ~= P.pending) then
      P.pending = s
      break
    end
    if dull(s) then before = nil
    else
      if goes_on(before, s) and #out > 0 then out[#out] = out[#out] .. " " .. copy2decho()
      else out[#out + 1] = copy2decho() end
      P.echoes[#P.echoes + 1] = echoed(s)
      if hurts(s) then hit[#out] = true end
      P.lastText, before = s, s
    end
    P.at = n
  end
  for i in pairs(hit) do P.echoes[#P.echoes + 1] = bare(out[i]) end
  deselect()
  moveCursorEnd("main")
  return out
end

local function me() return type(N.st) == "table" and tostring(N.st.name or "") or "" end

local function vitals()
  local v = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Vitals
  if type(v) ~= "table" or not v.hp then return "" end
  return string.format("hp %s/%s  sp %s/%s", tostring(v.hp), tostring(v.maxhp or "?"),
    tostring(v.sp or "?"), tostring(v.maxsp or "?"))
end

local function send_stop()
  if P.sendT then pcall(killTimer, P.sendT) end
  P.sendT = nil
end

function P.send_tick()
  if now() > P.wantedUntil then return send_stop() end
  local lines, v = P.read(), vitals()
  if #lines == 0 and v == P.sentVitals then return end
  P.sentVitals = v
  raiseGlobalEvent("NannyPeekLines", table.concat(lines, "\n"), v, me(), now() < (P.didAt or 0) + P.DID,
    table.concat(P.echoes, "\n"))
end

-- another profile's pane asks; `who` is part of a profile's name, or empty for any
function P.wanted(who, fresh)
  if who ~= "" and not own():lower():find(who, 1, true) then return end
  P.wantedUntil = now() + P.GONE
  if fresh or not P.sendT then
    P.at = math.max(-1, getLastLineNumber("main") - P.KEEP)
    P.pending, P.lastText = nil, nil
  end
  P.sentVitals = vitals()
  raiseGlobalEvent("NannyPeekLines", "", P.sentVitals, me(), false, "")   -- it is here, even when nothing happens
  if not P.sendT then P.sendT = tempTimer(P.EVERY, function() P.send_tick() end, true) end
end

-- typed in another profile's pane: as if typed here, aliases and separators too
function P.typed(to, text)
  if to ~= own() or now() > P.wantedUntil then return end
  if text == "" then send("") else expandAlias(text) end
end

-- ---- what this window showed already ----
-- "The rat missed Hero." and "The rat missed you." tell the same: names, "you" and "she" count
-- as one word, and verbs lose their ending. Pairs of words are compared, not lines, since the
-- two windows wrap the same message at different words.

local SELF = {}
for w in ("you your yours yourself he him his himself she her hers herself it its itself they them their"):gmatch("%a+") do
  SELF[w] = true
end

function P.words(s)
  local out = {}
  local mine, theirs = me():lower(), P.fromName or ""
  for w in s:lower():gsub("'s?", " "):gmatch("[%w\128-\255]+") do
    if SELF[w] or w == mine or w == theirs then w = "@"
    elseif #w > 3 then w = w:gsub("[es]+$", "") end
    out[#out + 1] = w
  end
  return out
end

local function last_line() return getLastLineNumber("main") end

-- where this window stood, twice a second, so the last few seconds of it can be found
local function mark()
  local m, n, t = P.marks, last_line(), now()
  -- fewer lines than before: old ones were dropped or a prompt taken away, and the rest moved up
  local gone = #m > 0 and m[#m].n - n or 0
  -- further up than counted, since new lines hide part of the drop
  if gone > 0 then for _, x in ipairs(m) do x.n = math.max(0, x.n - gone - math.min(gone, 100)) end end
  m[#m + 1] = { n = n, t = t }
  while #m > 1 and m[2].t < t - P.RECENT do table.remove(m, 1) end
end

local function recent()
  local pairs_, whole = {}, {}
  local last = last_line()
  local ok, lines = pcall(getLines, math.max(0, P.marks[1].n, last - P.BACK), last + 1)
  local before
  for _, l in ipairs(ok and type(lines) == "table" and lines or {}) do
    local w = P.words(l)
    if #w > 0 then whole[table.concat(w, " ")] = true end
    for _, x in ipairs(w) do
      if before then pairs_[before .. " " .. x] = true end
      before = x
    end
  end
  return pairs_, whole
end

local function has(low, word)
  for w in low:gmatch("%a+") do if w == word then return true end end
  return false
end

-- true when the pane showed this very line a moment ago; "you" lines may be said twice
local function again(s, low)
  if has(low, "you") or has(low, "your") then return false end
  local t = P.showed[s]
  P.showed[s] = now()
  return t ~= nil and now() - t < P.AGAIN
end

-- nothing new in it: shown here too, about this character, about "someone" the other one cannot
-- see in the dark, or the health the title has
function P.known(text, pairs_, whole)
  local s = plain(text)
  if s:match("^%W*HP: %d+/%d+%s+SP: %d+/%d+%s*$") then return true end
  local mine = me():lower()
  local low = s:lower()
  if low:match("^%W*an? [%a' %-]+ called [%a' %-]+%.%s*$") and not has(low, "you") and not has(low, "your") then return true end   -- a pet in the room
  if mine ~= "" and low:match("^%W*(%a+)") == mine and not low:find("%f[%a]you") then return true end
  if not low:find(":", 1, true) and not has(low, "you") and not has(low, "your")
    and ((mine ~= "" and has(low, mine)) or has(low, "someone")) then return true end
  local w = P.words(s)
  if #w == 0 or whole[table.concat(w, " ")] then return true end
  if #w == 1 then return again(s, low) end
  local hit = 0
  for i = 2, #w do if pairs_[w[i - 1] .. " " .. w[i]] then hit = hit + 1 end end
  return hit / (#w - 1) >= P.SAME or again(s, low)
end

-- "You create a Ward." after a command: how it went, also when this window saw it happen
local function outcome(text) return plain(text):lower():match("^%W*your?%f[%A]") ~= nil end

-- prints the lines that waited long enough; all of them with `at_once`
function P.show_due(at_once)
  local q, pairs_, whole = P.queue, nil, nil
  while q[1] and (at_once or now() - q[1].at >= P.HOLD) do
    local l = table.remove(q, 1)
    if not pairs_ then pairs_, whole = recent() end
    if l.cmd or (l.did and outcome(l.text)) or not P.known(l.text, pairs_, whole) then P.con:decho(l.text .. "\n") end
  end
end

function P.show_tick() mark() ; P.show_due() end

-- ---- the profile with the pane ----

local function short(name) return (name:gsub("^[Nn]anny[Mm][Uu][Dd]%s+", "")) end

local function title(s)
  if s == P.titleNow then return end
  P.titleNow = s
  if type(MudletBorders) == "table" then MudletBorders.set_title(P.ID, s) end
end

function P.lines(text, v, from, name, did, echoes)
  if not P.shown or (P.who ~= "" and not from:lower():find(P.who, 1, true)) then return end
  -- with several others open and none named, the first that answered stays
  if P.from and P.from ~= from and now() - P.heard <= P.GONE then return end
  -- newer Mudlets show a dimmed hint in an empty line
  if P.from ~= from and P.line and P.line.setPlaceholder then P.line:setPlaceholder("type to " .. short(from)) end
  P.from, P.heard = from, now()
  title(short(from) .. (v ~= "" and ("   " .. v) or ""))
  if name and name ~= "" then P.fromName = name:lower() end
  if text == "" then return end
  if not P.less then P.con:decho(text .. "\n") return end
  -- an answer to what was typed in the pane is wanted, seen before or not
  if now() < (P.freeUntil or 0) then P.show_due(true) ; P.con:decho(text .. "\n") return end
  local cmds = {}
  for c in (echoes or ""):gmatch("[^\n]+") do cmds[c] = true end
  for l in text:gmatch("[^\n]+") do
    P.queue[#P.queue + 1] = { text = l, at = now(), did = did, cmd = cmds[bare(l)] }
  end
end

function P.ask(fresh)
  if P.heard and now() - P.heard > P.GONE then P.from, P.heard = nil, nil end
  if not P.from then title("Peek: no " .. (P.who ~= "" and ("profile '" .. P.who .. "'") or "other profile") .. " with NannyBasics open") end
  raiseGlobalEvent("NannyPeekWant", P.who, fresh and true or false)
end

function P.send(text)
  pcall(clearCmdLine, P.LINE)
  if not P.from then say("no other profile is answering, so nothing was sent.") return end
  P.freeUntil = now() + P.ANSWER
  raiseGlobalEvent("NannyPeekTyped", P.from, tostring(text or ""))
end

-- Alt+Shift+Enter: what is typed on the main line is done by the other character; with the main line
-- empty, what is in the pane's (the key fires there too)
function P.from_main()
  if not P.shown then say("Alt+Shift+Enter sends to the character in the peek pane; 'nanny peek' opens it.") return end
  if not P.from then say("no other profile is answering, so nothing was sent.") return end
  local ok, s = pcall(getCmdLine)
  if ok and s and s:find("%S") then pcall(clearCmdLine) return P.send(s) end
  ok, s = pcall(getCmdLine, P.LINE)
  if ok and s and s:find("%S") then P.send(s) end
end

local function ask_stop()
  if P.askT then pcall(killTimer, P.askT) end
  if P.showT then pcall(killTimer, P.showT) end
  P.askT, P.showT = nil, nil
end

-- the main window's own font, so the text looks the same, only smaller
function P.font()
  local ok, f = pcall(getFont, "main")
  if ok and type(f) == "string" and f ~= "" then pcall(function() P.con:setFont(f) end) end
  pcall(function() P.con:setFontSize(P.size) end)
end

local function look()
  P.font()
  P.from, P.heard, P.titleNow = nil, nil, nil
  P.con:clear()
  ask_stop()
  P.showed = {}
  P.queue, P.marks = {}, { { n = last_line() - 80, t = now() } }
  P.askT = tempTimer(P.ASK, function() P.ask() end, true)
  if P.less then P.showT = tempTimer(0.5, function() P.show_tick() end, true) end
  P.ask(true)
end

local function hidden()
  P.shown = false
  ask_stop()
  pcall(function() P.box:hide() end)
end

local function row_h()
  local ok, _, h = pcall(calcFontSize, P.size)
  return ok and tonumber(h) or 13
end

-- the console with the input line under it, in a pane of w by h
local function fit(w, h)
  P.con:move(0, 0)
  P.con:resize(w, math.max(1, h - (P.line and P.INPUT_H or 0)))
  if not P.line then return end
  P.bg:move(0, h - P.INPUT_H) ; P.bg:resize(w, P.INPUT_H)
  P.line:move(4, h - P.INPUT_H + 3) ; P.line:resize(math.max(20, w - 8), P.INPUT_H - 6)
end

local function build_line()
  if P.line or not Geyser.CommandLine then return end
  P.bg = Geyser.Label:new({ name = "NannyPeekInputBg", x = 0, y = 0, width = 10, height = 10 }, P.box)
  P.bg:setStyleSheet("background-color: #121315;")
  P.line = Geyser.CommandLine:new({ name = P.LINE, x = 0, y = 0, width = 10, height = 10 }, P.box)
  P.line:setStyleSheet("QPlainTextEdit { background-color: #1d1e21; color: #dbdee1; border: 1px solid #2a2c30;"
    .. " border-radius: 6px; padding: 1px 8px; font-size: 10pt; }")
end

function P.place()
  if type(MudletBorders) ~= "table" or not MudletBorders.slot then return end
  if not P.box then
    P.box = Geyser.Container:new({ name = "NB_peek", x = 0, y = 0, width = 100, height = 100 })
    P.con = Geyser.MiniConsole:new({ name = "NannyPeekText", x = 0, y = 0, width = "100%", height = "100%",
      autoWrap = true, scrollBar = false, fontSize = P.size, color = "black" }, P.box)
  end
  build_line()
  if P.line then P.line:setAction(function(text) P.send(text) end) end
  MudletBorders.slot(P.ID, {
    cell = (N.place or {}).channels or "c2", cross = N.SIDE_W, hint = P.ROWS * row_h() + P.INPUT_H, order = 28,
    title = P.titleNow or "Peek",
    cb = function(x, y, w, h)
      pcall(function() P.box:show() ; P.box:move(x, y) ; P.box:resize(w, h) ; fit(w, h) end)
      if not P.shown then P.shown = true ; look() end
    end,
    on_hide = hidden,
  })
end

local function save()
  local fh = io.open(file(), "w")
  if fh then fh:write(P.who, "\n", P.size, "\n", P.less and "less" or "all", "\n") ; fh:close() end
end

-- nanny peek [on|off|<part of a profile's name>|any|less|all|size <n>]
function P.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if type(MudletBorders) ~= "table" or not MudletBorders.close then say("this layout cannot show the pane.") return end
  if rest == "off" or (rest == "" and P.shown) then
    MudletBorders.close(P.ID)
    say("the peek pane is hidden; 'nanny peek' brings it back.")
    return
  end
  local size = tonumber(rest:match("^size%s+(%d+)$"))
  if rest:match("^size") then
    if not size or size < 6 or size > 40 then say("the peek pane's text size is " .. P.size .. "; 'nanny peek size 11' changes it.") return end
    P.size = size
    save()
    if P.shown then look() end
    say("the peek pane's text size: " .. size .. ".")
    return
  end
  if rest == "less" or rest == "all" then
    P.less = rest == "less"
    save()
    if P.shown then look() end
    say(P.less and "the peek pane leaves out what this window shows too. 'nanny peek all' shows everything."
      or "the peek pane shows everything. 'nanny peek less' leaves out what this window shows too.")
    return
  end
  if rest == "any" then P.who = ""
  elseif rest ~= "" and rest ~= "on" then P.who = rest end
  save()
  local was = P.shown
  P.place()
  MudletBorders.open(P.ID)
  if was then look() end
  say("the peek pane shows " .. (P.who ~= "" and ("the profile '" .. P.who .. "'") or "your other open profile")
    .. ". It needs this version of NannyBasics there too.")
end

P.who, P.size, P.less = P.who or "", P.size or P.SIZE, P.less ~= false
P.queue, P.marks = P.queue or {}, P.marks or { { n = 0, t = 0 } }
P.showed, P.sentCmds, P.echoes, P.hurt, P.half = P.showed or {}, {}, {}, {}, nil
if type(NannyXml) == "table" and NannyXml.on_line then NannyXml.on_line("peek", function(i) N.peek.xml_line(i) end) end
P.at, P.wantedUntil = P.at or -1, P.wantedUntil or 0
for _, id in ipairs(P.handlers or {}) do pcall(killAnonymousEventHandler, id) end
P.handlers = {}
send_stop()
ask_stop()
P.shown = false
if type(registerAnonymousEventHandler) == "function" then
  P.handlers[1] = registerAnonymousEventHandler("NannyPeekWant", function(_, who, fresh) P.wanted(who or "", fresh) end)
  P.handlers[2] = registerAnonymousEventHandler("NannyPeekLines", function(_, text, v, name, did, echoes, from)
    P.lines(text or "", v or "", tostring(from or ""), name, did, echoes)
  end)
  P.handlers[4] = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd)
    -- only while a pane looks, and only for as long as its echo takes
    P.didAt = now()
    for c, t in pairs(P.sentCmds) do if P.didAt - t >= P.DID then P.sentCmds[c] = nil end end
    if P.sendT and type(cmd) == "string" then P.sentCmds[cmd] = P.didAt end
  end)
  P.handlers[3] = registerAnonymousEventHandler("NannyPeekTyped", function(_, to, text) P.typed(to, text or "") end)
end

if P.key then pcall(killKey, P.key) ; P.key = nil end
if type(tempKey) == "function" and type(mudlet) == "table" and mudlet.key and mudlet.keymodifier then
  P.key = tempKey(mudlet.keymodifier.Alt + mudlet.keymodifier.Shift, mudlet.key.Return, function() N.peek.from_main() end)
end

N.verbs = N.verbs or {}
N.verbs.peek = P.cmd

-- used before: the pane is back, or stays closed when its X was clicked
local fh = io.open(file(), "r")
if fh then
  P.who = fh:read("*l") or ""
  P.size = tonumber(fh:read("*l")) or P.size
  P.less = fh:read("*l") ~= "all"
  fh:close()
  P.place()
end
