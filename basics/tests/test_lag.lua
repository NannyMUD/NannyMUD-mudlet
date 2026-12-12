-- 'nanny lag': each move timed from its command to its Room.Info, a speedwalk's one by one
local HERE = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fails = fails + 1
    print(string.format("FAIL %-50s got %s want %s", what, tostring(got), tostring(want)))
  end
end

local clock, printed, handlers = 1000, {}, {}
function getEpoch() return clock / 1000 end
function cecho(s) printed[#printed + 1] = s end
function registerAnonymousEventHandler(ev, fn) handlers[ev] = fn ; return ev end
function killAnonymousEventHandler(ev) handlers[ev] = nil end
NannyBasics = {}
dofile(HERE .. "../profile.lua")
local N = NannyBasics
local said
local function say(s) said = s end

local function send(cmd) handlers.sysDataSendRequest("sysDataSendRequest", cmd) end
local function room(cmd) gmcp = { Room = { Info = { cmd = cmd } } } ; handlers["gmcp.Room.Info"]() end
local function last() return printed[#printed] and printed[#printed]:match("%[(.-)%]") end

N.lag_cmd("", say)
eq(said:match("^no moves timed") ~= nil, true, "nothing timed before it is on")
N.lag_cmd("on", say)
eq(handlers.sysDataSendRequest ~= nil, true, "it listens to what is sent")
send("n") ; clock = clock + 85 ; room("north")
eq(last(), "n: 85 ms", "a move and its room")
send("look") ; send("e") ; clock = clock + 40 ; room("east")
eq(last(), "e: 40 ms", "a look before it is not the move")
-- a speedwalk: four sent at once, the rooms one after another
send("north") ; send("north") ; send("east") ; send("south")
for _, c in ipairs({ "north", "north", "east", "south" }) do clock = clock + 100 ; room(c) end
eq(last(), "south: 400 ms", "the last of a speedwalk counts from its own send")
eq(#N.lagSent, 0, "every command answered")
send("say hi") ; clock = clock + 20000 ; send("w") ; clock = clock + 30 ; room("west")
eq(last(), "w: 30 ms", "a command long unanswered is forgotten")
N.lag_cmd("", say)
eq(said:match("^7 moves") ~= nil, true, "the summary counts the moves")
eq(said:match("slowest 400 ms %(south%)") ~= nil, true, "and names the slowest")
N.lag_cmd("off", say)
eq(handlers.sysDataSendRequest, nil, "off stops listening")
print(string.format("%d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
