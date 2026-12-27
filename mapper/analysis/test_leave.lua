-- Uninstalling the mapper: every trigger, alias, handler and map menu item it added is taken back.
-- Run: luajit analysis/test_leave.lua
local live, n = {}, 0
local function starts(kind)
  return function(what)
    n = n + 1
    live[kind .. n] = tostring(what) .. " " .. (debug.traceback("", 2):match("(lua[/\\][^\n]-:%d+:)") or "")
    return n
  end
end
local function stops(kind) return function(id) live[kind .. tostring(id)] = nil return true end end
tempTrigger, tempRegexTrigger, tempPromptTrigger = starts("trigger"), starts("trigger"), starts("trigger")
killTrigger = stops("trigger")
tempAlias, killAlias = starts("alias"), stops("alias")
killAnonymousEventHandler = stops("handler")
local events, register = {}, starts("handler")
function registerAnonymousEventHandler(e, f) local id = register(e) events[id] = { e, f } return id end
function addMapEvent(name) live["menu " .. name] = "menu item" return true end
function removeMapEvent(name) live["menu " .. name] = nil return true end
local function raise(e, ...)
  local now = {}
  for id, h in pairs(events) do if h[1] == e and live["handler" .. id] then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do f(e, ...) end
end
dofile("analysis/engine_load.lua")

local fails = 0
local function ok(cond, what) if not cond then fails = fails + 1 end print((cond and "ok   " or "FAIL ") .. what) end
local function count() local c = 0 for _ in pairs(live) do c = c + 1 end return c end
local function none(what)
  for k, v in pairs(live) do print("     still there: " .. k .. ": " .. v) end
  ok(count() == 0, what)
end
local function busy()
  elro._nanny = true
  elro.tutorial.arm()
  elro.mark_alias("home", true)
  elro.current = 1
  addRoom(1)
  elro.coins.on = true
  elro.rec_start("")
end

local had = count()
ok(had > 25, "installed: " .. had .. " things running")
busy()
ok(count() > had, "...more with a tour, a mark and a recording going")
raise("sysUninstallPackage", "SomethingElse")
ok(count() > had, "another package removed: nothing changes")
elro._updBusy = true
raise("sysUninstallPackage", "ElrohirMapper")
elro._updBusy = nil
NannyBasics = { _updBusy = true }
raise("sysUninstallPackage", "ElrohirMapper")
NannyBasics = nil
ok(count() > had, "taken out by an update: nothing changes")
raise("sysUninstallPackage", "ElrohirMapper")
none("removed: nothing is left running")
ok(roomExists(1), "...and the map is kept")

for _, m in ipairs(dofile("lua/modules.lua")) do dofile("lua/" .. m) end
ok(count() == had, "installed again: all of it is back (" .. count() .. ")")

-- a download cut short is not taken for a package
local path = os.tmpname()
local function file(s) local f = io.open(path, "wb") f:write(s) f:close() return elro.package_whole(path) end
local whole = "PK\3\4" .. ("x"):rep(5000) .. "PK\5\6" .. ("\0"):rep(18)
ok(file(whole), "a whole package is taken")
ok(not file(whole:sub(1, 3000)), "one cut short is not")
ok(not file("<html>not found</html>"), "nor a web page")
os.remove(path)
ok(not elro.package_whole(path), "nor a file that is not there")

print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
