-- Uninstalling NannyBasics: every trigger, timer, key, alias and handler it started is stopped, and
-- the borders go back. Loads what build.py packs, in its order.
--   luajit basics/tests/test_leave.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k)
  if k == "BaseUI" or k == "elro" or k == "NannyXml" then return nil end
  return function() return any end
end })
Geyser = any
gmcp = {}
NannyBasics, MudletBorders = {}, {}
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return "./no-such-folder" end
function calcFontSize() return 8, 15 end
function getMousePosition() return nil end
function getEpoch() return os.time() end
function cecho() end
function getLastLineNumber() return -1 end
yajl = { to_string = function() return "{...}" end }
mudlet = { key = { Return = 1, F5 = 2 }, keymodifier = { Alt = 8, Shift = 4 } }

-- everything started, and where from; one-shot timers end by themselves
local live, n = {}, 0
local function starts(kind, id_of)
  return function(...)
    if id_of and not id_of(...) then return 0 end
    n = n + 1
    live[kind .. n] = debug.traceback("", 2):match("\n%s*([^\n]-:%d+:)[^\n]*") .. " " .. tostring((...))
    return n
  end
end
local function stops(kind) return function(id) live[kind .. tostring(id)] = nil return true end end
tempTimer = starts("timer", function(_, _, again) return again end)
killTimer = stops("timer")
tempTrigger, tempRegexTrigger, tempPromptTrigger = starts("trigger"), starts("trigger"), starts("trigger")
killTrigger = stops("trigger")
tempKey, killKey = starts("key"), stops("key")
tempAlias, killAlias = starts("alias"), stops("alias")
local events = {}
local register = starts("handler")
function registerAnonymousEventHandler(e, f) local id = register(e) events[id] = { e, f } return id end
killAnonymousEventHandler = stops("handler")
local function raise(e, ...)
  local now = {}
  for id, h in pairs(events) do if h[1] == e and live["handler" .. id] then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do if type(f) == "function" then f(e, ...) end end
end
local border = { Left = 0, Right = 0, Top = 0, Bottom = 0 }
for side in pairs(border) do
  _G["setBorder" .. side] = function(v) border[side] = v end
  _G["getBorder" .. side] = function() return border[side] end
end

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
local build = io.open(HERE .. "build.py", "rb")
local tail = build:read("*a"):match("\nfor name in (%b())") ; build:close()
local function load_all()
  for _, f in ipairs({ "border", "xmlcore", "xmlcolours", "changes", "chatcmds", "nannybasics" }) do dofile(HERE .. f .. ".lua") end
  for f in tail:gmatch("'([%w_]+%.lua)'") do dofile(HERE .. f) end
end

local fails = 0
local function check(ok, msg) print((ok and "ok   " or "FAIL ") .. msg) if not ok then fails = fails + 1 end end
local function count() local c = 0 for _ in pairs(live) do c = c + 1 end return c end
local function none(what)
  for k, v in pairs(live) do print("     still there: " .. k .. " from " .. v) end
  check(count() == 0, what)
end
local function spread()
  -- what only runs while something goes on
  gmcp.Char = { Vitals = { hp = 10, maxhp = 100, sp = 5, maxsp = 50 }, Foe = { name = "a rat" } }
  NannyBasics.on_event(nil, "gmcp.Char.Vitals")
  gmcp.Guild = { Strigoi = { stack = {}, level = 3 } }
  NannyBasics.on_event(nil, "gmcp.Guild.Strigoi")
  NannyBasics.on_event(nil, "gmcp.Char.Foe")
  NannyBasics.cmd("rot bind F5")
  NannyBasics.cmd("lag on")
  NannyBasics.cmd("encoding on")
  NannyBasics.timer_start(NannyBasics.TIMERS[1].key, "a rat")
  NannyBasics.pana_flash("up")
  NannyBasics.complete.start("look", "rat")
  NannyBasics.foresee.sent("foresee")
  NannyBasics.cmd("peek")
  NannyBasics.peek.wanted("", true)
end

load_all()
spread()
check(count() > 40, "installed: " .. count() .. " things running")
check(border.Bottom > 0 and border.Right > 0, "...and panes on the edges")
raise("sysUninstallPackage", "SomethingElse")
check(count() > 40, "another package removed: nothing changes")
NannyBasics._updBusy = true
raise("sysUninstallPackage", "NannyBasics")
check(count() > 40 and border.Bottom > 0, "taken out by an update: nothing changes")
NannyBasics._updBusy = nil
raise("sysUninstallPackage", "NannyBasics")
none("removed: nothing is left running")
check(border.Bottom == 0 and border.Right == 0 and border.Top == 0, "...and the borders are given back")
check(next(MudletBorders.slots) == nil, "...with no pane registered")

load_all()
check(count() > 30 and border.Bottom > 0 and border.Right > 0, "installed again: it runs and the panes are back")
spread()

-- with another package's pane beside it, the shared parts stay
MudletBorders.slot("other:pane", { cell = "map", cross = 200, cb = function() end })
NannyXml.listen("other", function() end)
raise("sysUninstallPackage", "NannyBasics")
check(count() == 4, "beside another package: only the shared layout and tag reader go on (" .. count() .. ")")
check(border.Right > 0 and border.Bottom == 0, "...which keeps its own space")

print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
