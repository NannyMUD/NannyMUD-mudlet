-- The tutorial for a new player: a welcome card, then the way to a newbie area drawn one room at a
-- time, with one card per thing to do. Offered on an empty map; 'maptutorial' starts it by hand.

elro.tutorial = elro.tutorial or {}
local T = elro.tutorial

-- the walk, from the church; `say` is a line for the card in that room
T.WALK = {
  { id = 1, to = "south" },
  { id = 2, to = "east", say = "This is the village green. Many roads start here." },
  { id = 4, to = "east" },
  { id = 5, to = "east" },
  { id = 6, to = "east", say = "The shop is just north of here. We will come back to it when you have things to sell." },
  { id = 63, to = "east" },
  { id = 64, to = "north" },
  { id = 65, to = "west", say = "One more step." },
  { id = 1847 },
}
T.TICK = 0.55                                -- seconds between two rooms drawn
T.GOLD, T.NEXT = { 255, 200, 70 }, { 255, 255, 255 }
-- areas of the walk drawn on the world's map until it is over, so the whole way is in view
T.JOIN = { "charles", "blanka" }

local BACK = { north = "south", south = "north", east = "west", west = "east", up = "down", down = "up",
  northeast = "southwest", southwest = "northeast", northwest = "southeast", southeast = "northwest" }

local STEP = { north = { 0, 1 }, south = { 0, -1 }, east = { 1, 0 }, west = { -1, 0 } }

local function index(id)
  for i, w in ipairs(T.WALK) do if w.id == id then return i end end
end

-- ---- state, kept in the map: "offer", "walk", "learn 2", "play loot rest" (the tips shown), "done",
-- "no"; "walk new" and "learn new 2" when the map was empty at the start ----

function T.get()
  if T.state == nil then
    local ok, s = pcall(getMapUserData, "elro.tutorial")
    T.state = ok and type(s) == "string" and s or ""
  end
  return T.state
end
local wire
local function set(s)
  T.state = s
  pcall(setMapUserData, "elro.tutorial", s)
  wire(s ~= "done" and s ~= "no")
end
function T.walking() return T.get():match("^walk") ~= nil end
local function fresh() return T.get() == "walk new" end

-- a new player's map while it is offered or walked: no legend, and the rooms in one quiet colour
T.ENV, T.COLOUR = 942, { 74, 84, 104 }
function T.busy()
  local n = tonumber(T.get():match("^learn new (%d+)"))
  return T.env() ~= nil or n ~= nil and n < #T.LESSONS
end
function T.env() return (T.get() == "offer" or fresh()) and T.ENV or nil end
local function legend() if elro.legendPane and elro.legendPane.refresh then elro.legendPane.refresh() end end

-- ---- the card ----------------------------------------------------------------

local BOX = "background-color: rgba(22,20,34,242); border: 2px solid %s; border-radius: 12px;"
local BTN = "QLabel{background-color: %s; color: white; border-radius: 7px; qproperty-alignment: AlignCenter;}"
  .. "QLabel::hover{background-color: %s;}"
local EDGE, GOOD = "#c79a3a", "#58c878"

-- the part of the main window the game's text has
local function window()
  local w, h = getMainWindowSize()
  local function b(f) local ok, v = pcall(f) return ok and tonumber(v) or 0 end
  local l, r, t = b(getBorderLeft), b(getBorderRight), b(getBorderTop)
  return l, t, math.max(260, w - l - r), h - t - b(getBorderBottom)
end

function T.close()
  for _, l in ipairs(T.labels or {}) do pcall(function() l:hide() l:delete() end) end
  T.labels, T.shown = nil, nil
end

