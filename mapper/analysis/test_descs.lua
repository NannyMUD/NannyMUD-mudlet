-- room descriptions: <long> lines of a room listing, kept at the prompt for the room you are in
-- Run: luajit analysis/test_descs.lua      (from the client dir)
dofile("analysis/engine_load.lua")
local D, X = elro.descs, NannyXml

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

reset_map()
local aid = addAreaName("town")
for id = 1, 2 do addRoom(id) ; setRoomArea(id, aid) ; setRoomCoordinates(id, id, 0, 0) ; setRoomName(id, "room " .. id) end
setExit(1, 2, "east")
elro.cs_reset()
local said = {}
cecho = function(s) said[#said + 1] = s end

local function listing(id, lines)
  elro.current, elro.offmap = id, false
  X.listeners.descs("short", "Room " .. id)
  for _, l in ipairs(lines) do X.listeners.descs("long", l) end
  D.prompt()
end

D.state = nil
listing(1, { "You are on a road.  To the west", "  rises Tor Androg. " })
eq(D.get(1), "You are on a road. To the west rises Tor Androg.", "lines joined, blanks folded")
listing(1, { "Night has fallen on the road." })
eq(D.get(1), "Night has fallen on the road.", "the latest seen is kept")

elro.current = 2
X.listeners.descs("long", "A shiny sword.")
D.prompt()
eq(D.get(2), "", "a long text with no room listing (an object looked at): not kept")

elro.cmd_descs("off")
listing(2, { "A square." })
eq(D.get(2), "", "mapdesc off: nothing kept")
elro.cmd_descs("on")
listing(2, { "A square." })
eq(D.get(2), "A square.", "on again: kept")

elro.offmap = true
X.listeners.descs("short", "Somewhere")
X.listeners.descs("long", "Off the map.")
D.prompt()
eq(D.get(2), "A square.", "off the map: the last room keeps its own")

-- export: a header and one line per room
local path = os.tmpname()
local p, n, kept = D.export(path)
eq(n, 2, "export counts the rooms") ; eq(kept, 2, "...and those with a description")
local fh = io.open(path) ; local s = fh:read("*a") ; fh:close() ; os.remove(path)
eq(s:match("\n1\ttown\t1\t0\t0\troom 1\teast=2\tNight has fallen on the road%.\n") ~= nil, true, "export line: id, area, place, name, exits, text")

elro.current = 1
elro.cmd_descs("clear")
eq(D.get(1), "", "mapdesc clear forgets the room's text")

print(string.format("test_descs: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
