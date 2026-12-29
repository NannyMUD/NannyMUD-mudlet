-- 'mapupdate' and the notice at the start: from the package repository's listing to the swap.
-- Run: luajit analysis/test_update.lua
local handlers, n, said, asked, timers, pkgs, log = {}, 0, "", {}, {}, {}, {}
function registerAnonymousEventHandler(e, f) n = n + 1 handlers[n] = { e, f } return n end
function killAnonymousEventHandler(id) handlers[id] = nil return true end
dofile("analysis/engine_load.lua")
-- the mapper's own handlers are not what is tested here
handlers = {}

local listing = os.tmpname()
local dir = listing .. "_home"
local made = {}
function getMudletHomeDir() return dir end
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
function installPackage(path) log[#log + 1] = "in " .. path:match("([^/]+)$") pkgs.ElrohirMapper = true return true end
function uninstallPackage(name) log[#log + 1] = "out " .. name pkgs[name] = nil return true end
-- the listing stands in as a Lua table: text to value is Mudlet's part
yajl = { to_value = function(s) return assert(loadstring("return " .. s))() end }

local fails = 0
local function ok(cond, what) if not cond then fails = fails + 1 end print((cond and "ok   " or "FAIL ") .. what) end
local function raise(e, ...)
  local now = {}
  for _, h in pairs(handlers) do if h[1] == e then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do f(e, ...) end
end
local function run() while #timers > 0 do table.remove(timers, 1)() end end
local function left() local c = 0 for _ in pairs(handlers) do c = c + 1 end return c end
local function arrive(i, s) made[asked[i].path] = s raise("sysDownloadDone", asked[i].path) end
local function fresh()
  said, asked, timers, log, pkgs, made = "", {}, {}, {}, { ElrohirMapper = true }, {}
  elro.VERSION, elro._updAt, elro._updBusy, NannyMUDUpdates, NannyBasics = "0.14.0", nil, nil, nil, nil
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
elro.cmd_update("")
ok(#asked == 1 and asked[1].url:find("^https://github%.com/Mudlet/mudlet%-package%-repository/.+/mpkg%.packages%.json$"),
  "the listing is asked for first")
ok(not asked[1].path:find("mpkg.packages.json", 1, true), "...into a file mpkg does not take for its own")
arrive(1, list({ ElrohirMapper = "0.15.0", other = "9.0" }))
ok(#asked == 2 and asked[2].url:find("mudlet%-package%-repository/.+/ElrohirMapper%.mpackage$"), "a newer one is downloaded")
ok(#log == 0, "...and nothing is taken out before it is here")
arrive(2, PKG)
raise("sysDownloadDone", asked[2].path)
run()
ok(table.concat(log, ", ") == "out ElrohirMapper, in ElrohirMapper.mpackage", "swapped once: " .. table.concat(log, ", "))
ok(left() == 0, "no handler is left")

local function nothing(what, listed, text)
  fresh()
  elro.cmd_update("")
  arrive(1, listed)
  run()
  ok(#asked == 1 and #log == 0 and said:find(text, 1, true), what)
  ok(left() == 0, "...no handler is left")
end
nothing("the same version: nothing changes", list({ ElrohirMapper = "0.14.0" }), "you have the newest")
nothing("an older one there: nothing changes", list({ ElrohirMapper = "0.13.9" }), "you have the newest")
nothing("a listing that is not one", "<html>", "could not be read")
nothing("a listing without packages", "{}", "could not be read")

fresh()
elro.cmd_update("")
raise("sysDownloadError", "no network", asked[1].path)
run()
ok(#log == 0 and said:find("no network", 1, true) and left() == 0, "the listing fails to come: nothing changes")

fresh()
elro.cmd_update("")
arrive(1, list({ ElrohirMapper = "0.15.0" }))
raise("sysDownloadError", "timeout", asked[2].path)
run()
ok(#log == 0 and said:find("Nothing was changed", 1, true) and left() == 0, "the package fails to come: nothing changes")

fresh()
elro.cmd_update("")
arrive(1, list({ ElrohirMapper = "0.15.0" }))
arrive(2, PKG:sub(1, 900))
run()
ok(#log == 0 and said:find("not a whole package", 1, true), "a package cut short: nothing changes")

-- not in the package repository yet: the newest release instead
local function released(answer)
  fresh()
  elro.cmd_update("")
  arrive(1, list({ other = "9.0" }))
  ok(#asked == 2 and asked[2].url:find("^https://api%.github%.com/.+/releases/latest$"), "not listed: the newest release is asked for")
  if answer then arrive(2, answer) else raise("sysDownloadError", "rate limit", asked[2].path) end
end
released(release("v0.15.0", { "ElrohirMapper", "NannyBasics" }))
ok(#asked == 3 and asked[3].url == "https://rel/v0.15.0/ElrohirMapper.mpackage", "...and its package downloaded")
arrive(3, PKG)
run()
ok(table.concat(log, ", ") == "out ElrohirMapper, in ElrohirMapper.mpackage" and left() == 0, "...and swapped")
released(release("v0.14.0", { "ElrohirMapper" }))
ok(#asked == 2 and said:find("you have the newest", 1, true), "the same version in the release: nothing changes")
released(release("v0.15.0", { "NannyBasics" }))
ok(#asked == 2 and said:find("no ElrohirMapper was found", 1, true), "a release without the mapper: nothing changes")
released("<html>")
ok(#asked == 2 and said:find("could not be read", 1, true), "a release that is not one: nothing changes")
released(nil)
ok(#asked == 2 and said:find("rate limit", 1, true) and left() == 0, "the release fails to come: nothing changes")

-- NannyBasics beside it
fresh()
local called
pkgs.NannyBasics = true
NannyBasics = { VERSION = "0.14.0", update = function(alone) called = alone end }
elro.cmd_update("")
ok(called == true, "NannyBasics is asked to update itself")
called = nil
fresh()
pkgs.NannyBasics = true
NannyBasics = { VERSION = "0.14.0", update = function() called = "again" end }
elro.cmd_update("", true)
ok(called == nil, "...but not when it was the one that asked")

-- the notice
local function notice(listed, basics)
  fresh()
  if basics then pkgs.NannyBasics = true NannyBasics = { VERSION = basics } end
  elro.check_latest()
  arrive(1, listed)
  return said
end
ok(notice(list({ ElrohirMapper = "0.14.0" })) == "", "up to date: no notice")
ok(notice("<html>") == "", "no listing: no notice")
local s = notice(list({ ElrohirMapper = "0.15.0", NannyBasics = "0.15.0" }))
ok(s:find("ElrohirMapper 0.15.0 (you have 0.14.0)", 1, true) and not s:find("NannyBasics"), "a newer mapper is told, one you do not have is not")
s = notice(list({ ElrohirMapper = "0.14.0", NannyBasics = "0.15.0" }), "0.14.0")
ok(s:find("NannyBasics 0.15.0", 1, true) and not s:find("ElrohirMapper"), "one of the two may be out before the other")
elro.check_latest()
ok(#asked == 1, "asked once a session")
s = notice(list({ NannyBasics = "0.15.0" }), "0.14.0")
ok(s == "" and #asked == 2, "one of the two not listed: the release is asked before anything is told")
arrive(2, release("v0.16.0", { "ElrohirMapper", "NannyBasics" }))
ok(said:find("ElrohirMapper 0.16.0", 1, true) and said:find("NannyBasics 0.15.0", 1, true), "...and only for the one not listed")
notice(list({ NannyBasics = "0.15.0" }), "0.14.0")
raise("sysDownloadError", "rate limit", asked[2].path)
ok(said:find("NannyBasics 0.15.0", 1, true) and not said:find("rate limit"), "no release: the listed one is still told")
notice(list({ other = "9.0" }))
raise("sysDownloadError", "rate limit", asked[2].path)
ok(said == "", "neither: no notice")

remove(listing)
print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
