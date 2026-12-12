-- complete.lua: words for Tab on the command line, kept to the room you are in. Its exits the
-- room does not list (from your map), the monsters seen there, the words of its description,
-- and what your exa, search and read there answered, which is kept for your next visit.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.complete = N.complete or {}
local C = N.complete

C.MIN = 4                     -- shortest word worth a Tab
C.ROOM_MAX = 40               -- words kept from a room's description, while you are there
C.KEEP_MAX = 24               -- words kept per room from what looking answered, newest last
C.LINES_MAX = 40              -- lines read for one room or one answer
C.COMPASS = { north = 1, south = 1, east = 1, west = 1, northeast = 1, northwest = 1,
  southeast = 1, southwest = 1, up = 1, down = 1 }
-- commands whose answer is worth keeping, and the word they look at
C.LOOKS = { "^exa%a*%s+(.+)$", "^look%s+at%s+(.+)$", "^l%s+at%s+(.+)$", "^look%s+in%s+(.+)$",
  "^search%s*(.*)$", "^read%s+(.+)$" }
-- words too common to be what you meant: never offered from here
C.STOP = {}
for w in ([[about above across after again against along also among another around away back
  because been before behind being below beneath beside besides between beyond both cannot could
  does doing down during each either else enough even ever every exit exits from further have
  having here hers herself himself however inside instead into itself just know like little look
  looks made make many might more most much must near nearly never next nothing obvious often
  once only onto other others ought over perhaps quite rather really same seem seems seen several
  shall should since some something somewhat still such than that their theirs them themselves
  then there these they thing things this those though through thus together too toward towards
  under until upon very want well were what whatever when where whether which while whom whose
  will with within without would your yours yourself special nothing notice anything find found
  appear appears seem seemed]]):gmatch("%a+") do
  C.STOP[w] = true
end
-- words Tab should skip from the game's text too
C.BLACK = { "the", "and", "that", "this", "there", "their", "these", "those", "them", "then",
  "than", "with", "from", "into", "onto", "your", "you", "are", "have", "has", "was", "were",
  "which", "obvious" }

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function able() return type(addCmdLineSuggestion) == "function" and type(removeCmdLineSuggestion) == "function" end

local function on_file() return getMudletHomeDir() .. "/nanny_complete.txt" end
local function keep_file() return getMudletHomeDir() .. "/nanny_complete_rooms.txt" end
if C.on == nil then
  local fh = io.open(on_file(), "r")
  C.on = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end

