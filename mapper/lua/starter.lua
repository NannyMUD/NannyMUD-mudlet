-- Starter map: the rooms a new player needs to reach the places in elro.starter.places, shipped in
-- starter_map.lua and merged into the map like mapimport. Landmarks get a colour and their name.

elro.starter = elro.starter or {}
local S = elro.starter

-- tier 1: a landmark word walks there; tier 2: marked on the map; tier 3: a note only
S.places = {
  { id = 1,     tier = 1, label = "Church", word = "church",    note = "The village church. Pray here to come back to life after you die." },
  { id = 2,     tier = 1, label = "Green", word = "green",     note = "The village green. A communal chest for sharing items, and where many roads start." },
  { id = 12,    tier = 1, label = "Store", word = "safestore", note = "The NannyMud Safe Store. Keeps your gear between sessions." },
  { id = 7,     tier = 1, label = "Shop", word = "shop",      note = "The shop. Buy and sell items." },
  { id = 223,   tier = 1, label = "News", word = "announce",  note = "The announcement center. News about the game." },
  { id = 1474,  tier = 1, label = "Guild", word = "advguild",  note = "The Adventurers' board room. The starting guild: advance your stats and level here." },
  { id = 227,   tier = 1, label = "Tourist", word = "tourist",   note = "The tourist information office. Guided tours of Lars Town, and about the areas of the game." },
  { id = 228,   tier = 2, label = "Post", note = "The post office. Send and receive mail." },
  { id = 15,    tier = 2, label = "Bank", note = "Aurora's National Bank. Keeps your gold safe, even if you die and cannot get it back from your corpse." },
  { id = 3812,  tier = 2, label = "Gear", note = "The Adventurers' Outfitters. Basic gear: backpacks, torches and the like." },
  { id = 12327, tier = 3, area = true, note = "Rabbit Paradise. For levels 1 to 3." },
  { id = 1847, tier = 3, area = true, note = "Blanka's newbie world. Up to level 9." },
  { id = 9480, tier = 3, area = true, note = "Beginner's World. Up to level 9." },
  { id = 14613, tier = 3, area = true, note = "Snowstar's area. Up to level 9." },
  { id = 399, tier = 3, area = true, note = "The Farm. No level limit." },
  { id = 389, tier = 3, area = true, note = "The Kobolds. No level limit." },
  { id = 42, tier = 3, area = true, note = "The Orcs. No level limit, and dangerous!" },
  { id = 394,   tier = 3, note = "Wimpy's burgers. Food to heal." },
  { id = 21,    tier = 3, note = "The milkbar. Soft drinks to heal." },
  { id = 9,     tier = 3, note = "The Rose and Dragon, the local pub. Drinks to heal." },
  { id = 2330,  tier = 3, note = "The Maple Tree Tavern. Sit on a barstool to heal." },
  { id = 5051,  tier = 3, note = "The Sunshine Inn. Heals." },
}
-- the rest of the newbie booklet's map of Lars Town
S.booklet = { 731, 318, 10, 229 }

S.ENV = 940                                  -- after the terrain table's 901..939
S.COLOUR = { 150, 40, 200 }
S.AREA_ENV = 941                             -- the room where a newbie area starts
S.AREA_COLOUR = { 40, 205, 225 }
S.labels = S.labels or {}                    -- { area, label id, its text }

