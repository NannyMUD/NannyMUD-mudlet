-- rows.lua: tells the game how many rows the main window shows ('stty rows <n>'), so its pager
-- fills the window. Rows only: the columns are the player's own. Sent once per login and when
-- the count changes, and only while an ordinary prompt waits, never into a question.

NannyBasics = NannyBasics or {}
local N = NannyBasics
N.rows = N.rows or {}
local R = N.rows

R.MIN, R.MAX = 10, 1000
R.QUIET = 1          -- seconds the prompt must have waited, so nothing typed is still on its way
R.SEEN = 5           -- a customised prompt counts as ordinary after this many

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "<reset>\n") end
local function file() return getMudletHomeDir() .. "/nanny_rows.txt" end

if R.on == nil then
  local fh = io.open(file(), "r")
  R.on = not (fh and fh:read("*l") == "off")
  if fh then fh:close() end
end
R.shapes = R.shapes or {}

-- nil while the window is scrolled back: the count is then only the upper part's
function R.count()
  local okS, at = pcall(getScroll, "main")
  local okL, last = pcall(getLastLineNumber, "main")
  if okS and okL and tonumber(at) and tonumber(last) and at < last - 2 then return nil end
  local ok, n = pcall(getRowCount, "main")
  n = ok and tonumber(n)
  if not n or n < 1 then return nil end
  return math.max(R.MIN, math.min(R.MAX, math.floor(n)))
end

-- The game's bare prompts, or a customised one: the shape seen most often, whatever its numbers
function R.ordinary(s)
  if NannyXml and NannyXml.untag then s = NannyXml.untag(s) end
  if s:find("[Pp]ress return") then return false end
  if s:match("^~?>%s*$") then return true end
  local shape = s:gsub("%d+", "#")
  R.shapes[shape] = (R.shapes[shape] or 0) + 1
  local n = R.shapes[shape]
  if n < R.SEEN then return false end
  for _, m in pairs(R.shapes) do if m > n then return false end end
  return true
end

local function hush_end()
  if R.hushT then pcall(killTrigger, R.hushT) end
  if R.hushTimer then pcall(killTimer, R.hushTimer) end
  R.hushT, R.hushTimer = nil, nil
end

-- the game answers "Ok.", which is kept off the screen up to the next prompt
local function hush()
  hush_end()
  R.hushT = tempRegexTrigger("^Ok\\.$", function() deleteLine() ; hush_end() end)
  R.hushTimer = tempTimer(5, hush_end)
end

function R.check()
  R.timer = nil
  if not (R.on and R.waiting) then return end
  local n = R.count()
  if not n or n == R.sent then return end
  R.sent, R.waiting = n, false
  hush()
  R.own = true
  send("stty rows " .. n, false)
  R.own = false
end

function R.soon()
  if R.timer then pcall(killTimer, R.timer) end
  R.timer = tempTimer(R.QUIET, R.check)
end

function R.prompt(s)
  hush_end()
  R.waiting = R.ordinary(s)
  if R.on and R.waiting and R.count() ~= R.sent then R.soon() end
end

-- anything sent may open a question, so wait for the next prompt
function R.sending(cmd)
  if R.own then return end
  R.waiting = false
  if R.on and not R.told and tostring(cmd):match("^%s*stty%s+rows%s+%d") then
    R.told = true
    say("the rows follow the window's height and will be set again. 'nanny rows off' keeps yours.")
  end
end

function R.set(on)
  R.on = on
  local fh = io.open(file(), "w")
  if fh then fh:write(on and "on" or "off") ; fh:close() end
  R.sent = nil
  if on then R.soon() end
end

function R.cmd(rest)
  rest = (rest or ""):lower():gsub("%s+", "")
  if rest == "on" or rest == "off" then R.set(rest == "on")
  elseif rest ~= "" then say("'nanny rows on' or 'nanny rows off'.") return end
  if R.on then
    local n = R.count() or R.sent
    say("the game's pager follows the window's height" .. (n and (", now " .. n .. " rows") or "")
      .. ". 'nanny rows off' leaves the rows to you.")
  else
    say("the rows are yours to set, with the game's 'stty rows <number>'. 'nanny rows on' sets them from the window.")
  end
end

for _, id in ipairs(R.handlers or {}) do pcall(killAnonymousEventHandler, id) end
R.handlers = {
  registerAnonymousEventHandler("sysConnectionEvent", function()
    R.sent, R.waiting, R.shapes = nil, false, {}
  end),
  registerAnonymousEventHandler("sysDisconnectionEvent", function() R.waiting = false end),
  registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) R.sending(cmd) end),
  registerAnonymousEventHandler("sysWindowResizeEvent", function(_, _, _, name)
    if name == nil or name == "main" then R.soon() end
  end),
  registerAnonymousEventHandler("MudletBordersChanged", function() R.soon() end),
}
if type(tempPromptTrigger) == "function" then
  if R.promptT then pcall(killTrigger, R.promptT) end
  R.promptT = tempPromptTrigger(function() R.prompt(line or "") end)
end

N.verbs = N.verbs or {}
N.verbs.rows = R.cmd
