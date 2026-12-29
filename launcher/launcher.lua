-- NannyMUD-UI: installs ElrohirMapper and NannyBasics where they are missing, once each. A package
-- removed afterwards stays removed; installing NannyMUD-UI again brings it back. A failed download
-- is tried again at the next start.
NannyMUDLauncher = NannyMUDLauncher or {}
local L = NannyMUDLauncher
local NAMES = { "ElrohirMapper", "NannyBasics" }

L.MPKG_URL = "https://github.com/Mudlet/mudlet-package-repository/raw/refs/heads/main/packages/"
L.RELEASE_URL = "https://api.github.com/repos/NannyMUD/NannyMUD-mudlet/releases/latest"

local function say(colour, text) cecho("\n<" .. colour .. ">[NannyMUD-UI]: " .. text .. "\n<reset>") end

local function installed(name)
  for _, p in ipairs(getPackages() or {}) do if p == name then return true end end
  return false
end

-- The packages this profile has had, kept beside the package so that an update of it keeps them.
local function seen_file() return getMudletHomeDir() .. "/nannymud_launcher.lua" end
local function seen()
  local t = {}
  if io.exists(seen_file()) then pcall(table.load, seen_file(), t) end
  return t
end
local function remember(name)
  local t = seen()
  if t[name] then return end
  t[name] = true
  table.save(seen_file(), t)
end

-- Download url to <profile>/nannymud_launcher/<name>, then call done(path), or fail(why).
local function fetch(name, url, done, fail)
  local dir = getMudletHomeDir() .. "/nannymud_launcher"
  pcall(lfs.mkdir, dir)
  local path = dir .. "/" .. name
  os.remove(path)
  local open, hd, he = true, nil, nil
  local function over()
    open = false
    killAnonymousEventHandler(hd) ; killAnonymousEventHandler(he)
  end
  hd = registerAnonymousEventHandler("sysDownloadDone", function(_, file)
    if open and file == path then over() ; done(path) end
  end)
  he = registerAnonymousEventHandler("sysDownloadError", function(_, why, file)
    if open and (not file or file == path) then over() ; fail(tostring(why)) end
  end)
  downloadFile(path, url)
end

local function read(path)
  local f = io.open(path, "rb")
  local s = f and f:read("*a") or ""
  if f then f:close() end
  return s
end

local function fetch_json(name, url, done, fail)
  fetch(name, url, function(path)
    local ok, t = pcall(yajl.to_value, read(path))
    if ok and type(t) == "table" then done(t) else fail("the answer could not be read") end
  end, fail)
end

-- Where each package comes from, as the packages' own updaters decide it: Mudlet's package
-- repository when it is listed there, this project's newest release when it is not.
local function sources(done, fail)
  fetch_json("listing.json", L.MPKG_URL .. "mpkg.packages.json", function(t)
    if type(t.packages) ~= "table" then return fail("the package list could not be read") end
    local urls, missing = {}, false
    for _, p in ipairs(t.packages) do
      if type(p) == "table" and p.mpackage then urls[p.mpackage] = L.MPKG_URL .. p.mpackage .. ".mpackage" end
    end
    for _, name in ipairs(NAMES) do missing = missing or not urls[name] end
    if not missing then return done(urls) end
    fetch_json("release.json", L.RELEASE_URL, function(r)
      for _, a in ipairs(type(r.assets) == "table" and r.assets or {}) do
        local name = tostring(a.name):match("^(.+)%.mpackage$")
        if name and not urls[name] then urls[name] = a.browser_download_url end
      end
      done(urls)
    end, fail)
  end, fail)
end

-- Install the wanted packages one after the other, then say how it went.
local function install(wanted, urls)
  local got, failed = {}, {}
  local i = 0
  local function next_one()
    i = i + 1
    local name = wanted[i]
    if not name then
      if #got > 0 then
        say("green", "installed " .. table.concat(got, " and ") .. ". Type 'maphelp' for the map and " ..
            "'nanny help' for the panes. To take one out again, remove it in Mudlet's Package Manager.")
      end
      if #failed > 0 then
        say("red", table.concat(failed, " and ") .. " could not be installed. It is tried again the next time you open this profile.")
      end
      L.busy = nil
      return
    end
    local function bad() failed[#failed + 1] = name ; next_one() end
    if installed(name) then remember(name) ; return next_one() end
    if not urls[name] then return bad() end
    fetch(name .. ".mpackage", urls[name], function(path)
      -- a whole zip has its end record in the last bytes
      local s = read(path)
      if s:sub(1, 4) ~= "PK\3\4" or not s:sub(-1024):find("PK\5\6", 1, true) then return bad() end
      tempTimer(0.1, function()
        if not installed(name) then pcall(installPackage, path) end
        tempTimer(1, function()
          if not installed(name) then return bad() end
          remember(name)
          got[#got + 1] = name
          next_one()
        end)
      end)
    end, bad)
  end
  next_one()
end

function L.start()
  if L.busy then return end
  local had, wanted = seen(), {}
  for _, name in ipairs(NAMES) do
    if installed(name) then remember(name)
    elseif not had[name] then wanted[#wanted + 1] = name end
  end
  if #wanted == 0 then
    if L.by_hand then say("green", "ElrohirMapper and NannyBasics are both installed already.") end
    L.by_hand = nil
    return
  end
  L.by_hand = nil
  L.busy = true
  say("cyan", "downloading " .. table.concat(wanted, " and ") .. "...")
  sources(function(urls) install(wanted, urls) end, function(why)
    L.busy = nil
    say("red", "the download failed (" .. why .. "). It is tried again the next time you open this profile.")
  end)
end

-- Installing this package asks for both again, whatever was removed before.
if L.handler then killAnonymousEventHandler(L.handler) end
L.handler = registerAnonymousEventHandler("sysInstallPackage", function(_, name)
  if name ~= "NannyMUD-UI" then return end
  os.remove(seen_file())
  L.by_hand = true
end)

-- after the profile's other packages are in
L.busy = nil
if L.timer then killTimer(L.timer) end
L.timer = tempTimer(3, L.start)
