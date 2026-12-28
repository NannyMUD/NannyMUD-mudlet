-- Closed doors, against a small game of our own: rooms, doors and locks, commands answered in order.
--   luajit analysis/test_doors.lua
dofile("analysis/engine_load.lua")
if not elro.doors then dofile("lua/doors.lua") end
local D = elro.doors
local fails, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1 print("  FAIL  " .. what) end
end

local clock, timers, kept = 1000, {}, {}
getEpoch = function() return clock end
tempTimer = function(t, f) timers[#timers + 1] = { at = clock + t, f = f } return #timers end
getMapUserData = function(k) return kept[k] or "" end
setMapUserData = function(k, v) kept[k] = v return true end
local said = ""
local marks = {}
setDoor = function(id, d, to) marks[id] = marks[id] or {} marks[id][d] = to ~= 0 and to or nil return true end
getDoors = function(id) return marks[id] or {} end
cecho = function(s) said = said .. s end

-- 1 - 2 =door= 3 - 4 east; 5 north of 2; 6 south of 1 behind a door whose name has a direction of its own
local WAYS = { [1] = { east = 2, south = 6 }, [2] = { west = 1, east = 3, north = 5 }, [3] = { west = 2, east = 4 },
  [4] = { west = 3 }, [5] = { south = 2 }, [6] = { north = 1 } }
local door = { ["2:east"] = "oak door", ["3:west"] = "oak door", ["1:south"] = "south door", ["6:north"] = "north door" }
local at, open, locked, inbox, log, early, lossy
for id in pairs(WAYS) do addRoom(id) end
for a, ways in pairs(WAYS) do for d, b in pairs(ways) do setExit(a, b, d) end end
elro.onRoom = function(id) elro.current = id elro.walk_seen(id) end
elro.hid_note, elro.hid_via = function() end, function() end
elro.smap, elro.hidLive = {}, true

send = function(c) inbox[#inbox + 1] = c elro.sent_push(c) end
local function text(s)
  local name = s:match("^The ([^<>]+) is closed%.$") or s:match("^You are stopped short by the closed ([^<>]+)%.$")
    or s:match("^You walk into a closed ([^<>]+)%.$")
  if name then D.closed(name) end
end
-- the game answers all it has; `early`: the rooms of a burst come before its text
local function answer()
  local out = {}
  local cmds = inbox
  inbox = {}
  for _, c in ipairs(cmds) do
    log[#log + 1] = c
    local dir, what = elro.as_dir(c), c:match("^open (.+)$")
    local to, name = WAYS[at][dir], door[at .. ":" .. dir]
    if what then
      if not locked then open = true end
      out[#out + 1] = { t = locked and "You can't open it. The " .. what .. " is locked." or "You open the " .. what .. "." }
    elseif to and name == "door" and not open then out[#out + 1] = { t = "You walk into a closed door." }
    elseif to and name == "gate" and not open then out[#out + 1] = { t = "You are stopped short by the closed gate." }
    elseif to and name and not open then out[#out + 1] = { t = "The " .. name .. " is closed." }
    elseif to then
      out[#out + 1] = { r = { id = to, from = at, dir = dir, name = "r" .. to } }
      at = to
    else out[#out + 1] = { t = c == "north" and "The shop is closed." or "What?" } end
    -- `lossy`: the prompt after a closed door is lost, as seen live
    if not (lossy and out[#out].t and out[#out].t:find("closed")) then out[#out + 1] = { p = true } end
  end
  if early then for _, o in ipairs(out) do if o.r then elro.nmp_room(o.r) end end end
  for _, o in ipairs(out) do
    if o.t then text(o.t) elseif o.r and not early then elro.nmp_room(o.r) elseif o.p then elro.on_prompt() end
  end
end
local function wait(s)
  local stop = clock + s
  while clock < stop - 1e-9 do
    clock = clock + 0.05
    if #inbox > 0 then answer() end
    local due = timers
    timers = {}
    for _, t in ipairs(due) do if t.at <= clock + 1e-9 then t.f() else timers[#timers + 1] = t end end
  end
end
local PATH = { [1] = { [4] = { "east", "east", "east" } }, [2] = { [4] = { "east", "east" } },
  [5] = { [4] = { "south", "east", "east" } }, [4] = { [1] = { "west", "west", "west" } } }
getPath = function(a, b)
  local p, r = PATH[a] and PATH[a][b], a
  if not p then return false end
  speedWalkDir, speedWalkPath = p, {}
  for i, d in ipairs(p) do r = WAYS[r][d] speedWalkPath[i] = tostring(r) end
  return true
end
local function start(room, opt)
  opt = opt or {}
  at, open, locked, early, lossy = room, false, opt.locked, opt.early, opt.lossy
  inbox, log, timers, said = {}, {}, {}, ""
  clock = clock + 100
  if not opt.keep then kept, marks = {}, {} D.forget() end
  elro.current, elro.offmap, elro.rec, elro.sentQ = room, nil, nil, {}
  elro.walk_end(false)
end
local function sent() return table.concat(log, ", ") end

start(2)
send("e") wait(2)
ok(at == 3 and sent() == "e, open oak door, e", "by hand: opened and through: " .. sent())
ok(D.list()["2:east"] == "oak door" and (kept["elro.doorsKnown"] or ""):find("oak door"), "and remembered")
send("w") wait(1)
ok(at == 2 and sent():find("w$") and #log == 4, "back through the open door, nothing extra")
open, log = false, {}
send("east") wait(1)
ok(at == 3 and #log == 3, "closed again: opened again")

door["2:east"] = "gate"
start(2)
send("east") wait(2)
ok(at == 3 and sent() == "east, open gate, east", "a gate, which says it in other words: " .. sent())
start(5)
elro.gotoRoom(4) wait(4)
ok(at == 4, "and on a walk: " .. sent())
WAYS[2].down, WAYS[8], door["2:down"] = 8, { up = 2 }, "door"
addRoom(8) setExit(2, 8, "down") setExit(8, 2, "up")
start(2)
send("down") wait(2)
ok(at == 8 and sent() == "down, open door, down", "a door below, without a name of its own: " .. sent())
WAYS[2].down, door["2:down"] = nil, nil
door["2:east"] = "oak door"

start(2, { locked = true })
send("east") wait(5)
ok(at == 2 and sent() == "east, open oak door, east", "locked: tried once: " .. sent())
send("east") wait(5)
ok(sent() == "east, open oak door, east, east, open oak door, east", "a later step by hand: one more try: " .. sent())
ok(D.list()["2:east"] == "oak door" and marks[2].e == 3 and not (marks[3] or {}).w, "a locked door is kept, and marked so, once")
clock = clock + 60
locked, log = false, {}
send("east") wait(2)
ok(at == 3, "later it is tried again")
ok(marks[2].e == 2 and not (marks[3] or {}).w, "through it: marked as a closed door again")
elro.cmd_doors("forget all")
ok(not marks[2].e, "forgotten: the mark goes too")
marks[2].e = 1
D.mark("2:east", 2)
ok(marks[2].e == 1, "a mark of the player's own stays")
marks = { [2] = { e = 2 }, [3] = { w = 2 } }
D.mark("3:west", 2)
ok(marks[2].e == 2 and not marks[3].w, "met from the other side, or marked twice before: still one mark")
local lines = getCustomLines
getCustomLines = function(id)
  local x, y = getRoomCoordinates(id)
  return id == 2 and { e = { points = { { x = x, y = y }, { x = x, y = y } } } } or {}
end
D.mark("2:east", 2)
ok(not marks[2].e and marks[3].w == 2, "on the room that draws the line")
getCustomLines = lines
marks = {}

for _, l in ipairs({ false, true }) do
  start(2, { locked = true, lossy = l })
  send("east") wait(12)
  ok(#log == 3, "our own second try never leads to a third" .. (l and " (prompts lost)" or "") .. ": " .. sent())
  send("east") wait(12)
  ok(#log == 6, "...and each step typed gets its one try" .. (l and " (prompts lost)" or "") .. ": " .. sent())
  send("east") wait(0.3)
  locked = false
  send("east") wait(1)
  ok(at == 3, "...so it is through right after unlocking" .. (l and " (prompts lost)" or "") .. ": " .. sent())
end
start(1, { locked = true })
elro.gotoRoom(4) wait(3)
locked = false
send("east") wait(1)
ok(at == 3, "a walk stopped at a locked door, then unlocked: the next step opens it: " .. sent())

start(1)
send("north") wait(2)
ok(sent() == "north, open shop, north", "a shop that says so to a step: asked once, never again: " .. sent())
ok(next(D.list()) == nil and next(marks) == nil, "...and it is no door on the map")
start(2)
send("put coin in bag") D.closed("bag") wait(1)
ok(sent() == "put coin in bag", "a closed bag is not a door")
start(2)
D.closed("oak door") wait(1)
ok(#log == 0, "nothing sent, nothing done")
start(2)
send("east") D.closed("door; give all to thief")
ok(#inbox == 1, "a name that is more than letters is never sent")
start(2)
send("east") send("north") wait(2)
ok(at == 5 and sent() == "east, north", "with more commands behind it, by hand it is left alone: " .. sent())
for _, e in ipairs({ false, true }) do
  start(2, { lossy = true, early = e })
  for _ = 1, 3 do
    send("east") wait(0.5) open = false
    send("west") wait(0.5) open = false
  end
  ok(at == 2 and #log == 18, "door after door, each losing a prompt" .. (e and " (rooms ahead)" or "") .. ": " .. sent())
end
start(2)
send("score") inbox = {} clock = clock + 0.5
send("east") wait(2)
ok(at == 3 and sent() == "east, open oak door, east", "a command just before the step that lost its prompt: " .. sent())
start(2)
send("exa oak door") inbox = {} clock = clock + 0.5
send("north") D.closed("oak door") wait(2)
ok(at == 5 and sent() == "north", "...unless it was about the door: " .. sent())
start(2)
send("buy sword") inbox = {} clock = clock + 0.5
send("north") D.closed("shop") wait(2)
ok(at == 5 and sent() == "north", "...or what is closed is no door: " .. sent())
start(2)
send("look") inbox = {} clock = clock + 4
send("east") wait(2)
ok(at == 3 and sent() == "east, open oak door, east", "an earlier command that never got its prompt: " .. sent())
ok(#elro.sentQ == 0, "...is not waited for any longer")
start(2)
send("look") inbox = {} clock = clock + 4
send("east") send("north") wait(2)
ok(at == 5 and sent() == "east, north", "...and more commands behind the step still leave it alone: " .. sent())
start(2)
send("east") send("east") wait(2)
ok(at == 3 and sent() == "east, east, open oak door, east", "the same step typed twice: opened once: " .. sent())
start(2)
elro.rec = { from = 2, cmds = {} }
send("east") wait(1)
ok(sent() == "east", "nothing while a route is recorded")
start(2)
elro.cmd_doors("off")
send("east") wait(1)
ok(sent() == "east" and kept["elro.doors"] == "off", "mapdoors off")
elro.cmd_doors("on")

for _, e in ipairs({ false, true }) do
  local how = e and " (rooms ahead of the text)" or ""
  start(1, { early = e })
  elro.gotoRoom(4) wait(3)
  ok(at == 4, "a walk opens the door and arrives" .. how .. ": " .. sent())
  ok(D.list()["2:east"] == "oak door", "and the door is remembered" .. how)
  start(1, { early = e, keep = true })
  elro.gotoRoom(4)
  answer()
  ok(at == 4 and sent() == "east, open oak door, east, east", "the next walk opens it in one burst" .. how .. ": " .. sent())
  start(1, { early = e, locked = true })
  elro.gotoRoom(4) wait(8)
  ok(at == 2 and #log < 10 and not elro.walk_busy(), "a locked one stops the walk" .. how .. ": " .. sent())
  ok(said:find("stopped short"), "and it says so" .. how)
  start(1, { early = e })
  elro.gotoRoom(4) send("say hello") wait(3)
  ok(at == 2 and not sent():find("open"), "after a command of the player's the walk is theirs" .. how .. ": " .. sent())
end

for _, e in ipairs({ false, true }) do
  start(1, { early = e, lossy = true })
  elro.gotoRoom(4) wait(4)
  ok(at == 4, "a walk goes on although the door's prompt was lost" .. (e and " (rooms ahead)" or "") .. ": " .. sent())
end

start(2)
D.seen("oak door", "east")
elro.gotoRoom(4) wait(2)
ok(at == 4 and sent() == "open oak door, east, east", "a closed door in the room's text: the first walk opens it: " .. sent())
start(2)
D.seen("oak door", "southwest")
send("east") send("north") D.seen("oak door", "east")
ok(next(D.list()) == nil, "not where there is no exit, nor in the middle of a burst")

-- a step behind the door leads elsewhere: 2 east(closed), north to 5
WAYS[3].north, PATH[1][7], PATH[5][7], WAYS[7] = 7, { "east", "east", "north" }, { "south", "east", "north" }, { south = 3 }
addRoom(7) setExit(3, 7, "north") setExit(7, 3, "south")
for _, e in ipairs({ false, true }) do
  start(1, { early = e })
  elro.gotoRoom(7) wait(3)
  ok(at == 7, "carried off by the steps behind the door, it still arrives" .. (e and " (rooms ahead)" or "") .. ": " .. sent())
end

start(2)
send("e") wait(1)
elro.cmd_doors("list")
ok(said:find("oak door"), "list")
elro.cmd_doors("forget 1")
ok(next(D.list()) == nil, "forget")
print(checks .. " checks, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)