-- c: title, body, key (what to type), at, of (progress), buttons { { text, fn, main } }, big, quit (what the X does)
function T.card(c)
  T.close()
  if type(Geyser) ~= "table" or not Geyser.Label then
    cecho("\n<yellow>" .. c.title .. "<reset>\n" .. (c.body or "") .. (c.key and "\nType <green>" .. c.key .. "<reset>" or "") .. "\n")
    return
  end
  T.shown, T.labels = c, {}
  T.n = (T.n or 0) + 1
  local wl, wt, ww, wh = window()
  local w = math.min(c.big and 560 or 460, ww - 24)
  local lines = 0
  for part in ((c.body or "") .. "<br>"):gmatch("(.-)<br>") do
    lines = lines + math.ceil(#part:gsub("<.->", "") * 8.2 / (w - 48))
  end
  local h = 58 + lines * 21 + (c.key and 50 or 0) + (c.of and 22 or 0) + (c.buttons and 50 or 0)
  local x = math.floor(wl + (ww - w) / 2)
  local y = math.floor(c.big and wt + math.max(12, (wh - h) / 3) or wt + 12)
  local function label(name, lx, ly, lw, lh, css)
    local l = Geyser.Label:new({ name = "elroTut" .. T.n .. name, x = lx, y = ly, width = lw, height = lh })
    l:setStyleSheet(css)
    T.labels[#T.labels + 1] = l
    return l
  end
  T.box = label("Box", x, y, w, h, BOX:format(c.good and GOOD or EDGE))
  local html = { string.format("<div style='color:#ffd98a; font-size:15pt; font-weight:bold;'>%s</div>", c.title) }
  if c.body then html[#html + 1] = string.format("<div style='color:#e6e2f0; font-size:11pt; margin-top:5px;'>%s</div>", c.body) end
  if c.key then
    html[#html + 1] = "<div style='color:#a9a3bd; font-size:11pt; margin-top:9px;'>Type &nbsp;"
      .. "<span style='background-color:#f3ead2; color:#241c10; font-size:15pt; font-weight:bold; font-family:monospace;'>&nbsp;"
      .. c.key .. "&nbsp;</span>" .. (#c.key > 20 and "" or "&nbsp; and press Enter") .. "</div>"
  end
  if c.of then
    local dots = {}
    for i = 1, c.of do
      dots[i] = string.format("<span style='color:%s;'>&#9679;</span>", i < c.at and GOOD or i == c.at and "#ffd98a" or "#4a4560")
    end
    html[#html + 1] = "<div style='font-size:10pt; margin-top:7px;'>" .. table.concat(dots, " ") .. "</div>"
  end
  local bh = c.buttons and 50 or 0
  local text = label("Text", x + 20, y + 10, w - 40, h - 16 - bh,
    "background-color: transparent; qproperty-alignment: 'AlignLeft | AlignTop'; qproperty-wordWrap: true;")
  text:echo(table.concat(html))
  if c.buttons then
    local n = #c.buttons
    local bw = math.floor((w - 40 - (n - 1) * 12) / n)
    for i, b in ipairs(c.buttons) do
      local l = label("Btn" .. i, x + 20 + (i - 1) * (bw + 12), y + h - 50, bw, 36,
        b[3] and BTN:format("#a8761c", "#c98f28") or BTN:format("#3a3550", "#4c4668"))
      l:echo("<center><span style='font-size:12pt;'>" .. b[1] .. "</span></center>")
      l:setClickCallback(b[2])
    end
  end
  if not c.buttons then
    local l = label("X", x + w - 30, y + 8, 22, 22, BTN:format("transparent", "#4c4668"))
    l:echo("<center>&#10005;</center>")
    l:setToolTip(c.quit and "Close" or "Leave the tutorial; 'maptutorial' starts it again")
    l:setClickCallback(c.quit or function() T.stop() end)
  end
  for _, l in ipairs(T.labels) do l:raise() end
end

-- the window or the panes beside it changed size
function T.replace() if T.shown then T.card(T.shown) end end

-- ---- the map -----------------------------------------------------------------

-- what the mapper's one highlight slot shows for a room of the walk: colour, radius, rim and centre alpha
function T.ring(id)
  if not T.lit or not T.lit[id] then return nil end
  if id == T.goal then return T.NEXT, T.beat and 1.4 or 1.0, 255, 90 end
  if id == T.new then return T.GOLD, 1.5, 255, 120 end
  return T.GOLD, 0.95, 230, 60
end

local function repaint(...)
  for _, id in ipairs({ ... }) do if roomExists(id) then elro.highlight_paint(id) end end
  if type(updateMap) == "function" then pcall(updateMap) end
end

local function kill(name)
  if T[name] then pcall(killTimer, T[name]) T[name] = nil end
end

-- the room to walk to next beats, white
local function pulse()
  kill("pulseT")
  if not T.goal then return end
  T.beat = not T.beat
  repaint(T.goal)
  T.pulseT = tempTimer(0.5, pulse)
end
local function aim(id)
  local old = T.goal
  T.goal = id
  if old then repaint(old) end
  pulse()
end

-- room i of the walk, put on the map if it is not there, with the way from the one before
local function reveal(i)
  local id = T.WALK[i].id
  local src = elro.STARTER_MAP and elro.STARTER_MAP.rooms
  if not roomExists(id) and src and src[id] then
    local r, some = {}, {}
    for k, v in pairs(src[id]) do r[k] = v end
    some[id] = r
    local prev = T.WALK[i - 1]
    if prev and roomExists(prev.id) then
      some[prev.id] = src[prev.id]
      -- beside the room before it at once, on the same map; the layout then has nothing to move
      if fresh() then
        local x, y, z = getRoomCoordinates(prev.id)
        local s = STEP[prev.to]
        r.area, r.x, r.y, r.z = "world", x + s[1], y + s[2], z
      end
    end
    elro.import_merge({ rooms = some, mud = {} }, false)
    local p = elro.starter.place(id)
    if p and p.area then
      setRoomUserData(id, "lmk", "a")
      elro.terrain_paint(id)
    end
  end
  local was = T.new
  T.lit[id], T.new = true, id
  repaint(was or id, id)
  if elro.current and roomExists(elro.current) then centerview(elro.current) end
end

local function joined(on)
  if elro.merge == nil then elro.load_merge() end
  for _, a in ipairs(T.JOIN) do
    if on then elro.merge[a] = "world" elseif elro.merge[a] == "world" then elro.merge[a] = nil end
  end
  elro.save_merge()
  if not on then
    elro.recompute_areas()
    elro.flush_dirty()
  end
end

-- plain rooms while the walk is on: the colours of terrain come later
local function plain(on)
  legend()
  if on and T.terrainWas == nil then
    if type(setCustomEnvColor) == "function" then pcall(setCustomEnvColor, T.ENV, T.COLOUR[1], T.COLOUR[2], T.COLOUR[3], 255) end
    T.terrainWas = elro.terrainOn
    elro.terrainOn = false
    elro.terrain_repaint()
  elseif not on and T.terrainWas ~= nil then
    elro.terrainOn, T.terrainWas = T.terrainWas, nil
    elro.terrain_repaint()
  end
end

-- ---- the steps ---------------------------------------------------------------

-- the game says where the player is only at the first move, so a login counts as the church
local function here()
  if T.login or not elro.current then return T.WALK[1].id end
  return elro.current
end

-- in the middle of the screen at first, and out of the way of the text once the player moves
function T.offer(small)
  T.card({ big = not small, title = small and "New here?" or "Welcome to NannyMUD!",
    body = (small and "" or "Is this your first time here? ")
      .. "A short tutorial takes you to a place made for new players, and shows you what to do on the way.",
    buttons = { { "Show me the way", function() T.start() end, true },
                { "I know my way around", function() T.decline() end } } })
end

-- the card for room i of the walk
function T.step(i)
  local w = T.WALK[i]
  if not w.to then return T.arrive() end
  aim(T.WALK[i + 1].id)
  local first = not T.told
  T.told = true
  T.card({ title = first and "Follow the golden rooms" or "Go " .. w.to,
    body = first and "They lead to Blanka's newbie world. The white room is your next step." or w.say,
    key = w.to, at = i, of = #T.WALK - 1 })
end

function T.start()
  local from = index(here())
  if not from then
    T.card({ title = "The tutorial starts in the church",
      body = "Go to the village church and type <b>maptutorial</b> there.",
      buttons = { { "Close", function() T.close() end } } })
    return
  end
  T.stop_drawing()
  T.tip, T.due = nil, nil
  set((T.get() == "offer" or fresh()) and "walk new" or "walk")
  if fresh() then
    joined(true)
    plain(true)
  end
  T.lit, T.told = {}, nil
  T.card({ title = "This is your map", body = (from == 1 and "You are in the church. " or "") .. "Watch: this is the way to go." })
  T.i = from - 1
  local function tick()
    T.drawT = nil
    T.i = T.i + 1
    reveal(T.i)
    if T.i == from and (T.login or not elro.current) then
      elro.current = T.WALK[from].id
      centerview(elro.current)
    end
    if T.i < #T.WALK then T.drawT = tempTimer(T.TICK, tick) return end
    T.drawT = tempTimer(T.TICK * 2, function()
      T.drawT, T.new = nil, nil
      repaint(T.WALK[#T.WALK].id)
      T.moved()
    end)
  end
  T.drawT = tempTimer(1.2, tick)
end

-- someone who does not wait: the rest of the way at once
local function finish_drawing()
  if not T.drawT then return end
  kill("drawT")
  for i = T.i + 1, #T.WALK do reveal(i) end
  T.new = nil
end

function T.stop_drawing()
  kill("drawT") kill("pulseT")
  local lit = T.lit or {}
  T.lit, T.goal, T.new = nil, nil, nil
  for id in pairs(lit) do repaint(id) end
end

local function over(state)
  local was = fresh()
  T.stop_drawing()
  set(state)
  if was then
    T.quiet = true
    joined(false)
    plain(false)
    tempTimer(3, function() T.quiet = nil end)
  end
end

-- a level that is past the newbie area
local function too_high()
  local s = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  local l = type(s) == "table" and tonumber(s.level)
  return (l or 0) >= 9
end

-- ---- the lessons at the newbie area ------------------------------------------

-- `sent`: patterns of the commands that finish one
T.LESSONS = {
  { title = "You made it!", good = true, key = "say equip me",
    body = "This is Blanka's newbie world. Tumblethorn, the old wizard here, has gear for new players. Ask him for it.",
    sent = { "^say%s+equip me", "^['\"]%s*equip me" } },
  { title = "Put it on", key = "wear all", body = "You carry the gear now, but it only protects you when you wear it.",
    sent = { "^wear%s" } },
  { title = "Take up your weapon", key = "wield mace", body = "A weapon has to be wielded before you can fight with it.",
    sent = { "^wield%s" } },
  { title = "See what you are using", key = "eq",
    body = "This gear is still yours the next time you log in. As you grow you lose one piece at each level, so look for new gear on the way.",
    sent = { "^eq$" } },
  { title = "Know when to run", key = "toggle wimpy on",
    body = "Wimpy makes you flee from a fight when you have less than a fifth of your health left. Keep it on while you are new.",
    sent = { "^toggle wimpy", "^wimpy" } },
  { title = "Time to explore",
    body = "Newbieland is north of here, and the map draws every room you visit. The list beside it says what the colours mean. To fight a monster, type <b>kill</b> and its name. If it goes badly, walk away: any exit will do.",
    last = "Off I go" },
}

function T.lesson() return tonumber(T.get():match("^learn.- (%d+)$")) end

local function teach(n)
  local c = T.LESSONS[n]
  if not c then return T.finish() end
  set((T.get():find("new", 1, true) and "learn new " or "learn ") .. n)
  if c.last then legend() end
  T.card({ title = c.title, body = c.body, key = c.key, good = c.good, at = n, of = #T.LESSONS,
    buttons = c.last and { { c.last, function() T.finish() end, true } } or nil })
end

local tip_card, tip_next

local function finishes(card, cmd)
  for _, p in ipairs(card and card.sent or {}) do if cmd:find(p) then return true end end
  return false
end

function T.sent(cmd)
  local n, tip = T.lesson(), T.tip
  local at = tip and tip.at
  cmd = tostring(cmd or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local stat = cmd:match("^advance%s+(%a%a%a)")
  if T.playing() and T.STATS[stat or ""] then
    kill("advT")
    T.stat = stat
    T.advT = tempTimer(2, function()
      T.advT = nil
      T.raised(stat)
    end)
  end
  if T.playing() and cmd:find("corpse") then
    kill("corpseT")
    T.corpseT = tempTimer(2, function() T.corpseT = nil end)
  end
  if T.playing() and cmd:find("^put%s.*pack") then
    T.from = cmd:find("corpse") and "corpse" or "ground"
    kill("putT")
    T.spoils = nil
    T.loads = (T.loads or 0) + 1
    T.putT = tempTimer(2, function()
      T.putT = nil
      if T.loads >= T.LOADS then T.need("sell") end
    end)
  end
  local cards = n and T.LESSONS or at and T.TIPS[tip.name].cards
  if not cards then return end
  -- the next card waits a moment; what is typed meanwhile goes to the card that is coming
  local w = T.teachT and T.coming
  local now = w and w.n == n and w.tip == tip and w.at == at and w.to or n or at
  -- with the gear in hand the lessons may be done in any order
  if n == 1 and now == 1 then T.did = nil end
  if n and now > 1 then
    for i = now + 1, #cards do
      if finishes(cards[i], cmd) then T.did = T.did or {} T.did[i] = true end
    end
  end
  if not finishes(cards[now], cmd) then return end
  local to = now + 1
  while n and T.did and T.did[to] do to = to + 1 end
  T.coming = { n = n, tip = tip, at = at, to = to }
  -- once the answer has been read
  kill("teachT")
  T.teachT = tempTimer(2.5, function()
    T.teachT = nil
    if n then
      if T.lesson() == n then teach(to) end
    elseif T.tip == tip and tip.at == at then tip_card(to) end
  end)
end

-- ---- tips while exploring: each comes once, when it is needed ------------------

-- rooms on the way to the pub, placed from the field where Tumblethorn is
T.PUB = {
  { id = 1847, x = 0, y = 0, name = "Blanka's newbie world", terr = "outdoors", ex = { north = 3014 } },
  { id = 3014, x = 0, y = 1, name = "Blanka's newbie world", terr = "outdoors", ex = { north = 3015, south = 1847 } },
  { id = 3015, x = 0, y = 2, name = "Blanka's newbie world", terr = "outdoors", ex = { north = 3035, south = 3014 } },
  { id = 3035, x = 0, y = 3, name = "Blanka's newbie world", terr = "urban,outdoors", ex = { east = 8205, south = 3015 } },
  { id = 8205, x = 1, y = 3, name = "NewbieVille Pub", terr = "heal,indoors", ex = { west = 3035 } },
}
T.TOWN = { 1, 2, 4, 5, 13, 14, 15, 1847, 65, 64, 2330, 9383, 63, 6, 7, 223, 1474 }
T.LOW = 0.4                                  -- the part of full health that counts as hurt
T.WELL = 0.8                                 -- and the part that is enough to go back for one's things
T.GOLD_HEAL = 100                            -- the coins that make a paid healer worth the trip
T.BANK = 50                                  -- the coins worth taking to the bank
T.NEXT_LEVEL = 3                             -- the level at which the next newbie area is shown
T.KILLS, T.ROAM = 5, 25                      -- or sooner: so many kills, then so many rooms without one
T.KICK = 5                                   -- the level that brings the guild's kick
T.GEAR = 270                                 -- the coins that buy a helmet, the cheapest armour
T.LOADS = 5                                  -- lots of loot in the pack that make a trip to the shop
T.EXP = 1000                                 -- the experience worth a trip to the guild

-- `to`: the room to be in for the cards; `lost`: where it is, when the map has no way there
T.TIPS = {
  death = { to = 1, place = "the church", title = "You died",
    why = "You are a ghost until you pray there for a new body.",
    body = "It happens to everyone, and you can come back. You are a ghost now: walk to the village church.",
    lost = "It is just north of the village green.",
    cards = {
      { title = "Pray for a new body", key = "pray", sent = { "^pray" },
        body = "Dying costs you a point of each stat and, from level 2, a level and some experience. You can win it all back." },
      { title = "Put your gear on again", key = "wear all", sent = { "^wear%s" },
        body = "The gear you started with stays with you when you die, but it has come off." },
      { title = "And your weapon", key = "wield mace", sent = { "^wield%s" }, body = "Then you are ready to go." },
    } },
  -- `to` is where the player fell
  corpse = { place = "your corpse", title = "Get your things back",
    why = "Turn back if what killed you is still there.",
    body = "Your coins and what you looted are still where you fell.",
    lost = "", cards = {
      { title = "Take it all and go", key = "get all from corpse", sent = { "^get%s.*corpse", "^take%s.*corpse" },
        body = "Your coins and loot are in your corpse. If what killed you is still around, leave as soon as you have them." },
      { title = "Your corpse is gone", key = "get all from ground", sent = { "^get%s", "^take%s" }, gone = true,
        body = "A corpse rots away after a while, and what was in it is left on the ground." },
    } },
  rest = { to = 8205, place = "the pub", title = "You are hurt",
    why = "You can rest and heal there.",
    body = "Get away from the fight. The pub in Newbieville is a good place to rest, and its beer helps you heal.",
    lost = "The pub is just north of the field where Tumblethorn is: three steps north, then east.",
    cards = {
      { title = "Have a beer", key = "buy beer", sent = { "^buy%s+beer" },
        body = "It does not heal you at once, but you heal faster after it. Beer is free here up to level 3, and costs 2 coins after that." },
      { title = "Watch your Tox", next = "Got it", point = "tox",
        body = "Beer raises your Tox: how drunk you are. As long as you have some you heal a little faster, and it wears off by itself. "
          .. "When it is full you cannot drink more until it has gone down.",
        pointed = "It is the small green box with the glowing rim, by your name." },
      { title = "Now rest a while", good = true, last = "Got it",
        body = "Healing takes time. Stay here until your health is back up, with another beer when your Tox runs out. The map keeps the way." },
    } },
  -- `seat`: the room that sitting down leads to
  heal = { to = 2330, seat = 9383, place = "the tavern", title = "Heal faster",
    why = "What you buy there heals you at once.",
    body = "You have some money now, so you do not have to wait for your health. The tavern by the jetty sells drinks and food that heal you at once.",
    lost = "The tavern is in the village, up from the jetty at the east end of the village road.",
    cards = {
      { title = "Take a seat", key = "sit", sent = { "^sit" }, body = "They serve you when you sit on a barstool." },
      { title = "Order something", key = "buy beer", sent = { "^buy%s", "^order%s" }, point = "soak",
        body = "There are three kinds, and each fills its own gauge: beer raises <b>Tox</b>, milk and water raise <b>Soak</b>, food raises <b>Full</b>. When one is full, buy another kind.",
        pointed = "They are the three small boxes by your name." },
      { title = "Remember this place", key = "mapmark tavern", sent = { "^mapmark%s" },
        body = "You will want to come back here. Give the place a name, and from then on typing <b>tavern</b> walks you here from anywhere on your map, and sits you down." },
      { title = "Good to know", good = true, last = "Got it",
        body = "<b>look</b> shows the prices. There are other places like this: the milkbar, south of the village green, sells drinks that can heal your health alone. It costs more, and a glass of milk is the cheapest there." },
    } },
  loot = {
    cards = {
      { title = "Well fought!", good = true, key = "put all from corpse in pack", sent = { "corpse" },
        body = "What it carried, if anything, is in its corpse. Put it all in your backpack; the shop buys it later." },
    } },
  ground = {
    cards = {
      { title = "No corpse here", key = "put all from ground in pack", sent = { "^put%s.*ground", "^put%s.*floor", "^get%s" },
        body = "Some monsters leave none. What they had lies on the ground instead, and <b>look</b> lists it under the exits." },
    } },
  -- {item} and {food}: what would not go in the pack, and its last word when it was food
  refused = {
    cards = {
      { title = "Some things stay out", key = "get all from {from}", sent = { "^get%s", "^take%s" },
        body = "The {item} does not go in a pack. You can still carry it yourself." },
      { title = "Eat it", key = "eat {food}", sent = { "^eat%s" }, food = true, point = "full",
        body = "Food heals you and fills you up. When you are full you have to wait a while before you can eat more.",
        pointed = "Full, with the glowing rim by your name, shows how much you have eaten." },
    } },
  coins = {
    cards = {
      { title = "Take the money", key = "get coins from pack", sent = { "^get%s.*coin", "^get%s.*money", "^get%s+all" },
        body = "There were coins in that corpse, and now they are in your pack. Take them out and they count as your money." },
    } },
  score = {
    cards = {
      { title = "See how you are doing", key = "score", sent = { "^score" },
        body = "It shows your health, how much experience you can spend, and what you still need for the next level." },
    } },
  sell = { to = 7, place = "the shop", title = "Time to sell",
    why = "You can sell what you found there.",
    body = "You have a good load in your pack by now, and the shop in the village buys it.",
    lost = "The shop is in the village, one step north of the road east of the village green.",
    cards = {
      { title = "Sell what you found", key = "sell all from pack", sent = { "^sell%s" },
        body = "You are paid at once. Want to know what one thing is worth first? Type <b>value</b> and its name." },
      { title = "Room for more", good = true, last = "Back to it",
        body = "The shop also sells things: <b>list</b> shows them, and <b>buy</b> gets you one." },
    } },
  bank = { to = 15, place = "the bank", title = "Keep your money safe",
    why = "Money you leave there is still yours if you die.",
    body = "The coins you carry stay behind when you die, but not the ones in the bank. It is in the village.",
    lost = "The bank is in the village: from the road just west of the shop go south, east and north.",
    cards = {
      { title = "Open an account", key = "open creditcard", sent = { "^open%s+credit" },
        body = "The teller gives you a card, and then the bank can keep your money." },
      { title = "Put your money in", key = "deposit {amount}", sent = { "^deposit%s" }, money = true,
        body = "Keep a few coins for small things. The rest is safe here." },
      { title = "Money for a bad day", good = true, last = "Got it",
        body = "If you die, come here first: <b>withdraw</b> and an amount gives you coins to pay for healing, before you go back for your things. <b>say teller help</b> lists what else the bank does." },
    } },
  gear = { to = 229, place = "the smithy", title = "You have outgrown some gear", rooms = { 229 },
    why = "You can buy weapons and armour there.",
    body = "You lose a piece of your first gear at each level, so now it is time to buy your own. The smithy in the village sells weapons and armour.",
    lost = "From the road just west of the shop go south and then west.",
    cards = {
      { title = "The smithy", key = "read sign", sent = { "^read%s+sign", "^look%s+at%s+sign", "^exa%a*%s+sign" },
        body = "The smith always has the same things for sale. The sign lists them with their prices." },
      { title = "Something of your own", good = true, last = "Got it",
        body = "Type <b>buy</b> and the name of a thing, and then <b>wear</b> or <b>wield</b> it. If you are short of coins, the bank is close by. "
          .. "The shop is worth a look too: <b>list</b> shows what other players have sold there." },
    } },
  kick = { cards = {
    { title = "You can kick now", key = "read guide", sent = { "^read%s+guide" }, next = "Next",
      body = "The Adventurers' Guild, which every new player belongs to, teaches a few spells. At level 5 you get <b>kick</b>, for use in a fight. Your guide has more about them." },
    { title = "Try it in your next fight", good = true, last = "Got it",
      body = "Just type <b>kick</b> while you are fighting. Each kick takes 10 sp. You also have <b>light</b> for dark places, which takes 20, and at level 10 comes <b>stun</b>, which takes 15." },
  } },
  -- the last lesson: a puzzle, and the newbie area `beyond` it, where the last card is
  next = { to = 2190, beyond = 14613, place = "Greedo's room", title = "Ready for more?",
    rooms = { 8, 23, 24, 199, 200, 201, 202, 2187, 2188, 2189, 2190, 14613 },
    why = "There is a puzzle to solve, and a new area beside it.",
    body = "Blanka's gets too easy after a while. North of the village is another newbie area, and on the way there is something new: a puzzle. Spend your experience and heal up before you go.",
    lost = "From the village green go east twice, north seven times, east and then north three times.",
    cards = {
      { title = "A puzzle", key = "get pot", sent = { "^get%s", "^take%s" },
        body = "There is more to do here than fighting: the game has many puzzles, and solving one is rewarded. Greedo the dwarf guards a pot of gold. See what happens when you try to take it." },
      { title = "What is the answer?", next = "Leave it for now", skip = 5,
        body = "He asks a riddle, and not everyone gets the same one. Think it over, and when you have an idea, <b>say</b> it to him. If you are stuck you can ask other players for a hint, or leave it and come back another day." },
      { title = "You solved it!", good = true, key = "get pot", sent = { "^get%s", "^take%s" },
        body = "Your first puzzle! It gave you experience too. The pot is yours now." },
      { title = "Look inside", key = "get all from pot", sent = { "^get%s.*pot", "^take%s.*pot" },
        body = "Things can hold other things, like your backpack does. <b>exa pot</b> shows what is in it." },
      { title = "On to the next area", key = "east",
        body = "Snowstar's area, for players up to level 9, starts in the clearing just east of here. Do not go west: a dragon lives there, and it kills new players fast." },
      { title = "You are on your own now", good = true, last = "Let me look around", web = "https://nanny.thorn.vip/",
        body = "Stay on this side of Greedo's room: only the rooms east of it are for new players. The monsters can be stronger than the ones you know, so fight one at a time, and walk away while you still have half your health.<br>"
          .. "There are quests too, which are not the same as puzzles: type <b>list</b> in the announcement center, just south of the road by the shop, to see them. The tourist office, near the bank, has a guided tour of the town and booklets about other areas.<br>"
          .. "The game's website, <b>nanny.thorn.vip</b>, has hints for the quests, and pages about the puzzles, the guilds and the world. That was the tutorial. Have fun!" },
    } },
  stats = { to = 1474, place = "the guild", title = "Time to advance",
    why = "You can spend your experience there.",
    body = "You have enough experience to make yourself stronger. Spend it at the adventurers' guild in the village.",
    lost = "The adventurers' guild is in the village, south of the shop and then down.",
    cards = {
      { title = "Ask the room", key = "help here", sent = { "^help%s+here" },
        body = "See the <b>[h]</b> after the room's name? It means the room has help of its own. Look for it wherever you go." },
      { title = "See what you can afford", key = "cost", sent = { "^cost" },
        body = "Experience buys better stats, and they make you stronger." },
      { title = "Raise your stats", key = "advance {stat}", next = "That is enough for now",
        body = "<b>dex</b>: you hit harder.<br><b>con</b>: you have more health.<br>"
          .. "<b>str</b>: you can carry more.<br><b>int</b>: you have more spell points.<br>"
          .. "Each step costs more than the last, so spread them, and type <b>cost</b> to see the prices." },
      { title = "Well done!", good = true, last = "Back to it",
        body = "Win more experience and come back for the next ones; <b>score</b> says how much you can spend. Wait with your level until the guild lets you raise no stat any further." },
    } },
  level = { to = 1474, place = "the guild", title = "Time for a new level",
    why = "You can take it there.",
    body = "Your stats are as high as your level allows. Take the next level at the adventurers' guild.",
    lost = "The adventurers' guild is in the village, south of the shop and then down.",
    cards = {
      { title = "Now your level", key = "advance level", sent = { "^advance%s+level" },
        body = "Your stats are as high as your level allows. One piece of your first gear goes when you advance, so look for something to replace it." },
      { title = "A new level!", good = true, last = "Back to it",
        body = "Now your stats can go higher again. Stats first, then the next level." },
    } },
}
local ORDER = { "death", "corpse", "rest", "heal", "loot", "ground", "refused", "coins", "score", "stats", "level", "sell", "bank", "gear", "kick", "next" }

function T.playing() return T.get():match("^play") ~= nil end
local function shown(name) return (T.get() .. " "):find(" " .. name .. " ", 1, true) ~= nil end

-- how many places other than the pub the player has been shown the way to
local function trips()
  local n = 0
  for _, name in ipairs({ "death", "sell", "bank", "stats", "level" }) do if shown(name) then n = n + 1 end end
  return n
end

-- the rooms of the village and the pub this map lacks, in their places
local function add_ways(more)
  local src = elro.STARTER_MAP and elro.STARTER_MAP.rooms or {}
  local rooms = {}
  local function add(id, r, anchor, ax, ay)
    local s = {}
    for k, v in pairs(r) do s[k] = v end
    -- a room on a map of its own keeps its place there
    if roomExists(anchor) and (r.area or "world") == "world" then
      local x, y, z = getRoomCoordinates(anchor)
      s.area, s.x, s.y, s.z = getRoomAreaName(getRoomArea(anchor)), x + r.x - ax, y + r.y - ay, z + (r.z or 0)
    end
    rooms[id] = s
  end
  for _, list in ipairs({ T.TOWN, more or {} }) do
    for _, id in ipairs(list) do
      if src[id] then add(id, src[id], 6, src[6].x, src[6].y) end
    end
  end
  elro.import_merge({ rooms = rooms, mud = elro.STARTER_MAP and elro.STARTER_MAP.mud or {} }, false)
  rooms = {}
  for _, r in ipairs(T.PUB) do
    add(r.id, { name = r.name, x = r.x, y = r.y, ex = r.ex, ud = { sarea = "blanka", terr = r.terr } }, 1847, 0, 0)
  end
  elro.import_merge({ rooms = rooms, mud = {} }, false)
end

-- the way from where the player is: rooms and directions, or nil
local function way(to)
  local from = here()
  if roomExists(from) and roomExists(to) and getPath(from, to) then
    local ids = {}
    for i, id in ipairs(speedWalkPath) do ids[i] = tonumber(id) end
    return ids, elro.norm(speedWalkDir[1])
  end
end

-- a bar of NannyBasics' panes with a pulsing rim, or none; false when it is not on the screen
local function point(key)
  if not key and not T.pointing then return false end
  local N = type(NannyBasics) == "table" and NannyBasics
  local ok, seen = pcall(function() return N.point(key) end)
  T.pointing = key and ok and seen or nil
  return T.pointing ~= nil
end

local function purse()
  local s = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  return type(s) == "table" and tonumber(s.gold) or nil
end
-- what to put in the bank: all but some small change, in tens; nil when there is little
local function amount()
  local g = purse() or 0
  local n = math.floor((g - math.min(50, g / 2)) / 10) * 10
  return n > 0 and n or nil
end
-- the bank, once there is money to take there
function T.bank_ready()
  if not T.toBank or (purse() or T.BANK) < T.BANK then return false end
  T.toBank, T.due = nil, T.due or {}
  T.due.bank = true
  return true
end

local function tip_end()
  local tip = T.tip
  if not tip then return end
  point(nil)
  kill("teachT")
  T.tip = nil
  T.close()
  T.stop_drawing()
  set(T.get() .. " " .. tip.name)
  -- there is money now
  if tip.at and (tip.name == "corpse" or tip.name == "sell") then T.toBank = true end
  T.bank_ready()
  for _, name in ipairs(ORDER) do if not shown(name) then return tip_next() end end
  set("done")
end

function tip_card(n)
  local c = T.TIPS[T.tip.name].cards[n]
  if not c or c.food and not T.food or c.gone and not T.tip.gone then return tip_end() end
  if c.money and not amount() then return tip_card(n + 1) end
  local function fill(s) return s and s:gsub("{(%a+)}", { item = T.item, food = T.food, stat = T.next_stat(), from = T.from, amount = amount() }) or nil end
  if c.next and T.tip.name == "stats" and not T.next_stat() then n = n + 1 c = T.TIPS.stats.cards[n] end
  T.tip.at = n
  T.stop_drawing()
  local body = fill(c.body)
  if point(c.point) then body = body .. " " .. c.pointed end
  T.card({ title = c.title, body = body, key = fill(c.key), good = c.good, quit = tip_end,
    buttons = c.last and { { c.last, tip_end, true }, c.web and { "Open the website", function() openUrl(c.web) end } or nil } or c.next and { { c.next, function() tip_card(c.skip or n + 1) end, true } } or nil })
end

-- a player who just got a new body is weak, and what killed them may still be at the corpse
local tip_show
local function corpse_choice()
  T.card({ title = "You are weak now", quit = tip_end,
    body = "Praying does not give you all your health back, and what killed you is probably still there. "
      .. "Your coins and loot stay where you fell, so heal first and get them after that.",
    buttons = {
      { "Heal first", function()
        -- the pub again, even for someone who has been shown it
        set((T.get():gsub(" rest", "")))
        T.tip, T.back = nil, true
        T.close()
        T.due.rest = true
        tip_next()
      end, true },
      { "Risk it", function() T.well = true tip_show() end } } })
end

-- the card for where the player is now: the next step of the way, or what to do there
function tip_show()
  local tip = T.tip
  if tip.name == "corpse" and not T.well then
    if not T.shown then corpse_choice() end
    return
  end
  local t = T.TIPS[tip.name]
  local to = tip.name == "corpse" and T.fell or t.to
  if t.beyond and tip.at and here() == t.beyond then
    if tip.at < #t.cards then
      kill("teachT")
      T.stop_drawing()
      tip_card(#t.cards)
    end
    return
  end
  if t.seat and here() == t.seat then
    if (tip.at or 1) == 1 then
      kill("teachT")
      T.stop_drawing()
      tip_card(2)
    end
    return
  end
  if not to or here() == to then
    if not (tip.at and T.shown) then tip_card(tip.at or 1) end
    return
  end
  -- the wrong way out of the last trip's room: its card waits under the warning
  if tip.at and t.beyond and T.peril then return end
  -- leaving is the player's choice; only a ghost is led back
  if tip.at and tip.name ~= "death" then return tip_end() end
  tip.at = nil
  point(nil)
  T.stop_drawing()
  local ids, dir = way(to)
  if not ids and not tip.added then
    tip.added = true
    add_ways(t.rooms)
    ids, dir = way(to)
  end
  -- the whole story until the first step, then a line of it
  tip.told = tip.told or here()
  local first = tip.told == here()
  if not ids then
    T.card({ title = t.title, body = t.body .. " " .. t.lost, quit = tip_end })
    return
  end
  T.lit = {}
  for _, id in ipairs(ids) do
    T.lit[id] = true
    repaint(id)
  end
  aim(ids[1])
  local left = #ids == 1 and "One more step to " .. t.place .. "." or #ids .. " steps to " .. t.place .. "."
  T.card({ title = t.title, body = first and t.body .. " Follow the golden rooms." or left .. " " .. t.why,
    key = dir, quit = tip_end })
end

local URGENT = { death = 3, corpse = 2, rest = 1, heal = 1 }

-- the next tip that is due; an urgent one takes the place of one that is up
function tip_next()
  if not T.playing() then return end
  T.due = T.due or {}
  for _, name in ipairs(ORDER) do
    if T.due[name] and not shown(name) then
      if T.tip then
        if (URGENT[name] or 0) <= (URGENT[T.tip.name] or 0) then return end
        T.due[T.tip.name] = T.tip.name ~= "loot" or nil
        kill("teachT")
      end
      T.due[name] = nil
      T.tip = { name = name }
      return tip_show()
    end
  end
end

local MOMENT = { loot = true, ground = true, refused = true }

function T.need(name)
  if not T.playing() or shown(name) or (T.tip and T.tip.name == name) then return end
  if T.ghost and name ~= "death" then return end
  if MOMENT[name] then T.where = here() end
  -- a corpse does not wait
  if name == "loot" and T.tip then return end
  T.due = T.due or {}
  T.due[name] = true
  tip_next()
end

T.STATS = { dex = true, con = true, str = true, int = true }
local TURN = { "dex", "con", "str", "int" }
T.STEP = 1.5                                 -- what a step of a stat costs, against the one before
T.LIKE = { dex = 0.5 }                       -- dex may cost twice as much as the others and still go first

-- a line of 'cost': what the next step of a stat takes
function T.priced(stat, xp)
  stat = tostring(stat):lower()
  if T.STATS[stat] then T.price = T.price or {} T.price[stat] = tonumber(xp) end
end

-- the stat to raise next: the best buy among those there is experience for; nil when there is none.
-- Before any 'cost' it is each in turn.
function T.next_stat()
  local best, least
  for _, k in ipairs(TURN) do
    local p = T.price and T.price[k]
    if p and not (T.full and T.full[k]) and p <= (T.spend or p) and (not least or p * (T.LIKE[k] or 1) < least) then
      best, least = k, p * (T.LIKE[k] or 1)
    end
  end
  if best or (T.price and next(T.price)) then return best end
  local from = 0
  for i, k in ipairs(TURN) do if k == T.stat then from = i end end
  for i = 1, #TURN do
    local k = TURN[(from + i - 1) % #TURN + 1]
    if not (T.full and T.full[k]) then return k end
  end
end

-- a stat was raised: the count kept until the next 'cost'
local function raised(stat)
  local p = T.price and T.price[stat]
  if not p then return end
  T.price[stat] = math.ceil(p * T.STEP)
  if T.spend then T.spend = math.max(0, T.spend - p) end
end

-- the level: once no stat goes higher and the points it takes are there
local function level_ready()
  for k in pairs(T.STATS) do if not (T.full and T.full[k]) then return false end end
  return T.points == true
end

-- what 'score' and 'cost' say can be spent; the experience the game sends counts more than that
function T.can_spend(n)
  T.spend = n
  local s = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  local exp = type(s) == "table" and tonumber(s.exp)
  if not exp or not n then return end
  T.kept, T.keptLvl = exp - n, tonumber(s.level)
  if n < T.EXP and T.due then T.due.stats = nil end
end

-- the stats card again, for the next one
local function next_step()
  local c = T.tip and T.tip.name == "stats" and T.tip.at and T.TIPS.stats.cards[T.tip.at]
  if c and c.next then tip_card(T.tip.at) end
end
-- 'advance <stat>' and no refusal
function T.raised(stat)
  raised(stat)
  next_step()
end

-- health and experience, read as the message comes
function T.char(key)
  if not T.playing() then return end
  local ch = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char or {}
  if key == "gmcp.Char.Vitals" and type(ch.Vitals) == "table" then
    local hp, max = tonumber(ch.Vitals.hp), tonumber(ch.Vitals.maxhp)
    if hp and max and max > 0 and hp < max * T.LOW then
      T.need("rest")
      local gold = type(ch.Status) == "table" and tonumber(ch.Status.gold) or 0
      if shown("rest") and trips() >= 2 and gold >= T.GOLD_HEAL then T.need("heal") end
    elseif hp and max and hp >= max * T.WELL and T.due then T.due.heal = nil end
    -- healed: now the things left behind
    if T.back and hp and max and hp >= max * T.WELL then
      T.back, T.well = nil, true
      T.due = T.due or {}
      T.due.corpse = true
      if T.tip and (T.tip.name == "rest" or T.tip.name == "heal") then tip_end() else tip_next() end
    end
  elseif key == "gmcp.Char.Status" and type(ch.Status) == "table" then
    if too_high() then
      if not T.tip then set("done") end
      return
    end
    local lvl = tonumber(ch.Status.level)
    if T.lvl ~= lvl then T.lvl, T.full = lvl, nil end
    -- sent only while points are missing
    T.points = ch.Status.neednp == nil
    if level_ready() then T.need("level") end
    if T.bank_ready() then tip_next() end
    T.gear_ready()
    -- some characters are sent without their guild
    local guild = tostring(ch.Status.guild or "adventurer"):lower()
    if (lvl or 0) >= T.KICK and guild:find("adventurer", 1, true) then T.need("kick") end
    if (lvl or 0) >= T.NEXT_LEVEL and trips() >= 2 then T.need("next") end
    local kept = T.keptLvl == lvl and T.kept or 0
    if (tonumber(ch.Status.exp) or 0) - kept >= T.EXP then T.need("stats") end
  end
end

-- the game sends these only to a client that asked
function T.hello()
  if (T.playing() or T.get() == "offer") and type(sendGMCP) == "function" then pcall(sendGMCP, 'Core.Supports.Add ["Char 1"]') end
end

-- a line about coins, just after something was put in the pack
function T.coin_line(s)
  s = tostring(s or "")
  if T.putT and not s:find("cannot") and not s:find("will not") then T.need("coins") end
end

-- the guild's answer to 'advance <stat>': no experience left, so back to hunting
function T.spent()
  local tip = T.tip
  if not T.advT then return end
  kill("advT")
  if tip and tip.name == "stats" and tip.at then tip_card(#T.TIPS.stats.cards) end
end
-- or a stat that goes no higher at this level; with all four there it is time for the level
function T.capped(s)
  if not T.advT or tostring(s):find("enough experience") then return end
  T.full = T.full or {}
  T.full[T.stat] = true
  kill("advT")
  if not level_ready() then return next_step() end
  T.need("level")
  if T.tip and T.tip.name == "stats" then tip_end() end
end

-- nothing went in the pack: an empty corpse, or none
function T.nothing()
  if T.putT and (T.loads or 0) > 0 then T.loads = T.loads - 1 end
end

-- ways out of a room that a new player should not take; `stay`: the card is up until they are back
T.PERIL = { [2190] = {
  west = { title = "Turn back!", stay = true,
    body = "This is no place for a new player. The dragon Tinyani lives out here and will kill you in no time." },
  north = { title = "Careful here",
    body = "This side is not a newbie area. It is safer to go back, and then east." },
} }
T.PERIL_FAR = 8                              -- steps from the room after which the card gives up

-- a move, as the game tells it: the warning to show for it, or nil
function T.peril_move(info)
  if type(info) ~= "table" or not T.playing() or T.ghost then T.peril = nil return end
  local from, id = tonumber(info.from) or 0, tonumber(info.num)
  local cmd = tostring(info.cmd or "")
  local p = (T.PERIL[from] or {})[elro.norm and elro.norm(cmd) or cmd]
  if p then T.peril = { from = from, p = p }
  elseif T.peril and (id == T.peril.from or not T.peril.p.stay) then T.peril = nil end
  if T.warned and not T.peril then
    T.warned = nil
    T.close()
  end
  return T.peril
end

function T.warn()
  local w = T.peril
  if not w or w.hushed or T.tip and URGENT[T.tip.name] then return end
  local ids, dir = way(w.from)
  if ids and #ids > T.PERIL_FAR then w.hushed = true T.close() return end
  T.warned = true
  T.card({ title = w.p.title, body = w.p.body, key = dir, quit = function()
    w.hushed, T.warned = true, nil
    T.close()
    if T.tip then tip_show() end
  end })
end

-- a piece of the first gear is gone: the smithy, once there is money for it, on hand or in the bank
function T.gear_ready()
  if T.outgrown and (shown("bank") or (purse() or 0) >= T.GEAR) then
    T.outgrown = nil
    T.need("gear")
  end
end

-- the riddle was answered
function T.solved()
  if T.tip and T.tip.name == "next" and (T.tip.at or 9) <= 2 then
    kill("teachT")
    tip_card(3)
  end
end

function T.dead()
  T.loads = nil
  -- no way is shown back to a place that kills at once
  T.ghost, T.fell = true, not T.login and not (T.peril and T.peril.p.stay) and elro.current or nil
  T.peril, T.warned = nil, nil
  T.back, T.well = nil, nil
  T.need("death")
end
-- a body again, by the card or without it
function T.alive()
  T.ghost = nil
  if T.fell then T.need("corpse") end
end

-- something the pack did not take, and whether it was food
function T.refused(item)
  if not T.putT or T.item and T.food then return end
  T.item = item
  T.food = T.spoils and item:match("(%S+)$") or nil
  T.spoils = nil
  T.need("refused")
end

-- the game knows no corpse here; an empty one is answered in another way
function T.no_corpse()
  if not T.corpseT or T.ghost then return end
  if T.tip and T.tip.name == "corpse" and T.tip.at then
    kill("corpseT") kill("teachT")
    T.tip.gone = true
    return tip_card(2)
  end
  if shown("ground") then return end
  kill("corpseT")
  -- looting a corpse is still to be learnt
  if T.tip and T.tip.name == "loot" then
    kill("teachT")
    T.tip = nil
    T.close()
  end
  T.need("ground")
end

-- a room of the newbie area walked into by the player's own choice
function T.roamed(area)
  if not T.playing() or T.tip or T.ghost or area ~= "blanka" then return end
  T.quietRooms = (T.quietRooms or 0) + 1
  if (T.lvl or 1) >= 2 and (T.kills or 0) >= T.KILLS and T.quietRooms >= T.ROAM then T.need("next") end
end

function T.killed()
  T.kills, T.quietRooms = (T.kills or 0) + 1, 0
  if not T.playing() or shown("score") and shown("loot") then return end
  -- the second kill, or one after a card about the first
  local second = T.fought or shown("loot") or shown("ground")
  T.fought = true
  kill("lootT")
  local room = here()
  T.lootT = tempTimer(1, function()
    T.lootT = nil
    if here() == room then T.need("loot") end
    if second then T.need("score") end
  end)
end

-- another room: what a kill left is behind, so its cards go, and come with a later kill
local function moved_on()
  if not T.where or T.where == here() then return false end
  T.where = nil
  for name in pairs(MOMENT) do if T.due then T.due[name] = nil end end
  local tip = T.tip
  if not tip or not MOMENT[tip.name] or (tip.at or 1) > 1 then return false end
  if T.teachT then tip_end() return true end
  T.tip, T.item, T.food = nil, nil, nil
  T.close()
  tip_next()
  return true
end

function T.arrive()
  if too_high() then
    over("done")
    T.card({ good = true, title = "You made it!", body = "This is Blanka's newbie world, made for players below level 9.",
      buttons = { { "Close", function() T.close() end, true } } })
    return
  end
  over(fresh() and "learn new 1" or "learn 1")
  teach(1)
end

function T.finish()
  T.close()
  set("play")
  legend()
  T.hello()
end

-- the map keeps what it has; 'mapstarter add' has the rest
function T.stop()
  T.close()
  kill("teachT")
  if T.get() == "offer" then
    set("no")
    plain(false)
  elseif T.walking() then over("no")
  elseif T.lesson() then
    set("no")
    legend()
  elseif T.playing() then
    if T.pointing then pcall(function() NannyBasics.point() end) T.pointing = nil end
    T.tip, T.due = nil, nil
    T.stop_drawing()
    set("done")
  end
end

-- someone who knows the game gets the starter map
function T.decline()
  T.close()
  set("no")
  plain(false)
  elro.starter.install(true)
  cecho("\n<green>[elro]: your map starts with Lars Town and the places a new player needs. "
        .. "'mapstarter' lists them; 'maptutorial' shows you the way to a newbie area.\n<reset>")
end

-- a login or a move, after the room's text is on the screen
function T.moved()
  local id = here()
  if T.get() == "offer" then
    if too_high() then return T.decline() end
    local small = not T.login
    if not T.shown or (small and T.shown.big) then T.offer(small) end
    return
  end
  if T.lesson() then
    if not T.shown then teach(T.lesson()) end
    return
  end
  if T.playing() and moved_on() then return end
  if T.tip then return tip_show() end
  if not T.walking() then return end
  T.lit = T.lit or {}
  local i = index(id)
  if i then
    finish_drawing()
    for k, w in ipairs(T.WALK) do
      T.lit[w.id] = k > i or nil
      repaint(w.id)
    end
    T.last = i
    T.step(i)
    return
  end
  local info = type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info or {}
  local back = index(tonumber(info.from) or 0) and BACK[elro.norm and elro.norm(info.cmd or "") or info.cmd]
  T.card({ title = "That is another way",
    body = back and "No harm done. One step back and you are on the golden way again."
      or "Look around if you like. The golden rooms on the map are the way to Blanka's newbie world.",
    key = back, at = T.last or 1, of = #T.WALK - 1 })
end

local function active() return T.get() == "offer" or T.walking() or T.lesson() ~= nil or T.tip ~= nil end

-- the package came to a player already in the game, whose room was shown before it: the game
-- sends a level to nobody else, so that will do
local function in_game()
  local s = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  if T.login and T.mid and type(s) == "table" and s.level then T.seen_room() end
end

local function wait_login()
  T.login, T.mid = true, true
  T.hello()
  in_game()
end

-- an empty map: the offer waits for the first room the game shows. False when it is not for this player.
function T.arm()
  if too_high() then return false end
  set("offer")
  plain(true)
  if elro.current then T.moved() else wait_login() end
  return true
end

-- a restart halfway
function T.resume()
  if T.drawT then return true end
  if active() or T.playing() then wire(true) end
  T.hello()
  if not active() then return false end
  if T.busy() then plain(T.env() ~= nil) end
  if T.walking() then
    T.lit = {}
    for _, w in ipairs(T.WALK) do if roomExists(w.id) then T.lit[w.id] = true end end
  end
  if elro.current then T.moved() else wait_login() end
  return true
end

-- the first exits line after a login: the game shows a room and sends nothing about it
function T.seen_room()
  if not T.login or not active() or T.drawT then return end
  kill("moveT")
  T.moveT = tempTimer(0.5, function() T.moveT = nil if T.login and not T.shown then T.moved() end end)
end

-- another map is loaded, with a state of its own
function T.forget()
  T.close()
  for _, n in ipairs({ "drawT", "pulseT", "moveT", "teachT", "lootT", "putT", "advT", "corpseT" }) do kill(n) end
  T.tip, T.due, T.item, T.food, T.spoils, T.ghost, T.fell, T.full = nil, nil, nil, nil, nil, nil, nil, nil
  T.back, T.well, T.fought, T.loads, T.where, T.toBank = nil, nil, nil, nil, nil, nil
  T.kills, T.quietRooms, T.peril, T.warned, T.outgrown = nil, nil, nil, nil, nil
  T.stat, T.lvl, T.points, T.kept, T.keptLvl, T.price, T.spend = nil, nil, nil, nil, nil, nil, nil
  T.state, T.lit, T.goal, T.new, T.login, T.told = nil, nil, nil, nil, nil, nil
end

-- every tip once more, from wherever the player is
function T.again()
  T.tip, T.due, T.item, T.food, T.fought = nil, nil, nil, nil, nil
  if T.pointing then point(nil) end
  if T.walking() then over("play") end
  T.stop_drawing()
  T.finish()
  cecho("\n<green>[elro]: the tutorial's tips come again, each when it is needed. 'maptutorial stop' ends them.\n<reset>")
end

function elro.cmd_tutorial(arg)
  if not elro.nanny() then
    cecho("\n<yellow>[elro]: the tutorial is NannyMUD's; there is none for this game.\n<reset>")
    return
  end
  arg = (arg or ""):lower()
  if arg == "stop" then T.stop() elseif arg == "tips" then T.again() else T.start() end
end

-- what the mapper asks a tour about, and what the tour listens to: only while it runs
local GUIDE = { ring = T.ring, env = T.env, bare = T.busy, quiet = function() return T.quiet end, forget = T.forget }

local function unwire()
  for _, h in ipairs(T.handlers or {}) do pcall(killAnonymousEventHandler, h) end
  for _, id in ipairs(T.lineT or {}) do pcall(killTrigger, id) end
  T.handlers, T.lineT = nil, nil
end

-- the mapper was uninstalled: at once, whatever the tour was doing; its state stays with the map
function T.leave()
  T.close()
  for _, k in ipairs({ "pulseT", "drawT", "advT", "corpseT", "putT", "teachT", "lootT", "moveT", "offT" }) do kill(k) end
  elro.guide = nil
  unwire()
end

function wire(on)
  -- a moment later: rooms are still being painted plain again, and this may be one of the handlers
  if not on then
    kill("offT")
    T.offT = tempTimer(4, function() T.offT, elro.guide = nil, nil unwire() end)
    return
  end
  kill("offT")
  if elro.guide == GUIDE and T.handlers then return end
  unwire()
  elro.guide = GUIDE
  if type(registerAnonymousEventHandler) ~= "function" or type(tempRegexTrigger) ~= "function" then return end
  T.handlers = {
    registerAnonymousEventHandler("gmcp.Room.Info", function()
      T.login = nil
      local info = type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info
      T.roamed(type(info) == "table" and info.area)
      local peril = T.peril_move(info)
      if not active() and not peril then return end
      kill("moveT")
      T.moveT = tempTimer(0.25, function()
        T.moveT = nil
        if active() then T.moved() end
        T.warn()
      end)
    end),
    registerAnonymousEventHandler("sysConnectionEvent", function() T.login, T.mid = true, nil end),
    registerAnonymousEventHandler("sysProtocolEnabled", function(_, p) if p == "GMCP" then T.hello() end end),
    -- raised for every Char message, before the event of the message itself
    registerAnonymousEventHandler("gmcp.Char", function(_, key)
      if key == "gmcp.Char.Status" then in_game() end
      T.char(key)
    end),
    registerAnonymousEventHandler("sysDataSendRequest", function(_, cmd) T.sent(cmd) end),
    -- a command of the mapper's own is not sent to the game
    registerAnonymousEventHandler("elroMarkSet", function(_, name) T.sent("mapmark " .. name) end),
    registerAnonymousEventHandler("sysWindowResizeEvent", function() T.replace() end),
    registerAnonymousEventHandler("MudletBordersChanged", function() T.replace() end),
  }
  T.lineT = {
    tempRegexTrigger([=[^(?:<\w+>)?\s*There (?:is|are) \w+ obvious exits?]=], function() T.seen_room() end),
    tempRegexTrigger([=[^(?:> ?|<[^>]*>)*You killed ]=], function() T.killed() end),
    tempRegexTrigger([=[^(?:<[^>]*>)*You die\.(?:<[^>]*>)*$]=], function() T.dead() end),
    tempRegexTrigger([=[^(?:<[^>]*>)*You reappear in a more solid form]=], function() T.alive() end),
    tempRegexTrigger([=[^(?:> ?|<[^>]*>)*From what\?]=], function() T.no_corpse() end),
    tempRegexTrigger([=[You have outgrown it\.]=], function() T.outgrown = true T.gear_ready() end),
    tempRegexTrigger([=[You solved my riddle!]=], function() T.solved() end),
    tempRegexTrigger([=[you failed to move anything]=], function() T.nothing() end),
    tempRegexTrigger([=[That would spoil it!]=], function() T.spoils = true end),
    tempRegexTrigger([=[The (.+) will not let itself be put into the .*pack\.]=], function() T.refused(matches[2]) end),
    tempRegexTrigger([=[\bcoins?\b]=], function() T.coin_line(line) end),
    tempRegexTrigger([=[\b(?:[Bb]ack)?[Pp]ack cannot contain ]=], function() T.need("sell") end),
    tempRegexTrigger([=[You must advance your level to gain more experience]=], function() T.need("stats") end),
    tempRegexTrigger([=[You can spend (\d+) experience points]=], function() T.can_spend(tonumber(matches[2])) end),
    tempRegexTrigger([=[you do not have enough experience]=], function() T.spent() end),
    tempRegexTrigger([=[^(?:<[^>]*>)*\w+\.*: (Con|Dex|Int|Str)\s+\d+ costs\s+(\d+) xp]=], function() T.priced(matches[2], matches[3]) end),
    tempRegexTrigger([=[you are not of high enough level]=], function() T.capped(line) end),
  }
end
