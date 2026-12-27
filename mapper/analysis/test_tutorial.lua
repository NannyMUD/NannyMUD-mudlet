-- The new player's tutorial: offered at the first login, the way drawn, the cards, and what is left behind.
-- Run: luajit analysis/test_tutorial.lua
dofile("analysis/engine_load.lua")
getMudletHomeDir = getMudletHomeDir or function() return "." end
cecho = function() end
elro._nanny = true
elro.nanny = function() return true end
elro.bgLayout = false
elro.drawBg = false

local fails, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1 print("FAIL " .. what) end
end

local kept = {}
getMapUserData = function(k) return kept[k] or "" end
setMapUserData = function(k, v) kept[k] = v end
-- timers run when told to, in order
local queue, nextId = {}, 0
tempTimer = function(_, f) nextId = nextId + 1 queue[#queue + 1] = { nextId, f } return nextId end
killTimer = function(id) for i, q in ipairs(queue) do if q[1] == id then table.remove(queue, i) return true end end end
local function run(n) for _ = 1, n do local q = table.remove(queue, 1) if not q then return end q[2]() end end

local T = elro.tutorial
local installs = 0
elro.starter.install = function() installs = installs + 1 end
T.card = function(c) T.shown = c end
T.close = function() T.shown = nil end

local function at(num, name, ways, from, cmd, area)
  gmcp = { Room = { Info = { num = num, name = name, area = area or "world", exits = ways, from = from, cmd = cmd } } }
  elro.gmcp_room()
  T.login = nil
  T.moved()
end
local function new()
  T.forget()
  reset_map() elro.cs_reset()
  kept, queue, installs, gmcp = {}, {}, 0, nil
  elro.current, elro.merge, elro.declWait, elro.terrainOn, T.terrainWas, T.quiet = nil, nil, {}, true, nil, nil
end
local function count() local n = 0 for id in pairs(getRooms()) do if id < 800000 then n = n + 1 end end return n end
-- a login shows the church and sends nothing about it
local function login() T.seen_room() run(1) end
local function draw() for _ = 1, 40 do if T.drawT then run(1) end end end
local function press(i) T.shown.buttons[i][2]() end
local WAYS = { "north", "south", "east", "west" }

-- the offer
new()
elro.starter.on_load()
ok(T.get() == "offer" and installs == 0 and not T.shown, "an empty map waits for the login")
login()
ok(T.shown and T.shown.big and #T.shown.buttons == 2, "the first room shown brings the welcome card")
press(2)
ok(T.get() == "no" and installs == 1 and elro.terrainOn == true, "I know my way: the starter map as before")
new()
elro.starter.on_load()
login()
at(2, "the village green", WAYS, 1, "south")
ok(T.get() == "offer" and installs == 0 and T.shown and not T.shown.big, "walking off leaves the offer up, smaller")
ok(count() <= 2, "and adds no more to the map than was walked, " .. count())
press(1)
draw()
ok(T.walking() and T.shown.key == "east" and roomExists(1847), "it can be taken from there")
new()
gmcp = { Char = { Status = { level = 12 } } }
elro.starter.on_load()
ok(T.get() == "" and installs == 1, "a player past the newbie area is not asked")
new()
elro.starter.on_load()
gmcp = { Char = { Status = { level = 12 } } }
login()
ok(T.get() == "no" and installs == 1 and not T.shown, "nor when the level comes after the login")

-- installed by a player already in the game: their room was shown before the package came
new()
gmcp = { Char = { Status = { level = 1 } } }
elro.starter.on_load() run(1)
ok(T.shown and T.shown.big, "in the game already: the welcome card comes by itself")
new()
elro.starter.on_load() run(1)
ok(not T.shown, "no level yet: not in the game")

-- the way drawn, from a login the game sent no room for
new()
elro.starter.on_load()
login()
press(1)
ok(elro.terrainOn == false and T.env() == T.ENV and not elro.regions.on() and not elro.floors.on(), "plain rooms while it runs, no backdrops")
run(1)
ok(roomExists(1) and not roomExists(4) and elro.current == 1, "one room at a time, with the player in the church")
draw()
local beside = true
for i, w in ipairs(T.WALK) do
  if not roomExists(w.id) then beside = false break end
  local n = T.WALK[i + 1]
  if n and roomExists(n.id) then
    local ax, ay = getRoomCoordinates(w.id)
    local bx, by = getRoomCoordinates(n.id)
    if math.abs(ax - bx) + math.abs(ay - by) ~= 1 or getRoomArea(w.id) ~= getRoomArea(n.id) then beside = false end
    if (getRoomExits(w.id) or {})[w.to] ~= n.id then beside = false end
  end
end
ok(beside, "the whole way on one map, each room beside the one before and joined to it")
ok(getRoomEnv(1847) == elro.starter.AREA_ENV and getRoomEnv(5) == T.ENV, "the newbie area has its own colour")
ok(T.goal == 2 and T.shown.key == "south" and T.shown.at == 1, "the first card says south, and the green is next")

-- walking it
at(2, "the village green", WAYS, 1, "south")
ok(T.shown.key == "east" and T.goal == 4 and not T.lit[2] and T.lit[4], "the next card, and the trail shrinks")
at(3, "Lane of Ingis", { "north", "south", "west" }, 2, "south")
ok(T.shown.key == "north" and T.walking(), "off the way: one step back")
at(2, "the village green", WAYS, 3, "north")
ok(T.shown.key == "east", "and on again")

-- a restart on the way logs in at the church
T.state, T.lit, T.goal, T.shown, T.terrainWas, elro.terrainOn, elro.current = nil, nil, nil, nil, nil, true, nil
queue = {}
elro.starter.on_load()
ok(not T.shown, "a restart waits for the login")
login()
ok(T.shown and T.shown.key == "south" and T.goal == 2 and elro.terrainOn == false, "and goes on from the church")

local rooms = count()
for i = 2, #T.WALK do
  local p = T.WALK[i - 1]
  at(T.WALK[i].id, "a room", WAYS, p.id, p.to, ({ [65] = T.JOIN[1], [1847] = T.JOIN[2]  })[T.WALK[i].id])
end
ok(T.lesson() == 1 and T.shown.key == "say equip me" and elro.terrainOn == true and elro.regions.on(), "arrived: the first lesson, with the colours back")
ok(not next(elro.merge) and not T.lit and T.env() == nil and T.busy(), "the trail is gone, the legend still waits")

-- the lessons
queue = {}
T.sent("open creditcard")
ok(#queue == 0, "another command does not finish a lesson")
T.sent("say equip me")
run(1)
ok(T.lesson() == 2 and T.shown.key == "wear all", "asking for gear does")
T.state, T.shown, T.login, elro.current = nil, nil, nil, nil
elro.starter.on_load()
login()
ok(T.lesson() == 2 and T.shown.key == "wear all", "a restart keeps the lesson")
-- typed faster than the cards come
T.sent("wear all") T.sent("wield mace")
ok(T.shown.key == "wear all", "two at once: the card waits for the answers")
run(1)
ok(T.shown.key == "eq", "...and both count")
T.did = nil
T.state = "learn 2" T.shown = nil T.moved()
T.sent("wield mace")
ok(#queue == 0 and T.shown.key == "wear all", "the weapon first: the gear is still asked for")
T.sent("wear all") run(1)
ok(T.shown.key == "eq", "...and the weapon not again")
T.did = nil
T.state = "learn 2" T.shown = nil T.moved()
T.sent("wear all") run(1)
ok(T.shown.key == "wield mace", "then the weapon")
T.sent("wield mace") run(1)
ok(T.shown.key == "eq", "then what is in use")
T.sent("eq") run(1)
T.sent("toggle wimpy on") run(1)
ok(T.shown.buttons and T.lesson() == #T.LESSONS, "the last one ends with a button")
ok(not T.busy(), "and brings the legend")
press(1)
ok(T.get() == "play" and not T.shown and not T.busy(), "off to explore")
ok(installs == 0 and count() == rooms, "the whole starter map never came")

-- the tips while exploring
local function settle() for _ = 1, 60 do if T.teachT or T.lootT or T.offT then run(1) end end end
function getPath(a, b)
  local prev, q, h = { [a] = true }, { a }, 1
  while h <= #q do
    local u = q[h] h = h + 1
    for d, v in pairs(getRoomExits(u) or {}) do if v < 800000 and not prev[v] then prev[v] = { u, d } q[#q + 1] = v end end
  end
  if not prev[b] or a == b then return false end
  speedWalkDir, speedWalkPath = {}, {}
  while b ~= a do
    table.insert(speedWalkDir, 1, prev[b][2]) table.insert(speedWalkPath, 1, tostring(b))
    b = prev[b][1]
  end
  return true
end
local function vitals(hp) gmcp.Char = gmcp.Char or {} gmcp.Char.Vitals = { hp = hp, maxhp = 100 } T.char("gmcp.Char.Vitals") end
local function status(np, need, level, exp)
  gmcp.Char = gmcp.Char or {}
  gmcp.Char.Status = { level = level or 1, np = np, neednp = need, exp = exp or 0 }
  T.char("gmcp.Char.Status")
end
local function walk(to, area)
  local n = 0
  while elro.current ~= to and T.shown and T.shown.key and n < 20 do
    local from, ways = elro.current, {}
    for d in pairs(getRoomExits(from)) do ways[#ways + 1] = d end
    local id = getRoomExits(from)[T.shown.key]
    local next_ways = {}
    for d in pairs(getRoomExits(id)) do next_ways[#next_ways + 1] = d end
    at(id, getRoomName(id), next_ways, from, T.shown.key, getRoomUserData(id, "sarea"))
    n = n + 1
  end
  return n
end
queue, elro.current, T.login = {}, 1847, nil
T.LOADS = 99                                 -- the shop by loads has a part of its own below
T.killed() settle()
ok(T.shown and T.shown.key == "put all from corpse in pack", "the first kill: loot it")
T.sent("put all from corpse in pack") settle()
ok(not T.shown and T.get() == "play loot" and T.tip == nil, "no coins in it: nothing about coins")
T.putT = nil
T.coin_line("You see a gold coin.")
ok(not T.shown, "nor for coins seen elsewhere")
T.sent("put all from corpse in pack")
T.coin_line("Small backpack cannot contain 12 coins.")
ok(not T.shown, "nor for coins that did not fit")
T.coin_line("You put 12 coins in the backpack.")
ok(T.shown and T.shown.key == "get coins from pack", "coins in the pack: take them out")
T.sent("get coins from pack") settle()
ok(not T.shown and T.tip == nil, "and that is all")
kept["elro.tutorial"], T.state = "play", nil
T.killed() settle()
T.sent("put all from corpse in pack") T.coin_line("You put 12 coins in the backpack.") settle()
ok(T.tip and T.tip.name == "coins", "coins in the first corpse: their card follows")
T.sent("get coins from pack") settle()
T.killed() settle()
ok(T.shown and T.shown.key == "score", "the second kill: how you are doing")
T.sent("score") settle()
T.killed() settle()
ok(not T.shown and T.get() == "play loot coins score", "each only once")

-- what does not go in the pack
T.refused("piece of cheese")
ok(not T.shown, "a refusal at another time is nothing")
T.sent("put all from corpse in pack")
T.spoils = true
T.refused("piece of cheese")
ok(T.shown and T.shown.key == "get all from corpse" and T.shown.body:find("The piece of cheese does"), "food stays out of the pack: take it by hand")
T.sent("get all from corpse") settle()
ok(T.shown and T.shown.key == "eat cheese", "and eat it")
T.sent("eat cheese") settle()
ok(not T.shown, "done with food")
kept["elro.tutorial"], T.state, T.item, T.food = "play loot coins score", nil, nil, nil
T.sent("put all from corpse in pack")
T.refused("heavy anvil")
T.sent("get all from corpse") settle()
ok(not T.shown and T.get() == "play loot coins score refused", "something else that stays out: no eating")

vitals(60)
ok(not T.shown, "a scratch is no reason to leave")
vitals(20)
ok(T.shown and T.shown.key == "north" and T.goal == 3014 and roomExists(8205), "hurt: the way to the pub")
local px, py = getRoomCoordinates(3035)
local bx, by = getRoomCoordinates(8205)
ok(bx - px == 1 and by == py and getRoomArea(8205) == getRoomArea(3035), "with the pub beside the lane")
T.need("sell")
ok(T.tip.name == "rest", "a full pack waits")
ok(walk(8205) == 4 and T.shown.key == "buy beer", "four steps to it, and what to buy")
local pointed
NannyBasics = { point = function(k) pointed = k return k ~= nil end }
T.sent("buy beer") settle()
ok(T.shown.title == "Watch your Tox" and pointed == "tox" and T.shown.body:find("glowing"), "a beer: Tox explained, its bar lit")
press(1)
ok(pointed == nil and not T.pointing, "and let go")
NannyBasics = nil
ok(T.shown.buttons and not T.shown.key, "and that ends it")
press(1)
ok(T.tip and T.tip.name == "sell" and T.shown.key == "west", "then the shop that was waiting")
walk(3015)
vitals(10)
ok(T.tip.name == "sell", "the pub is shown once")
ok(walk(7) == 7 and T.shown.key == "sell all from pack", "to the shop, and how to sell")
T.sent("sell all from pack") settle()
press(1)
ok(T.get() == "play loot coins score refused rest sell" and T.tip.name == "bank", "sold: money, so the bank")
ok(walk(15) and T.shown.key == "open creditcard", "it is found")
T.sent("open creditcard") settle()
press(1)
ok(not T.tip and not T.lit, "and then nothing")

status(5, nil, 1, 900)
ok(not T.tip, "little experience: no trip yet")
status(5, 175, 1, 990)
T.can_spend(119)
status(5, 175, 1, 1100)
ok(not T.tip, "more in all, but little of it to spend: not yet")
status(5, 175, 1, 1043 + 871)
ok(T.tip and T.tip.name == "stats" and T.shown.key == "south", "enough experience: go and advance")
ok(walk(1474) == 6 and T.shown.key == "help here", "to the guild, which has help of its own")
T.sent("help here") settle()
ok(T.shown.key == "cost", "then what it all costs")
T.sent("cost") settle()
ok(T.shown.key == "advance dex" and T.shown.buttons, "then the stats")
local function stat_wait() for _ = 1, 60 do if T.advT then run(1) end end end
T.sent("advance dex") stat_wait()
ok(T.shown.key == "advance con", "one after another, since each step costs more")
T.sent("advance int") stat_wait()
ok(T.shown.key == "advance dex", "and round again")
-- the game's own prices
T.can_spend(119)
for k, xp in pairs({ Con = 155, Dex = 788, Int = 30, Str = 30 }) do T.priced(k, xp) end
T.sent("advance int") stat_wait()
ok(T.shown.key == "advance str", "a stat there is experience for, the cheapest first")
T.can_spend(1043)
for k in pairs(T.STATS) do T.priced(k, 30) end
ok(T.next_stat() == "dex", "all alike: dex")
T.priced("dex", 155)
ok(T.next_stat() == "con", "dex far dearer: another one")
T.sent("advance dex")
T.capped("Sorry sir, but you do not have enough experience.")
T.spent()
ok(T.tip.name == "stats" and T.shown.buttons and not T.shown.key, "no experience left: back to hunting, and no word of advancing the level")
press(1)
ok(not T.tip and not T.shown, "and that is all for now")
T.can_spend(20)
ok(T.next_stat() == nil, "nothing can be paid for")
T.price, T.spend, T.kept = nil, nil, nil
for i, k in ipairs({ "dex", "con", "str", "int" }) do
  T.sent("advance " .. k)
  T.capped("Sorry sir, but you are not of high enough level.")
  if i == 3 then ok(not T.tip, "a stat that can still go up: not yet") end
end
ok(not T.tip, "no stat goes higher, but points are missing")
status(180, nil, 1, 900)
ok(T.tip and T.tip.name == "level" and T.shown.key == "advance level", "no stat goes higher and the points are there: now the level")
T.sent("advance level") settle()
press(1)
ok(T.get():find("level$") and not T.shown and not T.tip, "all but dying shown")

-- a monster that leaves no corpse
kept["elro.tutorial"], T.state = "play", nil
T.no_corpse()
ok(not T.tip, "the same answer to something else is nothing")
T.fought = nil
T.killed() settle()
T.sent("put all from corpse in pack") T.no_corpse()
ok(T.shown.key == "put all from ground in pack" and T.get() == "play", "no corpse: the ground, and looting one is still to come")
T.sent("put all from ground in pack") T.spoils = nil T.item = nil T.food = nil
T.refused("huge log") settle()
ok(T.shown and T.shown.key == "get all from ground", "what stays out is taken from there too")
T.sent("get all from ground") settle()
T.killed() settle()
ok(T.shown and T.shown.key == "put all from corpse in pack", "the next kill brings the corpse")
T.stop()

-- the loot card left open, and another kill
kept["elro.tutorial"], T.state, T.tip, T.due, T.fought = "play", nil, nil, nil, nil
T.killed() settle()
T.killed() settle()
ok(T.tip.name == "loot", "the loot card stays while it is open")
T.shown.quit()
ok(T.tip and T.tip.name == "score", "and score follows it, without another kill")
T.stop()

-- enough loot for the shop
T.LOADS = 5
kept["elro.tutorial"], T.state, T.tip, T.due, T.loads, elro.current = "play loot score", nil, nil, nil, nil, 1847
local function put(empty)
  T.sent("put all from corpse in pack")
  if empty then T.nothing() end
  for _ = 1, 60 do if T.putT then run(1) end end
end
for _ = 1, 4 do put() end
put(true)
ok(not T.tip, "four loads and an empty corpse: not yet")
put()
ok(T.tip and T.tip.name == "sell" and T.shown.title == "Time to sell", "the fifth: the shop")
T.stop()

-- a kill's cards go with its room
T.forget()
kept["elro.tutorial"], T.state, T.tip, T.due, elro.current = "play loot score", nil, nil, nil, 1847
T.need("stats")
T.sent("put all from corpse in pack") T.no_corpse()
ok(T.tip.name == "stats" and T.due.ground, "the ground waits behind the guild")
at(3014, "the road", { "north", "south" }, 1847, "north", T.JOIN[2])
ok(T.tip.name == "stats" and not T.due.ground, "and is forgotten in the next room")
T.stop()
T.forget()
kept["elro.tutorial"], T.state, elro.current = "play", nil, 1847
T.killed() settle()
ok(T.tip.name == "loot", "a kill")
at(3014, "the road", { "north", "south" }, 1847, "north", T.JOIN[2])
ok(not T.tip and not T.shown and T.get() == "play", "walked on without looting: the card goes, and is not counted as shown")
T.stop()

-- the bank, with money
T.forget()
kept["elro.tutorial"], T.state, T.tip, T.due, T.toBank, elro.current = "play", nil, nil, nil, true, 1847
gmcp = { Char = { Status = { gold = 20, level = 1 } } }
T.char("gmcp.Char.Status")
ok(not T.tip, "little money: no trip to the bank")
gmcp.Char.Status.gold = 349
T.char("gmcp.Char.Status")
ok(T.tip and T.tip.name == "bank", "enough of it: the bank")
elro.current = 15
T.moved()
gmcp = { Char = { Status = { gold = 349 } } }
T.sent("open creditcard") settle()
ok(T.shown.key == "deposit 290", "most of it goes in")
T.sent("deposit 300") settle()
ok(T.shown.body:find("withdraw"), "and how to get it out")
T.stop()

-- nothing left to kill
T.forget()
kept["elro.tutorial"], T.state, elro.current = "play loot score", nil, 1847
for _ = 1, 40 do T.roamed(T.JOIN[2]) end
ok(not T.tip, "many rooms, but no fighting yet: nothing")
for _ = 1, 5 do T.killed() end
settle()
for _ = 1, 24 do T.roamed(T.JOIN[2]) end
T.roamed("world")
ok(not T.tip, "not enough rooms, and the village does not count")
T.killed()
for _ = 1, 24 do T.roamed(T.JOIN[2]) end
ok(not T.tip, "a kill starts the count again")
T.roamed(T.JOIN[2])
ok(not T.tip, "a long walk without a kill, but level 1: the others are too dangerous")
T.lvl = 2
T.roamed(T.JOIN[2])
ok(T.tip and T.tip.name == "next", "at level 2: the next area")
T.stop()

-- another newbie area
T.forget()
kept["elro.tutorial"], T.state, T.tip, T.due, elro.current = "play rest sell bank", nil, nil, nil, 1847
status(5, 10, 2, 0)
ok(not T.tip, "level 2: the first area still")
status(5, 10, 3, 0)
local far = T.TIPS.next
ok(T.tip and T.tip.name == "next" and T.lit[far.to], "level 3: the way to a puzzle, all of it on the map")
walk(far.to)
ok(elro.current == far.to and T.shown.key == "get pot", "there: try to take it")
T.sent("get pot") settle()
ok(T.shown.buttons and not T.shown.key and T.shown.body:find("riddle"), "the riddle, with no answer given")
T.sent("say a guess") settle()
ok(T.tip.at == 2, "a guess leaves the card up")
press(1)
ok(T.shown.key == "east", "left for another day: on to the area")
T.tip.at = 2
T.solved()
ok(T.shown.key == "get pot" and T.shown.good, "solved: the pot")
T.sent("get all") settle()
ok(T.shown.key == "get all from pot", "and what is in it")
T.solved()
ok(T.shown.key == "get all from pot", "said twice, nothing goes back")
T.sent("get all from pot") settle()
ok(T.shown.key == "east", "then on to the area")
walk(far.beyond)
ok(elro.current == far.beyond and T.shown.title == "You are on your own now", "there")
do
  local url
  openUrl = function(u) url = u end
  press(2)
  ok(url == "https://nanny.thorn.vip/" and T.shown and T.shown.title == "You are on your own now", "the website opens and the card stays")
end
press(1)
ok(not T.tip, "and it is theirs to explore")
T.tip, T.state, elro.current = nil, "play rest sell bank", far.to
T.need("next")
at(far.beyond, "a clearing", { "west" }, far.to, "east")
ok(T.tip and T.tip.at == #far.cards, "straight past the puzzle: the last card all the same")
T.stop()

-- gear outgrown
T.forget()
kept["elro.tutorial"], T.state, elro.current = "play stats", nil, 1474
gmcp = { Char = { Status = { gold = 50, level = 2 } } }
T.outgrown = true
T.gear_ready()
ok(not T.tip, "a piece of gear gone, but no money: not yet")
gmcp.Char.Status.gold = 300
T.gear_ready()
ok(T.tip and T.tip.name == "gear" and T.shown.key == "up" and T.lit[229], "money for it: the way to the smithy")
walk(229)
ok(elro.current == 229 and T.shown.key == "read sign", "there: what it costs")
T.sent("read sign") settle()
press(1)
ok(not T.tip, "and how to buy")
T.outgrown = true
T.gear_ready()
ok(not T.tip, "once")
T.state, gmcp = "play bank", { Char = { Status = { gold = 5 } } }
T.outgrown = true
T.gear_ready()
ok(T.tip and T.tip.name == "gear", "money in the bank will do")
T.stop()

-- the guild's kick
T.forget()
kept["elro.tutorial"], T.state = "play stats level next", nil
local function guild_at(level, guild)
  gmcp = { Char = { Status = { level = level, guild = guild, gold = 5, neednp = 1 } } }
  T.char("gmcp.Char.Status")
end
guild_at(4, "Adventurer")
ok(not T.tip, "level 4: no kick yet")
guild_at(5, "Vikings")
ok(not T.tip, "another guild: not its kick")
guild_at(5, "Adventurer")
ok(T.tip and T.tip.name == "kick" and T.shown.key == "read guide", "level 5: the kick, wherever the player is")
T.sent("read guide") settle()
press(1)
ok(not T.tip, "and what it costs")
guild_at(5, "Adventurer")
ok(not T.tip, "once")
T.state = "play stats level next"
guild_at(6, nil)
ok(T.tip and T.tip.name == "kick", "no guild sent: told all the same")
T.stop()

-- the dangerous side of that room
T.forget()
kept["elro.tutorial"], T.state = "play next", nil
local function step_to(num, from, cmd, ways)
  gmcp = { Room = { Info = { num = num, name = "a room", area = "world", exits = ways, from = from, cmd = cmd } } }
  elro.gmcp_room()
  T.login = nil
  T.peril_move(gmcp.Room.Info)
  T.moved()
  T.warn()
end
local PIT = 700001
step_to(far.beyond, far.to, "east", { "west" })
ok(not T.shown, "east is safe")
step_to(far.to, far.beyond, "west", { "east", "west" })
step_to(PIT, far.to, "west", { "east", "west" })
ok(T.shown and T.shown.title == "Turn back!" and T.shown.key == "east", "west: turn back, and how")
step_to(PIT + 1, PIT, "west", { "east" })
ok(T.shown and T.shown.title == "Turn back!" and T.shown.key == "east", "further on it is still there")
step_to(PIT, PIT + 1, "east", { "east", "west" })
step_to(far.to, PIT, "east", { "east", "west" })
ok(not T.shown and not T.peril, "back: gone")
T.tip, T.state = nil, "play"
T.need("next")
T.tip.at = 5
step_to(PIT, far.to, "west", { "east", "west" })
ok(T.shown.title == "Turn back!" and T.tip and T.tip.name == "next", "west in the middle of the lesson: it waits")
step_to(far.to, PIT, "east", { "east", "west" })
ok(T.shown and T.shown.key == "east" and T.shown.title ~= "Turn back!", "and goes on when they are back")
T.tip, T.state = nil, "play next"
T.close()
step_to(PIT + 2, far.to, "north", { "south" })
ok(T.shown and T.shown.title == "Careful here" and T.shown.key == "south", "north: a milder word")
step_to(PIT + 3, PIT + 2, "north", { "south" })
ok(not T.shown, "said once on the way")
step_to(PIT, far.to, "west", { "east", "west" })
T.shown.quit()
step_to(PIT + 1, PIT, "west", { "east" })
ok(not T.shown, "closed by the player: their own choice")
T.dead()
ok(T.tip.name == "death" and not T.fell, "killed there: no way back to the corpse is offered")
T.forget()
T.stop()

-- hurt again, with money: the tavern
kept["elro.tutorial"], T.state, T.tip, T.due, elro.current, T.login = "play rest", nil, nil, nil, 1847, nil
gmcp = { Char = { Status = { gold = 40 } } }
vitals(20)
ok(not T.tip, "no money for it: nothing")
gmcp.Char.Status.gold = 150
vitals(20)
ok(not T.tip, "money, but little walking done yet: nothing")
T.state = "play rest sell bank"
vitals(20)
ok(T.tip and T.tip.name == "heal" and T.shown.body:find("tavern") and T.lit[2330], "money: the way to the tavern")
walk(2330)
ok(elro.current == 2330 and T.shown.key == "sit", "there: take a seat")
T.sent("sit")
elro.current = 9383
T.moved()
ok(T.tip and T.tip.at == 2 and T.shown.key == "buy beer", "on the stool, which is a room: order")
settle()
ok(T.tip.at == 2, "and the card stays until something is bought")
T.sent("buy milk") settle()
ok(T.shown.key == "mapmark tavern", "anything bought will do; then a name for the place")
local raise, told = raiseEvent, nil
raiseEvent = function(e, name) if e == "elroMarkSet" then told = name end end
elro.cmd_mark("tavern")
raiseEvent = raise
ok(told == "tavern" and elro.mark_find("tavern") == 9383, "the mark is on the stool, and is announced")
ok(elro.smap["2330:9383"] == "sit", "and the map knows the way to it")
T.sent("mapmark " .. told) settle()
ok(T.shown.title == "Good to know", "the last of it")
press(1)
ok(not T.tip and T.get() == "play rest sell bank heal", "once")
T.stop()

-- the tips once more
kept["elro.tutorial"], T.state = "done", nil
elro.cmd_tutorial("tips")
ok(T.get() == "play" and not T.shown, "'tips' waits for each again")
T.killed() settle()
ok(T.shown and T.shown.key == "put all from corpse in pack", "and they come")
T.stop()

-- dying
kept["elro.tutorial"], T.state, elro.current, T.login = "play", nil, 3015, nil
T.need("rest")
T.dead()
ok(T.tip.name == "death" and T.shown.key == "south" and T.fell == 3015, "dying goes before being hurt: the way to the church")
vitals(-1)
ok(T.tip.name == "death", "a ghost is not sent to the pub")
ok(T.shown.title == "You died" and T.shown.body:find("golden"), "the whole story first")
at(3014, "the road", { "north", "south" }, 3015, "south", T.JOIN[2])
ok(T.shown.title == "You died" and T.shown.body:find("ghost"), "and on the way it still says why")
walk(1)
ok(elro.current == 1 and T.shown.key == "pray", "in the church: pray")
T.sent("pray") T.alive() settle()
ok(T.tip.name == "death" and T.shown.key == "wear all", "alive: the gear on again first")
T.sent("wear all") T.sent("wield mace") settle()
ok(T.tip.name == "corpse" and #T.shown.buttons == 2 and not T.lit, "weak: healing or the corpse is a choice, with no way drawn yet")
local before = T.state
press(1)
ok(T.tip.name == "rest" and T.shown.key == "south", "healing first: the pub")
vitals(50)
ok(T.tip.name == "rest", "half healed: not yet")
vitals(100)
ok(T.tip.name == "corpse" and T.shown.key == "south", "healed: back for the things, with no choice to make")
walk(3015)
T.sent("get all from corpse") T.no_corpse()
ok(T.tip.name == "corpse" and T.shown.key == "get all from ground", "the corpse is gone: the ground")
T.sent("get all from ground") settle()
ok(T.tip and T.tip.name == "bank", "and it goes away; money again, so the bank")
walk(15)
ok(elro.current == 15 and T.shown.key == "open creditcard", "in the bank")
T.sent("open creditcard") settle()
press(1)
ok(not T.tip and not T.shown and T.get():find("bank"), "and that is all")
-- it ends by walking off too, whatever was or was not there
T.state, T.tip, T.due, T.well, elro.current = before, nil, nil, true, 3014
T.need("corpse")
walk(3015)
ok(T.tip.at == 1, "at the place")
at(3014, "the road", { "north", "south" }, 3015, "south", T.JOIN[2])
ok(not T.tip or T.tip.name ~= "corpse", "walking off ends it")
T.close() T.stop_drawing()
T.state, T.tip, T.due, T.well, elro.current = before, nil, nil, nil, 1
T.need("corpse")
press(2)
ok(T.tip.name == "corpse" and T.shown.key == "south", "or back for the things")
vitals(10)
ok(T.tip.name == "corpse", "the player chose it: no pub on the way")
walk(3015)
ok(elro.current == 3015 and T.shown.key == "get all from corpse", "where the player fell")
T.sent("get all from corpse") settle()
ok(T.tip and T.tip.name == "rest" and T.shown.key == "north", "and then the pub")
T.stop()

-- the other ways a tip begins and ends
kept["elro.tutorial"], T.state = "play", nil
elro.current = 6
status(5, 10, 1, 1000)
ok(T.tip and T.tip.name == "stats", "the guild again")
walk(1474)
at(223, "the announcement center", { "north", "down" }, 1474, "up")
ok(not T.tip and not T.shown and T.get() == "play stats", "walking out ends it: nobody is sent back")
kept["elro.tutorial"], T.state = "play", nil
status(5, 10, 1, 1000)
vitals(10)
ok(T.tip.name == "rest" and T.due.stats, "being hurt goes first")
T.shown.quit()
ok(T.tip.name == "stats" and T.get() == "play rest", "closing a card ends that tip only")
T.stop()
ok(T.get() == "done" and not T.shown and not T.lit, "stop ends it all")
queue = {}
T.stop_drawing() T.state = "play" T.stop()
settle()
ok(elro.guide == nil, "and nothing of it is left in the mapper")

-- left halfway
new()
elro.starter.on_load()
login()
press(1)
T.stop()
ok(T.get() == "no" and installs == 0 and elro.terrainOn == true and not T.drawT, "left halfway: no drawing goes on, and no full map")

-- by hand, on a map that has the rooms
new()
at(1, "the village church", { "north", "south", "east" }, 0, "none")
kept["elro.tutorial"], T.state = "done", nil
elro.cmd_tutorial("")
ok(T.get() == "walk" and elro.terrainOn == true and not T.env(), "started by hand it leaves the map's look alone")

print(string.format("tutorial: %d checks, %d failures", checks, fails))
os.exit(fails == 0 and 0 or 1)
