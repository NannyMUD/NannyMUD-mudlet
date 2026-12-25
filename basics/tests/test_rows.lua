-- the window's height sent as 'stty rows', only at an ordinary prompt that has waited
local HERE = (arg and arg[0] or ""):match("^(.*[/\\])tests[/\\]") or "./"
NannyBasics = {}
local N = NannyBasics
local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then fails = fails + 1 ; print("FAIL " .. what .. "  got " .. tostring(got) .. " want " .. tostring(want)) end
end

local HOME = os.tmpname()
os.remove(HOME)
local OPT = HOME .. "/nanny_rows.txt"
local store                                 -- the choice's file, kept in memory
local real_open = io.open
io.open = function(p, m)
  if p ~= OPT then return real_open(p, m) end
  if m == "w" then return { write = function(_, s) store = s end, close = function() end } end
  return store and { read = function() return store end, close = function() end } or nil
end
function getMudletHomeDir() return HOME end

local sent, said, handlers, trigs, timers, nextId = {}, {}, {}, {}, {}, 0
local rows, scroll, last, promptFn, gone = 50, 100, 100, nil, 0
local function id() nextId = nextId + 1 ; return nextId end
function cecho(s) said[#said + 1] = s end
function getRowCount() return rows end
function getScroll() return scroll end
function getLastLineNumber() return last end
function deleteLine() gone = gone + 1 end
function registerAnonymousEventHandler(e, f) handlers[e] = f ; return id() end
function killAnonymousEventHandler() end
function tempPromptTrigger(f) promptFn = f ; return id() end
function tempRegexTrigger(_, f) local i = id() ; trigs[i] = f ; return i end
function killTrigger(i) trigs[i] = nil end
function tempTimer(_, f) local i = id() ; timers[i] = f ; return i end
function killTimer(i) timers[i] = nil end
function send(s) sent[#sent + 1] = s ; handlers.sysDataSendRequest(nil, s) end

local function prompt(s) line = s ; promptFn() end
local function wait() local t = timers ; timers = {} ; for _, f in pairs(t) do f() end end
local function take() local s = table.concat(sent, "|") ; sent = {} ; return s end
local function answer() local n = 0 ; for _, f in pairs(trigs) do n = n + 1 ; f() end return n end

dofile(HERE .. "rows.lua")
local R = N.rows

handlers.sysConnectionEvent()
prompt("What is your name: ") ; wait()
prompt("Password: ") ; wait()
eq(take(), "", "nothing into the login questions")
prompt("> ")
eq(take(), "", "not at once")
wait()
eq(take(), "stty rows 50", "sent once the prompt has waited")
eq(answer(), 1, "its Ok. is hidden") ; eq(gone, 1, "...once")
eq(answer(), 0, "a later Ok. is left alone")
prompt("> ") ; wait()
eq(take(), "", "not again for the same height")

rows = 60
handlers.sysWindowResizeEvent(nil, 1, 1, "main") ; wait()
eq(take(), "stty rows 60", "a resize at a waiting prompt sends the new height")
prompt("> ")

send("read note") ; take()
rows = 40
handlers.sysWindowResizeEvent(nil, 1, 1, "main") ; wait()
eq(take(), "", "not while a command is out")
prompt("*Press return for more or q to end. >") ; wait()
eq(take(), "", "not into the pager")
prompt("~> ") ; send("north") ; take() ; wait()
eq(take(), "", "not when something was typed meanwhile")
prompt("~> ") ; wait()
eq(take(), "stty rows 40", "at the next ordinary prompt")

rows, scroll = 25, 50
prompt("> ") ; wait()
eq(take(), "", "not while scrolled back")
scroll = 100
prompt("> ") ; wait()
eq(take(), "stty rows 25", "once back at the bottom")

rows = 3
prompt("> ") ; wait()
eq(take(), "stty rows 10", "never fewer than the least")

handlers.sysConnectionEvent()
rows = 50
for i = 1, 4 do prompt("HP " .. i .. "00 >> ") ; wait() end
eq(take(), "", "a customised prompt is not trusted at first")
prompt("HP 77 >> ") ; wait()
eq(take(), "stty rows 50", "...but is once it is the usual one")
rows = 51
prompt("Subject: ") ; wait()
eq(take(), "", "a question among them is not")

said = {}
send("stty rows 99") ; send("stty rows 98")
eq(#said, 1, "a height set by hand: told once that it is set again")
take()
R.cmd("off")
eq(store, "off", "the choice is saved")
prompt("> ") ; wait()
eq(take(), "", "off: nothing sent")
N.rows = nil
dofile(HERE .. "rows.lua")
eq(N.rows.on, false, "off after a restart")
N.rows.cmd("on")
prompt("> ") ; wait()
eq(take(), "stty rows 51", "on again: sent at the next prompt")
eq(store, "on", "saved")

print(string.format("test_rows: %d check(s), %d failure(s)", checks, fails))
os.exit(fails == 0 and 0 or 1)
