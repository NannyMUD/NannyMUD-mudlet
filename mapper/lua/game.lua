-- Which game this is: the starter map, landmarks, shipped merge hints and text triggers are NannyMUD's
-- only. Everything else works from what the game sends.
elro = elro or {}

local HOSTS = { "nannymud", "lysator", "130.236.254.159" }

function elro.nanny()
  if elro._nanny == nil then
    local ok, host = pcall(getConnectionInfo)
    -- a Mudlet that cannot say
    local yes = not ok or type(host) ~= "string" or host == "" or type(NannyBasics) == "table"
    for _, h in ipairs(HOSTS) do yes = yes or host:lower():find(h, 1, true) ~= nil end
    if not yes then
      local okm, s = pcall(getMapUserData, "elro.nanny")
      yes = okm and s == "1"
    end
    elro._nanny = yes
  end
  return elro._nanny
end

-- a message only NannyMUD sends came, over an address not listed here
function elro.nanny_seen()
  if elro.nanny() then return end
  elro._nanny = true
  pcall(setMapUserData, "elro.nanny", "1")
  elro.hints_loaded = nil
  if elro.starter and elro.starter.on_load then elro.starter.on_load() end
end

-- the merge hints shipped with the client
function elro.shipped() return elro.nanny() and elro.shippedHints or nil end
