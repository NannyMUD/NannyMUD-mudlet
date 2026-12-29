-- 'nanny update' and the notice at the start: from the package repository's listing to the swap.
--   luajit basics/tests/test_update.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k)
  if k == "BaseUI" or k == "elro" or k == "NannyXml" or k == "NannyMUDUpdates" then return nil end
  return function() return any end
end })
Geyser, gmcp = any, {}
lfs = { mkdir = function() end }
NannyBasics, MudletBorders = {}, {}
mudlet = { key = {}, keymodifier = {} }
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return "./no-such-folder" end
function calcFontSize() return 8, 15 end
function getEpoch() return os.time() end
function getMousePosition() return nil end
function getLastLineNumber() return -1 end
yajl = { to_string = function() return "{}" end }
function tempTimer() return 0 end
local handlers, n = {}, 0
function registerAnonymousEventHandler(e, f) n = n + 1 handlers[n] = { e, f } return n end
function killAnonymousEventHandler(id) handlers[id] = nil return true end
function cecho() end
local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
for _, f in ipairs({ "border", "xmlcore", "xmlcolours", "changes", "chatcmds", "nannybasics" }) do dofile(HERE .. f .. ".lua") end
local N = NannyBasics
-- only the update's own handlers count below
handlers = {}

local said, asked, timers, pkgs, log, made = "", {}, {}, {}, {}, {}
local dir = "./no-such-folder"
local open, remove = io.open, os.remove
-- the profile's update folder is kept in memory
io.open = function(path, mode)
  if path:sub(1, #dir) ~= dir then return open(path, mode) end
  local s = made[path]
  return s and { read = function() return s end, close = function() end } or nil
end
os.remove = function(path)
  if path:sub(1, #dir) ~= dir then return remove(path) end
  made[path] = nil
end
function cecho(s) said = said .. s end
function tempTimer(_, f) timers[#timers + 1] = f return #timers end
function downloadFile(path, url) asked[#asked + 1] = { path = path, url = url } end
function getPackages() local t = {} for p in pairs(pkgs) do t[#t + 1] = p end return t end
function getPackageInfo(name) return pkgs[name] end
function installPackage(path)
  local name = path:match("([^/]+)%.mpackage$")
  log[#log + 1] = "in " .. name
  pkgs[name] = "new"
  return true
end
function uninstallPackage(name) log[#log + 1] = "out " .. name pkgs[name] = nil return true end
-- the listing stands in as a Lua table: text to value is Mudlet's part
yajl = { to_value = function(s) return assert(loadstring("return " .. s))() end }

local fails = 0
local function check(cond, what) if not cond then fails = fails + 1 end print((cond and "ok   " or "FAIL ") .. what) end
local function raise(e, ...)
  local now = {}
  for _, h in pairs(handlers) do if h[1] == e then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do f(e, ...) end
end
local function run() while #timers > 0 do table.remove(timers, 1)() end end
local function left() local c = 0 for _ in pairs(handlers) do c = c + 1 end return c end
local function arrive(i, s) made[asked[i].path] = s raise("sysDownloadDone", asked[i].path) end
local function fresh(sounds)
  said, asked, timers, log, made = "", {}, {}, {}, {}
  pkgs = { NannyBasics = "0.14.0", NannySounds = sounds }
  N.VERSION, N._updAt, N._updBusy, NannyMUDUpdates, elro = "0.14.0", nil, nil, nil, nil
end
local function list(t)
  local s = {}
  for name, v in pairs(t) do s[#s + 1] = string.format("{ mpackage = %q, version = %q }", name, v) end
  return "{ packages = { " .. table.concat(s, ", ") .. " } }"
end
local PKG = "PK\3\4" .. ("x"):rep(2000) .. "PK\5\6" .. ("\0"):rep(18)
local function release(tag, names)
  local s = {}
  for _, name in ipairs(names) do
    s[#s + 1] = string.format("{ name = %q, browser_download_url = %q }", name .. ".mpackage", "https://rel/" .. tag .. "/" .. name .. ".mpackage")
  end
  return string.format("{ tag_name = %q, assets = { %s } }", tag, table.concat(s, ", "))
end

fresh()
N.update()
check(#asked == 1 and asked[1].url:find("^https://github%.com/Mudlet/mudlet%-package%-repository/.+/mpkg%.packages%.json$"),
  "the listing is asked for first")
check(not asked[1].path:find("mpkg.packages.json", 1, true), "...into a file mpkg does not take for its own")
arrive(1, list({ NannyBasics = "0.15.0" }))
check(#asked == 2 and asked[2].url:find("mudlet%-package%-repository/.+/NannyBasics%.mpackage$"), "a newer one is downloaded")
check(#log == 0, "...and nothing is taken out before it is here")
arrive(2, PKG)
run()
check(table.concat(log, ", ") == "out NannyBasics, in NannyBasics", "swapped: " .. table.concat(log, ", "))
check(left() == 0 and #asked == 2, "no handler is left")

local function nothing(what, listed, text)
  fresh()
  N.update()
  arrive(1, listed)
  run()
  check(#asked == 1 and #log == 0 and said:find(text, 1, true) and left() == 0, what)
end
nothing("the same version: nothing changes", list({ NannyBasics = "0.14.0" }), "you have the newest")
nothing("a listing that is not one", "<html>", "could not be read")

fresh()
N.update()
raise("sysDownloadError", "no network", asked[1].path)
check(#log == 0 and said:find("no network", 1, true) and left() == 0, "the listing fails to come: nothing changes")

fresh()
N.update()
arrive(1, list({ NannyBasics = "0.15.0" }))
raise("sysDownloadError", "timeout", asked[2].path)
run()
check(#log == 0 and said:find("Nothing was changed", 1, true) and left() == 0, "the package fails to come: nothing changes")

-- NannySounds is installed and updated by hand only
fresh("0.1")
N.update()
arrive(1, list({ NannyBasics = "0.15.0", NannySounds = "0.2" }))
arrive(2, PKG)
run()
check(#asked == 2 and table.concat(log, ", ") == "out NannyBasics, in NannyBasics" and pkgs.NannySounds == "0.1", "NannySounds is left alone")

-- not in the package repository yet: the newest release instead
local function released(answer, sounds)
  fresh(sounds)
  N.update()
  arrive(1, list({ other = "9.0" }))
  check(#asked == 2 and asked[2].url:find("^https://api%.github%.com/.+/releases/latest$"), "not listed: the newest release is asked for")
  if answer then arrive(2, answer) else raise("sysDownloadError", "rate limit", asked[2].path) end
end
released(release("v0.15.0", { "NannyBasics", "NannySounds" }), "0.1")
check(#asked == 3 and asked[3].url == "https://rel/v0.15.0/NannyBasics.mpackage", "...and its package downloaded")
arrive(3, PKG)
run()
check(#asked == 3 and table.concat(log, ", ") == "out NannyBasics, in NannyBasics" and left() == 0, "...and swapped, NannySounds left alone")
released(release("v0.14.0", { "NannyBasics" }))
check(#asked == 2 and said:find("you have the newest NannyBasics", 1, true), "the same version in the release: nothing changes")
released(release("v0.15.0", { "ElrohirMapper" }))
check(#asked == 2 and said:find("no NannyBasics was found", 1, true), "a release without it: nothing changes")
released("<html>")
check(#asked == 2 and said:find("could not be read", 1, true), "a release that is not one: nothing changes")
released(nil)
check(#asked == 2 and said:find("rate limit", 1, true) and left() == 0, "the release fails to come: nothing changes")

-- the mapper beside it
local called
fresh()
pkgs.ElrohirMapper = "0.14.0"
elro = { VERSION = "0.14.0", cmd_update = function(_, alone) called = alone end }
N.update()
check(called == true, "the mapper is asked to update itself")
called = nil
fresh()
pkgs.ElrohirMapper = "0.14.0"
elro = { VERSION = "0.14.0", cmd_update = function() called = "again" end }
N.update(true)
check(called == nil, "...but not when it was the one that asked")

-- the notice
local function notice(listed, mapper)
  fresh()
  if mapper then pkgs.ElrohirMapper = mapper elro = { VERSION = mapper } end
  N.check_latest()
  arrive(1, listed)
  return said
end
check(notice(list({ NannyBasics = "0.14.0" })) == "", "up to date: no notice")
check(notice("<html>") == "", "no listing: no notice")
local s = notice(list({ NannyBasics = "0.15.0", ElrohirMapper = "0.15.0" }), "0.14.0")
check(s:find("ElrohirMapper 0.15.0 (you have 0.14.0) and NannyBasics 0.15.0", 1, true), "both newer: one notice for both")
N.check_latest()
check(#asked == 1, "asked once a session")
s = notice(list({ ElrohirMapper = "0.15.0" }), "0.14.0")
check(s == "" and #asked == 2, "one of the two not listed: the release is asked before anything is told")
arrive(2, release("v0.16.0", { "ElrohirMapper", "NannyBasics" }))
check(said:find("ElrohirMapper 0.15.0 (you have 0.14.0) and NannyBasics 0.16.0", 1, true), "...and only for the one not listed")
notice(list({ other = "9.0" }))
raise("sysDownloadError", "rate limit", asked[2].path)
check(said == "", "neither: no notice")

print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