-- room number -> list of words, from looking there; one line a room: "num word word ..."
function C.load()
  C.kept = {}
  local fh = io.open(keep_file(), "r")
  if not fh then return end
  for l in fh:lines() do
    local num, rest = l:match("^(%d+)%s+(.+)$")
    if num then
      local t = {}
      for w in rest:gmatch("%S+") do t[#t + 1] = w end
      C.kept[tonumber(num)] = t
    end
  end
  fh:close()
end
function C.save()
  local fh = io.open(keep_file(), "w")
  if not fh then return end
  local nums = {}
  for num, t in pairs(C.kept) do if #t > 0 then nums[#nums + 1] = num end end
  table.sort(nums)
  for _, num in ipairs(nums) do fh:write(num, " ", table.concat(C.kept[num], " "), "\n") end
  fh:close()
end
if not C.kept then C.load() end

-- the words of a line worth a Tab, lower case, each once, in order
function C.words(text, out, seen)
  out, seen = out or {}, seen or {}
  text = tostring(text or "")
  if text:find("<", 1, true) and type(NannyXml) == "table" and NannyXml.untag then text = NannyXml.untag(text) end
  for w in text:gsub("\27%[[%d;]*m", ""):gmatch("[%a\128-\255][%a\128-\255'%-]*") do
    w = w:gsub("'s$", ""):gsub("[%-']+$", ""):lower()
    if #w >= C.MIN and not C.STOP[w] and not seen[w] then
      seen[w] = true
      out[#out + 1] = w
    end
  end
  return out, seen
end

-- a monster's name as you would type it: its last word, and any name in capitals
-- ("A very large boar" gives boar, "Bubba the guard" bubba and guard)
function C.mob_words(name)
  local out, seen = {}, {}
  name = tostring(name or ""):gsub("%s*%b()", ""):gsub("[%s%.,!]+$", "")
  local all = {}
  for w in name:gmatch("%S+") do all[#all + 1] = w end
  for i, w in ipairs(all) do
    if i == #all or (i > 1 and w:match("^%u")) or (i == 1 and w:match("^%u") and not w:match("^An?$") and w ~= "The") then
      for _, x in ipairs(C.words(w)) do
        if not seen[x] then seen[x] = true ; out[#out + 1] = x end
      end
    end
  end
  return out
end

-- the room's things, in the hint's order: what looking found (newest first), monsters, description
function C.nouns(num)
  local out, seen = {}, {}
  local function add(w) if not seen[w] then seen[w] = true ; out[#out + 1] = w end end
  local kept = num and C.kept[num] or {}
  for i = #kept, 1, -1 do add(kept[i]) end
  local m = type(elro) == "table" and elro.mobs
  if num and type(m) == "table" and type(m.rows) == "function" then
    local ok, rows = pcall(m.rows, num, true)
    for _, r in ipairs(ok and type(rows) == "table" and rows or {}) do
      for _, w in ipairs(C.mob_words(r[1])) do add(w) end
    end
  end
  for _, w in ipairs(C.room or {}) do add(w) end
  return out
end

-- what Tab offers in room num: exit commands and their later words first, then the room's things
function C.wanted(num)
  local out, seen = {}, {}
  local function add(w)
    if w and w ~= "" and not seen[w] then seen[w] = true ; out[#out + 1] = w end
  end
  local sep = type(getCommandSeparator) == "function" and getCommandSeparator()
  if type(sep) ~= "string" then sep = "" end
  for _, e in ipairs(C.exits or {}) do
    local cmds = e.cmds or { e.dir }
    -- a route of several commands is offered as the room it leads to (C.walks walks it); one
    -- the map cannot name is offered whole, joined by the player's separator
    if e.walk then add(e.walk) cmds = {}
    elseif #cmds > 1 and sep ~= "" then add(table.concat(cmds, sep)) end
    for _, c in ipairs(cmds) do
      if not C.COMPASS[c] then
        if #cmds == 1 or sep == "" then add(c) end
        -- its later words too ('climb m' Tab); the first starts the whole command already
        local rest = c:match("^%S+%s+(.+)$")
        if rest then for _, w in ipairs(C.words(rest)) do add(w) end end
      end
    end
  end
  for _, w in ipairs(C.nouns(num)) do add(w) end
  return out
end

-- the suggestions put to the command line: what this room wants, less what it no longer does
C.added, C.order = C.added or {}, C.order or {}

-- a Mudlet that offers suggestions to Tab in the order they were added; others offer them in no set order
local function ordered()
  return type(mudlet) == "table" and type(mudlet.supports) == "table" and mudlet.supports.orderedCmdLineSuggestions == true
end

-- the command line's suggestions from here become exactly these, added in this order
function C.offer(words)
  local key = table.concat(words, "\n")
  if key == C.offered then return end
  C.offered = key
  for w in pairs(C.added) do pcall(removeCmdLineSuggestion, w) end
  C.added = {}
  for _, w in ipairs(words) do
    if not C.added[w] then pcall(addCmdLineSuggestion, w) ; C.added[w] = true end
  end
end

-- Tab offers the room's words in the hint's order, special exits first. Where Mudlet cannot keep an
-- order, only the hint's first match is offered while a word is typed, so the first Tab gives it.
function C.offer_for(text)
  if not able() then return end
  if ordered() then return C.offer(C.order) end
  local m = C.on and text and C.matches(text)
  C.offer(m and { m[1] } or C.order)
end

function C.refresh()
  if not able() then return end
  C.order = C.on and C.wanted(C.num) or {}
  C.offer_for(nil)
  C.lastLine = nil
end

-- reading the game's lines until the prompt: a room's text after Room.Info, an answer after a look
function C.start(kind, target)
  C.cap = { kind = kind, num = C.num, target = target, words = {}, seen = {}, n = 0 }
  if not C.lineTrig and type(tempRegexTrigger) == "function" then
    C.lineTrig = tempRegexTrigger("^", function() C.line(line) end)
  end
end
function C.line(text)
  local cap = C.cap
  if not cap then return end
  cap.n = cap.n + 1
  if cap.n > C.LINES_MAX then return C.stop() end
  C.words(text, cap.words, cap.seen)
end
function C.stop()
  if C.lineTrig then pcall(killTrigger, C.lineTrig) ; C.lineTrig = nil end
  local cap = C.cap
  C.cap = nil
  if not cap then return end
  if cap.kind == "room" then
    C.room = {}
    for i = 1, math.min(#cap.words, C.ROOM_MAX) do C.room[i] = cap.words[i] end
  elseif cap.num and cap.num > 0 then
    local w = cap.words
    -- an answer of some length means the thing looked at is there: its last word is kept too
    local t = cap.target and C.words(cap.target) or {}
    if #w >= 4 and #t > 0 then table.insert(w, 1, t[#t]) end
    if #w > 0 then C.keep(cap.num, w) end
  end
  C.refresh()
end

-- words found by looking in room num, the newest last, at most KEEP_MAX
function C.keep(num, words)
  local t = C.kept[num] or {}
  for _, w in ipairs(words) do
    for i = #t, 1, -1 do if t[i] == w then table.remove(t, i) end end
    t[#t + 1] = w
  end
  while #t > C.KEEP_MAX do table.remove(t, 1) end
  C.kept[num] = t
  C.save()
end

function C.room_info(v)
  if type(v) ~= "table" then return end
  local num = tonumber(v.num)
  C.num = num and num > 0 and num or nil
  local B = N.banner
  if type(B) == "table" and B.sorted_exits then
    -- a way that came in here is offered on the banner to keep, not as a way out
    C.exits = {}
    for _, e in ipairs(B.sorted_exits(v.exits, num)) do
      if not e.arrived then C.exits[#C.exits + 1] = e end
    end
  else
    C.exits = {}
    for dir in pairs(type(v.exits) == "table" and v.exits or {}) do C.exits[#C.exits + 1] = { dir = dir } end
  end
  C.walks()
  C.room = {}
  if C.on then C.start("room") end
  C.refresh()
end

-- each route's walk word typed alone walks it: an alias per word, for the room you are in.
-- Two routes to rooms of one name get "2", "3" after the word.
function C.walks()
  for _, id in ipairs(C.walkA or {}) do pcall(killAlias, id) end
  C.walkA = {}
  if type(tempAlias) ~= "function" then return end
  local seen = {}
  for _, e in ipairs(C.exits or {}) do
    if e.walk then
      local w, n = e.walk, 1
      while seen[w] do n = n + 1 ; w = e.walk .. " " .. n end
      seen[w], e.walk = true, w
      -- with its article or without: the banner shows it, Tab leaves it out
      local rx = "(?i)^(?:the |an? )?" .. w:gsub("([%^%$%(%)%.%[%]%*%+%-%?%{%}%|\\])", "\\%1") .. "$"
      C.walkA[#C.walkA + 1] = tempAlias(rx, function() N.banner.go(e) end)
    end
  end
end

function C.sent(cmd)
  if not C.on then return end
  cmd = tostring(cmd or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  for _, p in ipairs(C.LOOKS) do
    local target = cmd:match(p)
    if target then
      if C.cap then C.stop() end
      return C.start("look", target)
    end
  end
end

-- ---- the hint: what Tab would offer for the word being typed, above the input line ----
C.HINT_MAX, C.HINT_DT = 16, 0.2
C.HINT_FROM = 2                -- letters typed before the hint offers words
-- a line that ends in one of these wants a thing next: the hint lists the room's things
C.NOUN_VERBS = { "^exa%a*%s+$", "^look%s+at%s+$", "^l%s+at%s+$", "^look%s+in%s+$", "^search%s+$",
  "^read%s+$", "^get%s+$", "^take%s+$", "^open%s+$", "^push%s+$", "^pull%s+$", "^touch%s+$",
  "^kill%s+$", "^consider%s+$" }

-- the room's words that fit the line being typed, in the room's order; nil for none
function C.matches(text)
  text = tostring(text or "")
  local low = text:lower():gsub("^%s+", "")
  local out = {}
  for _, p in ipairs(C.NOUN_VERBS) do
    if low:match(p) then out = C.nouns(C.num) ; break end
  end
  if #out == 0 then
    local part = text:match("([%w_\128-\255]+)$")
    if not part or #low:gsub("%s", "") < C.HINT_FROM then return nil end
    part = part:lower()
    for _, w in ipairs(C.order) do
      if #w > #part and w:sub(1, #part):lower() == part and w:sub(#part + 1, #part + 1):match("[%w_\128-\255]") then
        out[#out + 1] = w
      end
    end
  end
  while #out > C.HINT_MAX do out[#out] = nil end
  return #out > 0 and out or nil
end

local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end

-- the main window's text area, from its size and the borders the panes keep
local function text_area()
  local ok, w, h = pcall(getMainWindowSize)
  if not ok or type(w) ~= "number" then return nil end
  local function b(f) local g = _G[f] ; local o, v = pcall(g) ; return o and tonumber(v) or 0 end
  local l, r, bt = b("getBorderLeft"), b("getBorderRight"), b("getBorderBottom")
  return l, w - r, h - bt
end

-- the rows the typed command fills: a Mudlet that draws the input at the prompt has it on the text's last rows
function N.input_rows()
  local okC, cols = pcall(getColumnCount, "main")
  local okL, typed = pcall(getCmdLine)
  if not (okC and tonumber(cols) and cols > 0 and okL and type(typed) == "string") then return 1 end
  local n = type(utf8) == "table" and utf8.len(typed) or #typed
  return math.max(1, math.ceil(n / math.max(1, cols - 4)))
end

-- the hint: a small box at the bottom right of the text, just above the input line
function C.set_hint(words)
  local rows = N.input_rows()
  local key = words and (table.concat(words, "\n") .. "|" .. rows) or ""
  if key == (C.hintKey or "") then return end
  C.hintKey, C.hintWords = key, words
  if not words then
    if C.hint then pcall(function() C.hint:hide() end) end
    return
  end
  local left, right, bottom = text_area()
  if not left then return end
  local fw = 8                                      -- about a letter's width at 10pt, px
  local maxw = math.floor((right - left) * 0.6)
  local room, used, t = math.floor(maxw / fw) - 6, 0, {}
  for i, w in ipairs(words) do
    if i > 1 and used + #w + 3 + 4 > room then
      t[#t + 1] = "<span style='color:#6f7c92;'>+" .. (#words - i + 1) .. "</span>"
      used = used + 4
      break
    end
    used = used + #w + 3
    t[#t + 1] = esc(w)
  end
  local width = math.min(maxw, (used + 6) * fw + 16)
  local height = 24
  local okF, _, lineH = pcall(calcFontSize, "main")
  lineH = okF and tonumber(lineH) or 0
  if not C.hint then
    C.hint = Geyser.Label:new({ name = "NannyTabHint", x = 0, y = 0, width = 10, height = 10 })
    C.hint:setStyleSheet("background-color: rgba(22,19,31,0.92); border: 1px solid #3a3550;"
      .. " border-radius: 4px; color: #c8d2e4; padding-left: 6px;")
  end
  pcall(function()
    C.hint:move(right - width - 10, bottom - height - 4 - rows * lineH)
    C.hint:resize(width, height)
    C.hint:echo("<span style='font-size:10pt;'><span style='color:#6f7c92;'>Tab&nbsp;</span>"
      .. table.concat(t, " <span style='color:#6f7c92;'>&#183;</span> ") .. "</span>")
    C.hint:setToolTip(esc(table.concat(words, ", ")))
    C.hint:show()
    C.hint:raise()
  end)
end

-- the input line read a few times a second: Mudlet tells nothing of keys, so it is looked at
function C.peek()
  if type(getCmdLine) ~= "function" then return end
  local ok, text = pcall(getCmdLine)
  text = ok and type(text) == "string" and text or ""
  if text == C.lastLine then return end
  C.lastLine = text
  C.set_hint(C.on and C.matches(text) or nil)
  C.offer_for(text)
end


function C.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if rest == "on" or rest == "off" then
    C.on = rest == "on"
    local fh = io.open(on_file(), "w")
    if fh then fh:write(rest, "\n") ; fh:close() end
    C.refresh()
    return say("Tab words for the room: " .. rest .. ".")
  elseif rest == "forget all" then
    C.kept = {}
    C.save() ; C.refresh()
    return say("Forgot what looking found in every room.")
  elseif rest == "forget" then
    if C.num then C.kept[C.num] = nil ; C.save() ; C.refresh() end
    return say("Forgot what looking found here.")
  elseif rest ~= "" then
    return say("nanny complete [on|off|forget [all]]")
  end
  if not able() then return say("This Mudlet has no command-line suggestions; Tab still completes from the text.") end
  local n = 0
  for _ in pairs(C.kept) do n = n + 1 end
  local here = C.wanted(C.num)
  table.sort(here)
  say("Tab words for the room are " .. (C.on and "on" or "off") .. "; " .. n .. " room(s) remember what looking found."
    .. (C.on and ("\nHere: " .. (#here > 0 and table.concat(here, ", ") or "none")) or ""))
end

N.verbs = N.verbs or {}
N.verbs.complete = C.cmd

if type(addCmdLineBlacklist) == "function" then
  for _, w in ipairs(C.BLACK) do pcall(addCmdLineBlacklist, w) end
end
if C.handler then killAnonymousEventHandler(C.handler) end
C.handler = registerAnonymousEventHandler("gmcp.Room.Info", function()
  C.room_info(gmcp.Room and gmcp.Room.Info)
end)
if C.sentId then killAnonymousEventHandler(C.sentId) end
C.sentId = registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) C.sent(cmd) end)
if C.promptTrig then pcall(killTrigger, C.promptTrig) end
if type(tempPromptTrigger) == "function" then C.promptTrig = tempPromptTrigger(function() C.stop() end) end
if C.lineTrig then pcall(killTrigger, C.lineTrig) ; C.lineTrig = nil end
C.cap = nil
if C.peekTimer then pcall(killTimer, C.peekTimer) end
if type(tempTimer) == "function" then C.peekTimer = tempTimer(C.HINT_DT, function() C.peek() end, true) end
if type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info then
  C.room_info(gmcp.Room.Info)
  C.stop()
end
