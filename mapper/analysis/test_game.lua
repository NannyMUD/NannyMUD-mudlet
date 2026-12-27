-- What is NannyMUD's own stays off on another game, and comes on by its address or its messages.
-- Run: luajit analysis/test_game.lua
dofile("analysis/engine_load.lua")
local said = {}
cecho = function(s) said[#said + 1] = s end
elro.autoflush = false
elro.HUBS = { harbour = true }
elro.shippedHints = { areas = { harbour = "world" }, rooms = {} }

local fails, checks = 0, 0
local function ok(cond, what)
  checks = checks + 1
  if not cond then fails = fails + 1 end
  print((cond and "ok   " or "FAIL ") .. what)
end
local host, kept
getMapUserData = function(k) return kept[k] or "" end
setMapUserData = function(k, v) kept[k] = v end
local installs = 0
elro.starter.install = function() installs = installs + 1 end
elro.tutorial.arm = function() return false end      -- test_tutorial has the offer
local cut = 0
local function play(h)
  host, kept, installs, cut = h, {}, 0, 0
  getConnectionInfo = function() return host, 23, false end
  elro._nanny, elro.hints_loaded, elro.gateAt = nil, nil, nil
  elro.hintArea = {}
  elro.current, elro._lastWays, elro._ownMoves, elro.declWait = nil, nil, nil, {}
  reset_map() ; elro.cs_reset()
end

play("mud.example.com")
ok(not elro.nanny(), "another address is another game")
elro.starter.on_load()
ok(installs == 0, "no starter map there")
elro.load_hints()
ok(elro.hintArea.harbour == nil and elro.shipped() == nil, "nor the shipped merge hints")
ok(not elro.is_hub("harbour") and elro.is_hub("world"), "nor NannyMUD's hubs")
ok(elro.starter.flag(1) == nil, "nor its notes on ways out")
elro.current = 5
elro.gate_seen()
ok(elro.gateAt == nil, "nor its spell gates")
elro.cmd_starter("add")
ok(installs == 0, "nor when asked for")
gmcp = { Room = { Info = { num = 5, name = "a", area = "town", exits = { e = 6 }, coords = "1,0,0,0" } } }
elro.gmcp_room()
ok(roomExists(5) and not elro.nanny(), "its rooms are mapped")

gmcp = { Room = { Info = { num = 7, name = "a", area = "town", exits = { "east" }, from = 0, cmd = "" } } }
elro.gmcp_room()
ok(elro.nanny() and kept["elro.nanny"] == "1", "a message as NannyMUD sends it settles it, and is remembered")
elro._nanny = nil
ok(elro.nanny(), "also after a restart")

play("mud.example.com")
elro.nmp_line("id=3|from=0|dir=none|name=x|area=a|exits=north|terr=")
ok(elro.nanny() and installs == 1, "so does its map line, which brings the starter map to an empty map")
for _, h in ipairs({ "130.236.254.159", "NannyMUD.lysator.liu.se", "" }) do
  play(h)
  elro.starter.on_load()
  ok(elro.nanny() and installs == 1, "NannyMUD at '" .. h .. "' is as before")
end
elro.load_hints()
ok(elro.hintArea.harbour == "world" and elro.is_hub("harbour"), "with its hints and hubs")

print(string.format("game: %d checks, %d failures", checks, fails))
os.exit(fails == 0 and 0 or 1)
