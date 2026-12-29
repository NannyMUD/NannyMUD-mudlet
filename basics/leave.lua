-- leave.lua: removed in the Package Manager, NannyBasics stops all it started, hides its panes and
-- gives their space back, with no restart. What it starts is listed in owned(); tests/test_leave.lua
-- fails when something is missing there. An update takes the package out too, and is left alone.

NannyBasics = NannyBasics or {}
local N = NannyBasics

-- { what stops it, the table that holds it, the fields: an id each, or a list of ids }
local function owned()
  local t = {
    { "killAnonymousEventHandler", N, { "handlers", "consoleResizeId", "rotSentId", "cdSentId", "delightSentId",
      "tomeSentId", "chatSentId", "lagH" } },
    { "killTimer", N, { "pulseTimer", "inputHintT", "tabDragT", "panaFlashT", "tProbeT", "rateTimer", "cdTimer",
      "_consoleBgT" } },
    { "killTrigger", N, { "rotTrig", "cdLineTrigs", "tomeTrig", "harvestTrig", "delightTrig", "panaMadeT",
      "panaUsedT", "panaHeadT", "panaInvT", "encTrig", "tmTrig", "enrJeerT", "enrRageT", "vikPointsT" } },
    { "killKey", N, { "rotKey", "chatKey" } },
    { "killAlias", N, { "alias" } },
  }
  local function add(kill, part, ...)
    if type(part) == "table" then t[#t + 1] = { kill, part, { ... } } end
  end
  add("killTimer", N.alerts, "ghostTimer")
  add("killAnonymousEventHandler", N.banner, "handler", "hidHandler", "timeHandler")
  add("killTimer", N.banner, "pingTimer", "tw")
  add("killTrigger", N.clicks, "exitT")
  add("killAnonymousEventHandler", N.complete, "handler", "sentId")
  add("killTrigger", N.complete, "lineTrig", "promptTrig")
  add("killTimer", N.complete, "peekTimer")
  add("killAlias", N.complete, "walkA")
  add("killTrigger", N.foehp, "diedT")
  add("killAnonymousEventHandler", N.foresee, "sentId")
  add("killTrigger", N.foresee, "lineTrig")
  add("killTimer", N.glow, "timer")
  add("killTimer", N.killfx, "timer")
  add("killAnonymousEventHandler", N.rows, "handlers")
  add("killAnonymousEventHandler", N.peek, "handlers")
  add("killTimer", N.peek, "askT", "sendT", "showT")
  add("killKey", N.peek, "key")
  add("killTrigger", N.rows, "promptT", "hushT")
  add("killTimer", N.rows, "timer", "hushTimer")
  add("killAnonymousEventHandler", N.strip, "handler")
  add("killTrigger", N.strip, "wimpyTrigs")
  add("killTimer", N.strip, "alertTimer", "fxTimer")
  add("killAnonymousEventHandler", N.colours, "handlers")
  add("killTrigger", N.colours, "learnT", "roomT", "promptT")
  return t
end

local function stop(kill, t, fields)
  for _, f in ipairs(fields) do
    local v = t[f]
    if type(v) == "table" then
      for k, id in pairs(v) do pcall(_G[kill], id) ; v[k] = nil end
    elseif v then
      pcall(_G[kill], v)
      t[f] = nil
    end
  end
end

-- the picture behind the text, and the functions wrapped to notice one of the player's own
local function clear_console()
  if not N._origSetBg then return end
  pcall(N.console_backdrop)
  setBackgroundImage = N._origSetBg
  if N._origResetBg then resetBackgroundImage = N._origResetBg end
  N._origSetBg, N._origResetBg = nil, nil
end

function N.leave()
  if N.gone then return end
  N.gone = true
  for _, o in ipairs(owned()) do stop(o[1], o[2], o[3]) end
  for key, t in pairs(N.tm or {}) do
    if t.timer then pcall(killTimer, t.timer) end
    N.tm[key] = nil
  end
  N.rot_lost()
  local C, S = N.complete, N.settings
  if C then
    pcall(C.offer, {})
    if type(removeCmdLineBlacklist) == "function" then
      for _, w in ipairs(C.BLACK or {}) do pcall(removeCmdLineBlacklist, w) end
    end
    if C.hint then pcall(function() C.hint:hide() end) end
  end
  if S and S.close then S.close() end
  clear_console()
  if type(MudletBorders) == "table" and MudletBorders.vacate then MudletBorders.vacate("nanny:") end
  N.map_backdrop()
  -- the game's xml mode shows its marks in the text once nothing cuts them
  local X, col = NannyXml, N.colours
  if type(X) == "table" and X.leave then
    if X.state == true and col and col.inside then X.want(false, col.opt("off") == "plain") end
    X.on_line("clicks", nil)
    X.on_line("colours", nil)
    X.on_line("peek", nil)
    X.on_state("colours", nil)
    X.leave()
  end
  cecho("\n<cyan>[nanny]: NannyBasics is removed and its panes are gone. Your settings stay in the profile,"
    .. " for when you install it again.\n<reset>")
end

if type(registerAnonymousEventHandler) == "function" then
  if N.leaveH then pcall(killAnonymousEventHandler, N.leaveH) end
  N.leaveH = registerAnonymousEventHandler("sysUninstallPackage", function(_, name)
    if name ~= "NannyBasics" or N._updBusy then return end
    pcall(killAnonymousEventHandler, N.leaveH)
    N.leaveH = nil
    N.leave()
  end)
end
