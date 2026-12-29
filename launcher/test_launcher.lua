-- What the launcher installs, from where, and what it leaves alone.
--   luajit launcher/test_launcher.lua
local HERE = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
local dir = "./no-such-folder"
local handlers, n, said, asked, timers, pkgs, log, made, saved, broken = {}, 0, "", {}, {}, {}, {}, {}, nil, {}

function registerAnonymousEventHandler(e, f) n = n + 1 handlers[n] = { e, f } return n end
function killAnonymousEventHandler(id) handlers[id] = nil return true end
function getMudletHomeDir() return dir end
function cecho(s) said = said .. s end
function tempTimer(_, f) n = n + 1 timers[#timers + 1] = { n, f } return n end
function killTimer(id) for i, t in ipairs(timers) do if t[1] == id then table.remove(timers, i) return end end end
function downloadFile(path, url) asked[#asked + 1] = { path = path, url = url } end
function getPackages() local t = {} for p in pairs(pkgs) do t[#t + 1] = p end return t end
function installPackage(path)
  local name = path:match("([^/]+)%.mpackage$")
  log[#log + 1] = name
  if not broken[name] then pkgs[name] = true end
end
lfs = { mkdir = function() end }
-- the listing stands in as a Lua table: text to value is Mudlet's part
yajl = { to_value = function(s) return assert(loadstring("return " .. s))() end }
io.exists = function() return saved ~= nil end
table.save = function(_, t) saved = {} for k, v in pairs(t) do saved[k] = v end end
table.load = function(_, t) for k, v in pairs(saved) do t[k] = v end end
local open = io.open
io.open = function(path, mode)
  if path:sub(1, #dir) ~= dir then return open(path, mode) end
  local s = made[path]
  return s and { read = function() return s end, close = function() end } or nil
end
os.remove = function(path)
  if path == dir .. "/nannymud_launcher.lua" then saved = nil end
  made[path] = nil
end

local fails = 0
local function ok(cond, what) if not cond then fails = fails + 1 end print((cond and "ok   " or "FAIL ") .. what) end
local function raise(e, ...)
  local now = {}
  for _, h in pairs(handlers) do if h[1] == e then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do f(e, ...) end
end
local function run() while #timers > 0 do table.remove(timers, 1)[2]() end end
local function arrive(i, s) made[asked[i].path] = s raise("sysDownloadDone", asked[i].path) run() end
local function left() local c = 0 for _ in pairs(handlers) do c = c + 1 end return c end
-- the profile opens; `hand` when the package was installed just now
local function start(hand)
  said, asked, timers, log, made, handlers = "", {}, {}, {}, {}, {}
  NannyMUDLauncher = nil
  dofile(HERE .. "launcher.lua")
  if hand then raise("sysInstallPackage", "NannyMUD-UI") end
  run()
end
local function list(...)
  local s = {}
  for _, name in ipairs({ ... }) do s[#s + 1] = string.format("{ mpackage = %q, version = '1' }", name) end
  return "{ packages = { " .. table.concat(s, ", ") .. " } }"
end
local function release(...)
  local s = {}
  for _, name in ipairs({ ... }) do s[#s + 1] = string.format("{ name = '%s.mpackage', browser_download_url = 'https://rel/%s.mpackage' }", name, name) end
  return "{ tag_name = 'v1', assets = { " .. table.concat(s, ", ") .. " } }"
end
local PKG = "PK\3\4" .. ("x"):rep(2000) .. "PK\5\6" .. ("\0"):rep(18)

start(true)
ok(#asked == 1 and asked[1].url:find("/mpkg%.packages%.json$"), "the package list is asked for first")
arrive(1, list("ElrohirMapper", "NannyBasics"))
ok(#asked == 2 and asked[2].url:find("mudlet%-package%-repository/.+/ElrohirMapper%.mpackage$"), "both listed: the map comes from there")
arrive(2, PKG)
ok(#asked == 3 and asked[3].url:find("mudlet%-package%-repository/.+/NannyBasics%.mpackage$"), "...then the panes")
arrive(3, PKG)
ok(table.concat(log, ",") == "ElrohirMapper,NannyBasics" and said:find("installed ElrohirMapper and NannyBasics", 1, true), "...and both are installed")
ok(left() == 1, "only the handler for its own install is left")

start()
ok(#asked == 0 and said == "", "the next start does nothing and says nothing")
pkgs.NannyBasics = nil
start()
ok(#asked == 0 and said == "", "a package removed later stays removed")
start(true)
ok(said:find("downloading NannyBasics...", 1, true), "installing this one again brings it back")
arrive(1, list("ElrohirMapper"))
ok(#asked == 2 and asked[2].url:find("^https://api%.github%.com/.+/releases/latest$"), "not listed: the newest release is asked for")
arrive(2, release("ElrohirMapper", "NannyBasics"))
ok(#asked == 3 and asked[3].url == "https://rel/NannyBasics.mpackage", "...and the package comes from it")
arrive(3, PKG)
ok(pkgs.NannyBasics, "...and is installed")
start(true)
ok(#asked == 0 and said:find("both installed already", 1, true), "both there: it says so and stops")

-- had before the launcher came, removed after
pkgs, saved = { ElrohirMapper = true, NannyBasics = true }, nil
start()
pkgs.ElrohirMapper = nil
start()
ok(#asked == 0, "one that was there before it and is removed later stays removed too")

local function fresh() pkgs, saved, broken = {}, nil, {} start() end
fresh()
raise("sysDownloadError", "no network", asked[1].path)
ok(#log == 0 and said:find("no network", 1, true), "no list: nothing is installed")
start()
ok(#asked == 1, "...and the next start tries again")

fresh()
arrive(1, "<html>")
ok(#log == 0 and said:find("could not be read", 1, true), "a list that is not one: nothing is installed")

fresh()
arrive(1, list("ElrohirMapper", "NannyBasics"))
arrive(2, PKG:sub(1, 900))
arrive(3, PKG)
ok(table.concat(log, ",") == "NannyBasics" and said:find("ElrohirMapper could not be installed", 1, true), "a package cut short is not installed, the other one is")
start()
ok(said:find("downloading ElrohirMapper...", 1, true), "...and is tried again at the next start")

fresh()
broken.ElrohirMapper = true
arrive(1, list("ElrohirMapper", "NannyBasics"))
arrive(2, PKG)
arrive(3, PKG)
ok(said:find("ElrohirMapper could not be installed", 1, true) and pkgs.NannyBasics, "an install that fails is told")

print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
