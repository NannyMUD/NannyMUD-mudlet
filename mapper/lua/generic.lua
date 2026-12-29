-- generic.lua: Mudlet's own mapper, generic_mapper, is switched off while this one is installed.
-- Mudlet puts it in every new profile, and the two would work on the same map. It stays installed,
-- and removing this package switches it on again.

elro = elro or {}
elro.generic = elro.generic or {}
local G = elro.generic
local NAME = "generic_mapper"

-- that this mapper switched it off, not the player
local function marker() return getMudletHomeDir() .. "/elro_export/.generic_off" end

-- Its handlers are registered by the name "map.eventHandler", so replacing the global reaches
-- them all. It still hears of its own loading and removal.
local PASS = { sysLoadEvent = true, sysInstall = true, sysUninstallPackage = true }
local function mute()
  local m = rawget(_G, "map")
  local f = type(m) == "table" and m.eventHandler
  if type(f) ~= "function" or f == G.muted then return end
  G.handler = f
  G.muted = function(event, ...) if PASS[event] then return f(event, ...) end end
  m.eventHandler = G.muted
end

-- Clicks on the map are ours, whichever package defined the function last.
local function take_walk()
  local f = rawget(_G, "doSpeedWalk")
  if f == elro.speedwalk then return end
  G.walk = f
  doSpeedWalk = elro.speedwalk
end

function elro.generic_off()
  take_walk()
  if type(getPackages) ~= "function" or not elro.pkg_installed(NAME) then return end
  mute()
  -- Mudlet keeps a package's triggers and aliases in a group of its name
  local on = (isActive(NAME, "trigger") or 0) + (isActive(NAME, "alias") or 0) > 0
  if not on then return end
  disableTrigger(NAME) ; disableAlias(NAME)
  if lfs and lfs.mkdir then pcall(lfs.mkdir, getMudletHomeDir() .. "/elro_export") end
  local f = io.open(marker(), "w")
  if f then f:close() end
  cecho("\n<green>[elro]: Mudlet's own mapper (generic_mapper) is switched off, so that the two do not"
    .. " work on the same map. It comes back if you remove ElrohirMapper.\n<reset>")
end

-- this package was removed
function elro.generic_on()
  if rawget(_G, "doSpeedWalk") == elro.speedwalk then doSpeedWalk = G.walk end
  local m = rawget(_G, "map")
  if type(m) == "table" and G.muted and m.eventHandler == G.muted then m.eventHandler = G.handler end
  G.walk, G.muted, G.handler = nil, nil, nil
  if type(getPackages) ~= "function" then return end
  local f = io.open(marker(), "r")
  if not f then return end
  f:close()
  os.remove(marker())
  if elro.pkg_installed(NAME) then enableTrigger(NAME) ; enableAlias(NAME) end
end

elro.generic_off()
if type(registerAnonymousEventHandler) == "function" then
  for _, id in pairs(G.handlers or {}) do pcall(killAnonymousEventHandler, id) end
  G.handlers = {
    -- it may load after this package, or be installed later
    registerAnonymousEventHandler("sysLoadEvent", function() elro.generic_off() end),
    registerAnonymousEventHandler("sysInstallPackage", function(_, name)
      if name == NAME then elro.generic_off() end
    end),
  }
end
