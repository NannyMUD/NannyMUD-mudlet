-- Mudlet's generic_mapper is off while this mapper is installed, and on again after it.
-- Run: luajit analysis/test_generic.lua
local events, n, pkgs, group, said, files = {}, 0, {}, { trigger = 1, alias = 1 }, "", {}
function registerAnonymousEventHandler(e, f) n = n + 1 events[n] = { e, f } return n end
function killAnonymousEventHandler(id) events[id] = nil return true end
function getMudletHomeDir() return "./no-such-folder" end
function getPackages() local t = {} for p in pairs(pkgs) do t[#t + 1] = p end return t end
function isActive(name, kind) return pkgs[name] and group[kind] or 0 end
function disableTrigger(name) if pkgs[name] then group.trigger = 0 end end
function disableAlias(name) if pkgs[name] then group.alias = 0 end end
function enableTrigger(name) if pkgs[name] then group.trigger = 1 end end
function enableAlias(name) if pkgs[name] then group.alias = 1 end end
local open, remove = io.open, os.remove
io.open = function(path, mode)
  if not path:find("no-such-folder", 1, true) then return open(path, mode) end
  if mode == "w" then files[path] = true end
  return files[path] and { read = function() return "" end, write = function() end, close = function() end } or nil
end
os.remove = function(path) if files[path] then files[path] = nil else return remove(path) end end
local heard = {}
local function their_walk() end
local function put_generic()
  pkgs.generic_mapper = true
  group.trigger, group.alias = 1, 1
  map = { eventHandler = function(e) heard[#heard + 1] = e end }
  doSpeedWalk = their_walk
end
local function raise(e, ...)
  heard = {}
  if map then map.eventHandler(e, ...) end
  local now = {}
  for _, h in pairs(events) do if h[1] == e then now[#now + 1] = h[2] end end
  for _, f in ipairs(now) do f(e, ...) end
end

put_generic()
dofile("analysis/engine_load.lua")
function cecho(s) said = said .. s end
local fails = 0
local function ok(cond, what) if not cond then fails = fails + 1 end print((cond and "ok   " or "FAIL ") .. what) end
local function off() return group.trigger == 0 and group.alias == 0 end
local function again() said = "" for _, m in ipairs(dofile("lua/modules.lua")) do dofile("lua/" .. m) end end

ok(off() and doSpeedWalk == elro.speedwalk, "there first: off, and clicks on the map are ours")
raise("mapOpenEvent") ; ok(#heard == 0, "it does not hear the map open")
raise("sysDataSendRequest", "north") ; ok(#heard == 0, "...nor what is sent")
raise("sysLoadEvent") ; ok(#heard == 1, "...but does hear the profile load")
again()
ok(off() and said:find("generic_mapper") == nil and doSpeedWalk == elro.speedwalk, "an update of ours: nothing is said again")
raise("mapOpenEvent") ; ok(#heard == 0, "...and it is still quiet")

put_generic()
raise("sysInstallPackage", "generic_mapper")
ok(off() and doSpeedWalk == elro.speedwalk and said:find("switched off", 1, true), "installed after ours: off, and said")
raise("mapOpenEvent") ; ok(#heard == 0, "...and quiet")

raise("sysUninstallPackage", "ElrohirMapper")
ok(not off() and doSpeedWalk == their_walk, "ours removed: on again, with its own clicks")
raise("mapOpenEvent") ; ok(#heard == 1, "...and it hears again")

-- the player had switched it off before ours came
group.trigger, group.alias = 0, 0
again()
ok(off() and said:find("generic_mapper") == nil, "off already: nothing is said")
raise("sysUninstallPackage", "ElrohirMapper")
ok(off(), "...and it stays off when ours is removed")

pkgs.generic_mapper, map, doSpeedWalk = nil, nil, nil
again()
ok(doSpeedWalk == elro.speedwalk and said:find("generic_mapper") == nil, "not installed: only our clicks")
raise("sysUninstallPackage", "ElrohirMapper")
ok(doSpeedWalk == nil and next(files) == nil, "...and nothing is left behind")

print(fails == 0 and "all passed" or fails .. " failed")
os.exit(fails == 0 and 0 or 1)