-- what a flag into area `aid` says when the area holds a newbie area or a healer, or nil
S.HEAL_COLOUR = { 255, 95, 140 }
function S.flag(aid)
  if not elro.nanny() then return nil end
  if not aid or aid == (getAreaTable() or {})["world"] then return nil end
  local newbie, heal, tips = false, false, {}
  for _, p in ipairs(S.places) do
    if p.tier == 3 and roomExists(p.id) and getRoomArea(p.id) == aid then
      if p.area then newbie = true else heal = true end
      tips[#tips + 1] = p.note
    end
  end
  if newbie then return { text = "newbie area", col = S.AREA_COLOUR, tip = table.concat(tips, "\n") } end
  if heal then return { text = "healing", col = S.HEAL_COLOUR, tip = table.concat(tips, "\n") } end
end

function S.place(id)
  for _, p in ipairs(S.places) do if p.id == id then return p end end
end

-- the landmark tier of a room on the map, or nil; "a" is the start of a newbie area
local function lmk(id) return roomExists(id) and getRoomUserData(id, "lmk") or "" end
function S.tier(id) return tonumber(lmk(id)) end

-- the colour a landmark room's cell gets, or nil to leave it to the terrain
function S.env(id)
  local v = lmk(id)
  if v == "a" then return S.AREA_ENV end
  local t = tonumber(v)
  if not t or t > 2 then return nil end
  return S.ENV
end

-- a landmark's cell is purple, so a terrain that says what it is (shop, healer, church) moves to the dot
local KEEP = { aid = true, sacred = true }
function S.dot(id, cell, dot)
  if cell and KEEP[cell.group] and S.env(id) then return cell end
  return dot
end

function S.clear()
  for _, L in ipairs(S.labels) do
    -- a name deleted by hand frees its number, which a label of the player's may have now
    local ok, ls = pcall(getMapLabels, L[1])
    if ok and type(ls) == "table" and ls[L[2]] == (L[3] or ls[L[2]]) then pcall(deleteMapLabel, L[1], L[2]) end
  end
  S.labels = {}
end

-- another map is loaded, which has its own setting
function S.forget() S.labels, S.wordsOn = {}, nil end

-- the names under landmarks, on unless the player turned them off for this map
function S.words_on()
  if S.wordsOn == nil then
    local ok, s = pcall(getMapUserData, "elro.landmarkWords")
    S.wordsOn = not (ok and s == "off")
  end
  return S.wordsOn
end

function S.draw()
  S.clear()
  if not elro.nanny() then return end
  if type(setCustomEnvColor) == "function" then
    pcall(setCustomEnvColor, S.ENV, S.COLOUR[1], S.COLOUR[2], S.COLOUR[3], 255)
    pcall(setCustomEnvColor, S.AREA_ENV, S.AREA_COLOUR[1], S.AREA_COLOUR[2], S.AREA_COLOUR[3], 255)
  end
  if not S.words_on() then return end
  for _, p in ipairs(S.places) do
    if p.tier <= 2 and roomExists(p.id) then
      local x, y, z = getRoomCoordinates(p.id)
      S.word(p, getRoomArea(p.id), x, y, z)
    end
  end
  if type(updateMap) == "function" then pcall(updateMap) end
end

function elro.cmd_landmarks(arg)
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg ~= "on" and arg ~= "off" then
    cecho(string.format("\n<green>[elro]: landmark names %s. 'maplandmarks %s' to change it.\n<reset>",
      S.words_on() and "on" or "off", S.words_on() and "off" or "on"))
    return
  end
  S.wordsOn = arg == "on"
  pcall(setMapUserData, "elro.landmarkWords", arg)
  S.draw()
  if not S.wordsOn and type(updateMap) == "function" then pcall(updateMap) end
  if type(saveMap) == "function" then pcall(saveMap) end
  cecho(S.wordsOn and "\n<green>[elro]: landmark names ON: the key places have their names written under them.\n<reset>"
    or "\n<green>[elro]: landmark names off.\n<reset>")
end

-- the short word under a landmark, never wider than a grid square nor taller than LABEL_H
S.LABEL_W, S.LABEL_H, S.LABEL_PT = 0.95, 0.3, 40
function S.word(p, aid, x, y, z)
  if not p.label or type(createMapLabel) ~= "function" then return end
  local font = type(getFont) == "function" and getFont() or nil
  local cw, ch = S.LABEL_PT * 0.6, S.LABEL_PT * 1.3
  if type(calcFontSize) == "function" then
    local ok, w, h = pcall(calcFontSize, S.LABEL_PT, font)
    if ok and tonumber(w) and tonumber(h) then cw, ch = w, h end
  end
  local zoom = math.max(#p.label * cw / S.LABEL_W, ch / S.LABEL_H)
  local w = #p.label * cw / zoom
  -- just below the room's square; temporary, gold with a dark outline, no background
  local ok, lid = pcall(createMapLabel, aid, p.label, x - w / 2, y - 0.27, z, 255, 208, 96, 0, 0, 0,
    zoom, S.LABEL_PT, true, false, font, 255, 0, true, 0, 0, 0)
  if ok and lid and (tonumber(lid) or -1) >= 0 then S.labels[#S.labels + 1] = { aid, lid, p.label } end
end

-- the starter rooms, merged like mapimport: anything this map already has is kept
function S.install(quiet)
  if type(elro.STARTER_MAP) ~= "table" then
    cecho("\n<red>[elro]: the starter map is missing from this package.\n<reset>") return
  end
  -- a fresh map has nothing to convert, so no conversion notice
  local okm, mode = pcall(getMapUserData, "elro.stubMode")
  if not (okm and mode and mode ~= "") and elro.set_stubmode then elro.set_stubmode("edges") end
  local n = quiet and elro.import_merge(elro.STARTER_MAP, false) or elro.import_confirm(elro.STARTER_MAP, "the starter map")
  for _, p in ipairs(S.places) do
    if roomExists(p.id) then setRoomUserData(p.id, "lmk", p.area and "a" or tostring(p.tier)) end
  end
  -- the merge writes rooms without painting them
  elro.terrain_env_init()
  elro.terrain_repaint(elro.STARTER_MAP.rooms)
  S.draw()
  return n
end

-- the rooms the game has numbered, without the client's own
local function real_rooms()
  local n = 0
  for id in pairs(getRooms() or {}) do if id < elro.COIN_BASE then n = n + 1 end end
  return n
end

function elro.cmd_starter(arg)
  if not elro.nanny() then
    cecho("\n<yellow>[elro]: the starter map is NannyMUD's; there is none for this game.\n<reset>")
    return
  end
  arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if arg == "add" then S.install(false) return end
  cecho("\n<cyan>[elro] places for new players:<reset>\n")
  for _, p in ipairs(S.places) do
    local where = roomExists(p.id) and "" or " <grey>(not on your map)<reset>"
    cecho(string.format("  %s%-10s<reset> %s%s\n", p.tier == 1 and "<yellow>" or "<grey>",
          p.word or "", p.note, where))
  end
  cecho("  Type a yellow word to walk there. 'mapstarter add' puts these places and the streets to them on your map.\n")
end

-- a new player starts with the starter map; a map with rooms is never changed unasked
function S.on_load()
  if not elro.nanny() then return end
  if real_rooms() == 0 and type(elro.STARTER_MAP) == "table" then
    if type(setConfig) == "function" then pcall(setConfig, "mapRoundRooms", true) end
    S.install(true)
    cecho("\n<green>[elro]: your map starts with Lars Town and the places a new player needs. "
          .. "'mapstarter' lists them; type a yellow word there to walk to it.\n<reset>")
  else
    -- core painted the map before this file loaded, so the landmarks again
    local ids = {}
    for _, p in ipairs(S.places) do
      ids[p.id] = true
      local want = p.area and "a" or tostring(p.tier)
      if lmk(p.id) ~= "" and lmk(p.id) ~= want then setRoomUserData(p.id, "lmk", want) end
    end
    elro.terrain_repaint(ids)
    S.draw()
  end
end

if type(tempTimer) == "function" then tempTimer(3, function() S.on_load() end) end
