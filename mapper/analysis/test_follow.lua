-- mapfollow: two characters in one Mudlet. Each profile is its own Lua world in Mudlet, so each is one
-- here: the shipped core and follow.lua loaded twice, with the global events carried between them.
--   luajit analysis/test_follow.lua
local fails, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1 print("  FAIL  " .. what) end
end

local clock = 1000
local worlds = {}

local function world(name)
  local W = { name = name, sent = {}, said = {}, timers = {}, handlers = {} }
  local env = setmetatable({}, { __index = _G })
  env._G = env
  W.env = env
  env.dofile = function(p) local f = assert(loadfile(p)) return setfenv(f, env)() end
  env.loadfile = function(p) local f, e = loadfile(p) return f and setfenv(f, env), e end
  env.dofile("analysis/engine_load.lua")
  env.getEpoch = function() return clock end
  env.send = function(c) W.sent[#W.sent + 1] = c end
  env.cecho = function(s) W.said[#W.said + 1] = s end
  env.sendGMCP = function(s) W.asked = s end
  local data = {}
  env.getMapUserData = function(k) return data[k] or "" end
  env.setMapUserData = function(k, v) data[k] = v return true end
  env.tempTimer = function(t, f) W.timers[#W.timers + 1] = { at = clock + t, f = f } return #W.timers end
  env.registerAnonymousEventHandler = function(ev, f) W.handlers[ev] = f return ev end
  env.killAnonymousEventHandler = function() end
  env.raiseGlobalEvent = function(ev, ...)
    for _, o in ipairs(worlds) do if o ~= W and o.handlers[ev] then o.handlers[ev](ev, ...) end end
  end
  env.gmcp = { Char = { Status = { name = name } }, Party = {} }
  env.dofile("lua/follow.lua")
  local elro = env.elro
  elro.strict_on = function() return false end
  -- the map: 1 -east- 2 =enter door= 3 -east- 4 -east- 5, and 4 =climb rope= 6
  env.reset_map()
  for id = 1, 6 do env.addRoom(id) end
  elro.smap = { ["2:3"] = "enter door", ["3:2"] = "leave", ["4:6"] = "open hatch" .. elro.SDELIM .. "climb rope" }
  elro.onRoom = function(id) elro.current = id elro.walk_seen(id) end
  elro.hid_note, elro.hid_moved, elro.hid_via = function() end, function() end, function() end
  elro.current, elro.hidLive = 1, true
  worlds[#worlds + 1] = W
  return W
end

local A, B, C = world("Alder"), world("Birch"), world("Cedar")
local function wait(s)
  local stop = clock + s
  while clock < stop - 1e-9 do
    clock = clock + 0.05
    for _, W in ipairs(worlds) do
      local due = W.timers
      W.timers = {}
      for _, t in ipairs(due) do
        if t.at <= clock + 1e-9 then t.f() else W.timers[#W.timers + 1] = t end
      end
    end
  end
end
-- the game: W stands in `to`, having come by `cmd` ("none" when moved by something else)
local function land(W, to, cmd, from, carried)
  if cmd and cmd ~= "none" and not carried then W.env.elro.sent_push(cmd) end
  W.env.elro.nmp_room({ id = to, from = from or W.env.elro.current, dir = cmd or "none", name = "r" .. to })
  W.env.elro.sentQ = {}
end
local function party(following)
  for _, W in ipairs({ A, B }) do
    W.env.gmcp.Party.Info = { members = {
      { name = "Alder", leader = 1, following = 0 }, { name = "Birch", leader = 0, following = following } } }
    W.handlers["gmcp.Party.Info"]()
  end
end
local function took(W) local s = table.concat(W.sent, "|") W.sent = {} return s end
local function marked(W) local n = 0 for _ in pairs(W.env.elro.follow.marks()) do n = n + 1 end return n end
local function both(id) land(A, id, "none", 0) land(B, id, "none", 0) wait(12) took(A) took(B) end

print("off, and roles")
party(1)
both(2)
land(A, 3, "enter door") wait(3)
ok(took(B) == "", "off by default: nothing is sent")
B.env.elro.cmd_follow("on")
ok(B.asked and B.asked:find("Party 1", 1, true), "on asks the game for the party")
party(1)
ok(B.env.elro.follow.leader() == "Alder" and A.env.elro.follow.leader() == nil, "the game's word says who follows whom")
ok(B.env.gmcp.Party.Info.members == nil, "the members are taken out once read")

print("learning")
both(2)
land(A, 3, "enter door") wait(0.8)
ok(#B.sent == 0, "the game's own follow has its second first")
wait(0.4)
ok(took(B) == "enter door", "still there after a second: the leader's command is sent")
land(B, 3, "enter door")
ok(marked(B) == 1 and marked(A) == 1, "the exit is marked in both maps")
wait(3)
ok(took(B) == "", "and sent once")

print("marked")
both(2)
land(A, 3, "enter door")
ok(took(B) == "enter door", "a marked exit is followed at once")
land(B, 3, "enter door") wait(3)
ok(took(B) == "", "once")
both(2)
land(A, 3, "enter door") wait(3) took(B)
ok(took(B) == "", "a command that did not work is not sent again")

print("what is never sent")
both(1)
land(A, 2, "east") wait(3)
ok(took(B) == "", "a compass step the game failed to follow is left alone")
both(4)
land(A, 1, "none", 0) wait(3)
ok(took(B) == "", "a teleport is not followed")
both(4)
land(A, 6, "none") wait(3)
ok(took(B) == "", "nor a move by something else")
both(4)
land(A, 6, "climb rope") land(B, 6, "climb rope") wait(3)
ok(took(B) == "" and marked(B) == 1, "taken along by the game: nothing sent, nothing marked")
both(4)
land(A, 6, "climb rope") party(0) wait(3)
ok(took(B) == "", "not following any more: nothing sent")
party(1)
both(4)
B.env.elro.rec = { cmds = {} }
land(A, 6, "climb rope") wait(3)
ok(took(B) == "", "not while recording a way")
B.env.elro.rec = nil
ok(took(C) == "" and took(A) == "", "neither the leader nor a stranger sends anything")

print("several commands")
both(4)
land(A, 6, "climb rope") wait(1.2)
ok(took(B) == "open hatch|climb rope", "a recorded way is sent whole")
land(B, 6, "climb rope")
ok(marked(B) == 2, "and learned")

print("catching up")
both(2)
land(A, 3, "enter door")
ok(took(B) == "enter door", "through the marked exit")
wait(0.1) land(A, 4, "east") wait(0.1) land(A, 5, "east") wait(0.1)
land(B, 3, "enter door") wait(0.4)
ok(took(B) == "east", "the leader had gone on: its next step")
land(B, 4, "east") wait(0.4)
ok(took(B) == "east", "and the one after")
land(B, 5, "east") wait(3)
ok(took(B) == "" and marked(B) == 2, "together again, and no compass exit marked")
both(2)
land(A, 3, "enter door") took(B) wait(0.2)
land(B, 3, "enter door") land(A, 4, "east") land(B, 4, "none") wait(3)
ok(took(B) == "", "side by side: the game's follow does the next step")

print("the mark goes when the game follows by itself")
both(2)
land(A, 3, "enter door") took(B)
land(B, 3, "none")
ok(marked(B) == 1 and marked(A) == 1, "in both maps")
both(2)
land(A, 3, "enter door") wait(1.2) took(B) land(B, 3, "enter door")
ok(marked(A) == 2, "and is learned again if it fails again")

print("walks")
local E = A.env.elro
local function walk() E.walk_steps({ "east", "enter door", "east", "east" }, { "2", "3", "4", "5" }, 1) end
both(1) walk()
ok(took(A) == "east|enter door", "a walk stops past a marked exit")
ok(E.walk_busy(), "and counts as running")
land(A, 2, "east") land(B, 2, "none") land(A, 3, "enter door")
ok(took(A) == "" and took(B) == "enter door", "the follower is sent through")
wait(0.3) land(B, 3, "enter door")
ok(took(A) == "east|east", "and the walk goes on as soon as it is there")
land(A, 4, "east") land(A, 5, "east")
ok(not E.walk_busy() and E.walkQueue == nil, "to its end")
both(1) walk() took(A)
land(A, 2, "east") land(B, 2, "none") land(A, 3, "enter door") wait(1.8)
ok(took(A) == "", "it waits for a late follower")
wait(0.6)
ok(took(A) == "east|east", "but not for ever")
E.walk_end()
both(1) walk() took(A)
land(A, 2, "east") wait(4)
ok(took(A) == "" and not E.walk_busy(), "a door that does not open ends the walk")
ok(tonumber(E.follow.marks()["2:3"]) > 1, "an exit is timed by the walks through it")
both(1) land(B, 5, "none", 0) wait(6) walk()
ok(took(A) == "east|enter door|east|east", "with the follower elsewhere it does not wait")
E.walk_end()
both(1) land(B, 5, "none", 0) wait(6)
E.smap["2:3"] = "say help"
walk()
ok(took(A) == "east|say help", "a walk stops past a spoken step")
land(A, 2, "east", 1) wait(1)
ok(took(A) == "" and E.walk_busy(), "and waits while nothing happens")
land(A, 3, "none", 0)
ok(took(A) == "east|east", "and goes on when the room has come")
E.smap["2:3"] = "enter door"
E.walk_end()
both(1) walk() took(A)
E.walk_steps({ "west" }, { "4" }, 5)
ok(took(A) == "", "a walk added to a waiting one waits behind it")
land(A, 2, "east") land(B, 2, "none") land(A, 3, "enter door") land(B, 3, "enter door")
ok(took(A) == "east|east|west", "and keeps its place")
E.walk_end()
B.env.elro.cmd_follow("off")
both(1) walk()
ok(took(A) == "east|enter door|east|east", "with mapfollow off there it does not wait")
E.walk_end()

print("sent off by someone spoken to")
B.env.elro.cmd_follow("on")
B.env.elro.cmd_follow("forget all")
both(1)
E.smap["2:3"] = "say help"
land(A, 2, "east", 1) land(B, 2, "none", 1) wait(1) took(A) took(B)
A.env.elro.sentQ = {}
land(A, 3, "none", 2) wait(1.5)
ok(took(B) == "say help", "the follower says it too, though the game names no command")
ok(not B.env.elro.follow.taken(2, 3), "being sent off is not being taken along")
land(B, 3, "none", 2)
ok(marked(B) == 1 and B.env.elro.follow.marks()["2:3"] ~= nil, "and the exit is marked")
both(2) land(A, 3, "none", 2) wait(0.1)
ok(took(B) == "say help", "at once the second time")
land(B, 3, "none", 2)
ok(marked(B) == 1, "and the mark stays")
land(A, 4, "east", 3)
ok(B.env.elro.follow.taken(3, 4), "a leader's step is")
print("a command that moves you later")
B.env.elro.cmd_follow("forget all")
E.smap["2:3"] = "touch lamp"
A.env.elro.late_mark(2, 3)
both(2) A.env.elro.sentQ = {}
land(A, 3, "none", 2) wait(1.5)
ok(took(B) == "touch lamp", "the follower does it too")
land(B, 3, "none", 2)
ok(marked(B) == 1, "and the exit is marked")
both(1) took(A) walk()
ok(took(A) == "east|touch lamp", "a walk stops past it")
land(A, 2, "east", 1) land(B, 2, "none", 1) land(A, 3, "none", 2) land(B, 3, "none", 2) wait(1)
ok(took(A) == "east|east", "and goes on when the room has come")
E.walk_end()
E.smap["2:3"] = "enter door"
B.env.elro.cmd_follow("off")
print("jumps the player recorded")
B.env.elro.cmd_follow("on")
E.smap["5:1"] = "ask home"
both(5)
land(A, 1, "none", 0) wait(1.2)
ok(took(B) == "ask home", "a recorded jump is followed")
local noted
B.env.elro.hid_note = function(was, id) noted = B.env.elro.smap[was .. ":" .. id] end
land(B, 1, "none", 0)
ok(noted == "ask home", "the follower's map has it before a hidden way would be noted")
ok(B.env.elro.follow.marks()["5:1"] and E.follow.marks()["5:1"], "and it is learned")
both(5)
land(A, 1, "none", 0)
ok(took(B) == "ask home", "at once the second time")
land(A, 2, "east") wait(0.1) land(B, 1, "none", 0) wait(0.4)
ok(took(B) == "east", "and catches up from there")
both(5) E.smap["5:2"] = nil
land(A, 2, "none", 0) wait(3)
ok(took(B) == "", "one not recorded is not")
E.smap["5:2"] = "pray" E.follow.kept(5, 2) wait(1.2)
ok(took(B) == "pray", "until it is kept")
both(1) E.smap["1:3"] = "swim"
land(A, 4, "east", 3) wait(1.2)
ok(took(B) == "swim", "a step the game did not report is passed on with the next one")
land(B, 3, "none", 0) wait(0.4)
ok(took(B) == "east", "then that one")

print("dark rooms")
B.env.elro.stub_halo_update, B.env.elro.recenter = function() end, function() end
both(2)
B.env.elro.onOff = function() B.env.elro.offmap = 0 end
local room = B.env.elro.onRoom
B.env.elro.onRoom = function(...) B.env.elro.offmap = nil return room(...) end
local dark = B.env.elro.dark_room
dark()
ok(B.env.elro.current == 2 and B.env.elro.offmap, "a dark room by itself is off the map")
both(2)
land(A, 3, "enter door") wait(0.1) land(A, 4, "east") wait(0.1) land(A, 5, "east") wait(1.2)
took(B) dark()
ok(B.env.elro.current == 3 and not B.env.elro.offmap, "after the leader's command it is the leader's room")
wait(0.4)
ok(took(B) == "east", "and the follower goes on")
dark() wait(0.4)
ok(took(B) == "east", "through the next dark one too")
land(B, 5, "east") wait(3)
ok(took(B) == "" and B.env.elro.current == 5, "into the light")
both(2)
land(A, 3, "enter door") wait(1.2) took(B) wait(12) dark()
ok(B.env.elro.current == 2, "long after the command it says nothing")

both(2)
local exists = B.env.roomExists
B.env.roomExists = function(id) return id ~= 3 and id ~= 4 and exists(id) end
land(A, 3, "enter door") wait(0.1) land(A, 4, "east") wait(0.1) land(A, 5, "east") wait(1.2)
took(B) dark() wait(0.4)
ok(took(B) == "east" and B.env.elro.current == 2, "a dark room that is not on its map is walked through too")
dark() wait(0.4)
B.env.elro.hidSent = { { cmd = "east" } }
ok(took(B) == "east", "and the next")
land(B, 5, "east", 4)
ok(#B.env.elro.hidSent == 0 and B.env.elro.current == 5 and not B.env.elro.follow.unseen, "in the light it is back on the map, with no hidden way noted")
B.env.roomExists = exists

both(2) land(A, 3, "enter door", 2) B.env.elro.follow.marks()["2:3"] = nil wait(12) took(B)
both(2) land(A, 3, "enter door") wait(0.05) dark() wait(3)
ok(took(B) == "" and B.env.elro.current == 3, "brought into the dark by the game: nothing is sent")
both(2) dark() wait(0.05) land(A, 3, "enter door") wait(3)
ok(took(B) == "" and B.env.elro.current == 3 and not B.env.elro.offmap, "also when the line comes first")
both(2) dark() wait(3) land(A, 3, "enter door") wait(1.2)
ok(B.env.elro.current == 2 and B.env.elro.offmap, "an earlier look in the dark is not that")
both(2)
B.env.elro.follow.marks()["2:3"] = "1"

print("how long to wait")
local BF = B.env.elro.follow
BF.lags = {}
for _ = 1, 3 do
  both(1) land(A, 2, "east") wait(0.1) land(B, 2, "none")
end
ok(BF.patience() == 1, "a second until it is measured")
for _ = 1, 3 do both(1) land(B, 2, "none") wait(0.1) land(A, 2, "east") end
ok(#BF.lags == 6 and math.abs(BF.patience() - 0.3) < 0.01, "then three times the slowest step")
BF.marks()["2:3"] = nil
both(2) land(A, 3, "enter door") wait(0.25)
ok(took(B) == "", "the game has that long")
wait(0.1)
ok(took(B) == "enter door", "and no longer")
land(B, 3, "enter door")
ok(#BF.lags == 6, "a step of our own is not measured")
BF.lags = {}

print("rooms that move you after a while")
E.follow.marks()["2:3"], BF.marks()["2:3"] = "1", "1"
both(1) walk() took(A)
land(A, 2, "east") land(B, 2, "none") wait(8)
ok(E.walk_busy(), "an exit that is not timed gets ten seconds")
land(A, 3, "enter door") took(B)
ok(math.abs(tonumber(E.follow.marks()["2:3"]) - 8000) < 100, "and is timed")
wait(8.2) land(B, 3, "enter door")
ok(took(A) == "east|east", "the follower gets that long too")
E.walk_end()
both(1) walk() took(A)
land(A, 2, "east") land(B, 2, "none") wait(15)
ok(E.walk_busy(), "the next walk knows")
wait(6)
ok(not E.walk_busy(), "but does not wait for ever")
both(2) land(A, 3, "enter door") took(B) wait(0.5) land(A, 4, "east") wait(20) land(A, 5, "east")
land(B, 3, "enter door") wait(0.4)
ok(took(B) == "east", "a follower moved after twenty seconds still knows the way on")
land(B, 4, "east") wait(0.4)
ok(took(B) == "east", "all of it")
both(2) land(A, 3, "enter door") took(B) wait(0.5)
land(A, 4, "east", 3, true) wait(0.5) land(A, 5, "east") wait(0.5)
land(B, 3, "enter door") wait(2)
ok(took(B) == "", "a river is not a step to repeat")
land(B, 4, "none") wait(0.4)
ok(took(B) == "east", "once carried by it, the follower goes on")
E.follow.marks()["2:3"], BF.marks()["2:3"] = "1", "1"

print("long way behind, and names")
both(2)
land(A, 3, "enter door") took(B)
for _ = 1, 20 do land(A, 4, "east") land(A, 3, "west") end
land(A, 4, "east") land(A, 5, "east")
wait(6) land(B, 3, "enter door") wait(6)
ok(took(B) == "east", "late, but its own steps keep the way alive")
land(B, 4, "east") wait(1)
ok(took(B) == "east", "to the end")
A.env.gmcp.Char.Status.name, B.env.gmcp.Char.Status.name = "ALDER", "BIRCH"
ok(B.env.elro.follow.leader() == "Alder", "a name is the same in capitals")
both(2) land(A, 3, "enter door")
ok(took(B) == "enter door", "for the moves too")
A.env.gmcp.Char.Status.name, B.env.gmcp.Char.Status.name = "Alder", "Birch"

print("commands")
B.env.elro.cmd_follow("forget all")
B.env.elro.follow.marks()["2:3"], B.env.elro.follow.marks()["4:6"] = "1", "1"
B.said = {}
B.env.elro.cmd_follow("list")
ok(table.concat(B.said):find("enter door", 1, true), "list names the command")
B.env.elro.cmd_follow("forget 1")
ok(marked(B) == 1, "forget takes one")
B.env.elro.cmd_follow("forget all")
ok(marked(B) == 0, "or all")
B.env.elro.cmd_follow("on")
B.env.elro.follow.forget()
ok(B.env.elro.follow.on(), "the choice is kept with the map")
B.handlers["sysDisconnectionEvent"]()
ok(B.env.elro.follow.leader() == nil and A.env.elro.follow.with["Birch"] == nil, "a lost connection ends it on both sides")

print(string.format("test_follow: %d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
