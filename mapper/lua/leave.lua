-- leave.lua: removed in the Package Manager, the mapper stops all it started, hides its windows and
-- gives their space back, with no restart. The map stays: it is the player's. What the mapper starts
-- is listed in owned(); analysis/test_leave.lua fails when something is missing there. An update takes
-- the package out too, and is left alone.

elro = elro or {}
elro.gone = nil

-- { what stops it, the table that holds it, the fields: an id each, or a list of ids }
local function owned()
  local t = {
    { "killAnonymousEventHandler", elro, { "_terrHandler", "_ackH_sysConnectionEvent", "_ackH_sysDisconnectionEvent",
      "_sentH", "_gmcpRoomH", "_gmcpOnH", "_mapDelHandler", "_mapWalkHandler", "_mapNoteAddH", "_mapNoteShowH",
      "_mapLoadedH", "_mapUnmergeH", "_viewDrop", "_winLoad", "_winMapOpen", "_winResize", "_winDrop" } },
    { "killTrigger", elro, { "_sentP", "_exitsT" } },
    { "killAlias", elro, { "_markAliases" } },
    { "killTimer", elro, { "_winWatch" } },
  }
  local function add(kill, part, ...)
    if type(part) == "table" then t[#t + 1] = { kill, part, { ... } } end
  end
  add("killTrigger", elro.descs, "promptT")
  add("killTrigger", elro.mobs, "promptT")
  add("killAnonymousEventHandler", elro.mobs, "seenH")
  add("killTrigger", elro.manual, "lineT", "promptT")
  add("killAnonymousEventHandler", elro.manual, "sendH")
  add("killAnonymousEventHandler", elro.legendPane, "_menuHandler")
  add("killAnonymousEventHandler", elro.transitions, "handlers")
  add("killAnonymousEventHandler", elro.floors, "handler")
  add("killAnonymousEventHandler", elro.follow, "handlers")
  add("killAnonymousEventHandler", elro.regions, "handler")
  add("killAnonymousEventHandler", elro.generic, "handlers")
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

elro.MENU_ITEMS = { "elro_delete_selection", "elro_walk_to", "elro_note_add", "elro_note_show", "elro_legend",
                    "elro_unmerge" }

function elro.leave()
  if elro.gone then return end
  elro.gone = true
  for _, o in ipairs(owned()) do stop(o[1], o[2], o[3]) end
  if elro.coins and elro.coins.on then elro.coins_off() end
  if elro.rec then elro.rec_clear() end
  if elro.tutorial and elro.tutorial.leave then elro.tutorial.leave() end
  if type(removeMapEvent) == "function" then
    for _, m in ipairs(elro.MENU_ITEMS) do pcall(removeMapEvent, m) end
  end
  if elro.mapwin_leave then elro.mapwin_leave() end
  if elro.generic_on then elro.generic_on() end
  if type(MudletBorders) == "table" and MudletBorders.vacate then MudletBorders.vacate("elromap:") end
  local X = NannyXml
  if type(X) == "table" and X.leave then
    for _, k in ipairs({ "descs", "manual", "mobs" }) do X.listen(k, nil) end
    -- the game's xml mode shows its marks in the text once nothing cuts them
    local xml = X.state == true
    if X.leave() and xml and elro.hidLive then X.want(false) end
  end
  cecho("\n<green>[elro]: the mapper is removed and its window is gone. Your map stays in the profile;"
    .. " after a restart, Mudlet's own Map button shows it.\n<reset>")
end

if type(registerAnonymousEventHandler) == "function" then
  if elro._leaveH then pcall(killAnonymousEventHandler, elro._leaveH) end
  elro._leaveH = registerAnonymousEventHandler("sysUninstallPackage", function(_, name)
    if name ~= "ElrohirMapper" or elro._updBusy then return end
    -- 'nanny update <file>' can swap the mapper too
    if type(NannyBasics) == "table" and NannyBasics._updBusy then return end
    pcall(killAnonymousEventHandler, elro._leaveH)
    elro._leaveH = nil
    elro.leave()
  end)
end
