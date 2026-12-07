-- 'nanny gmcp': read the toggle list, send a toggle for each GMCP package that is off
local HERE = (arg and arg[0] or ""):match("^(.*[/\\])tests[/\\]") or "./"
NannyBasics = {}
local N = NannyBasics
local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then fails = fails + 1 ; print("FAIL " .. what .. "  got " .. tostring(got) .. " want " .. tostring(want)) end
end

local sent, said, trig = {}, {}, nil
function send(s) sent[#sent + 1] = s end
function deleteLine() end
function tempRegexTrigger(_, f) trig = f ; return 1 end
function tempTimer() return 2 end
function killTrigger() end
function killTimer() end
local function say(s) said[#said + 1] = s end
dofile(HERE .. "gmcpon.lua")

local LIST = {
  " Built in:",
  "  abrief             off      hide the autosave message",
  "  gmcp               on       gmcp data, for a client that asks for it",
  "  map                on       map tags, for a client that draws one",
  "*Press return for more or q to end. >",
  "  shout              off      echo your own shouts back to you",
  " Gmcp ('toggle gmcp <name>'):",
  "  vitals             off  your hit and spell points, for a status bar",
  "  foe                on   who you fight, their shape and health, for a client",
  "  room               off  where you are, for a client that draws a map",
  "  discord            off  show Discord that you play NannyMUD",
  "  discordname        off  let Discord show this character",
  " Prophets ('toggle prophets <name>'):",
  "  gmcp               off  send your prophet state to your client, over GMCP",
  " 'help <name>' tells more about any of them; 'help gmcp' about the gmcp ones.",
  " 'toggle table' shows the most used ones in a short table.",
}
local function feed(lines) for _, l in ipairs(lines) do line = l ; trig() end end

N.st = { guild = "Simyarin" }
gmcp = {}
N.gmcp_cmd("", say)
eq(sent[1], "toggle", "asks for the list")
feed(LIST)
eq(sent[2], "", "a return through the pager")
local rest = table.concat(sent, "|", 3)
eq(rest, "toggle gmcp vitals|toggle gmcp room|toggle prophets gmcp|toggle simyarin gmcp",
  "each package that is off; not shout, foe, or discord; the guild tried as it has no section")
eq(N.gmcpOn, nil, "done: the trigger is gone")

-- a guild package already coming: no guess, which would flip it off
sent, said = {}, {}
gmcp = { Guild = { Simyarin = { confidence = "total" } } }
N.gmcp_cmd("", say)
feed(LIST)
eq(table.concat(sent, "|", 3), "toggle gmcp vitals|toggle gmcp room|toggle prophets gmcp", "guild data already here: not toggled")

-- only the superguild's package: the guild is still tried
N.SUPERGUILDS = { Ones = true }
sent = {}
gmcp = { Guild = { Ones = { name = "Tengu" } } }
N.gmcp_cmd("", say)
feed(LIST)
eq(sent[#sent], "toggle simyarin gmcp", "The Ones' package does not count as the guild's")

-- a guild section in the list says it itself
sent = {}
gmcp = {}
N.gmcp_cmd("", say)
feed({ " Simyarin ('toggle simyarin <name>'):", "  gmcp               on   your guild state", " 'toggle table' shows" })
eq(#sent, 1, "the guild's own section says it is on: nothing sent")
eq(said[#said], "every GMCP package the game offers you is on already.", "...and says so")

print(string.format("test_gmcpon: %d check(s), %d failure(s)", checks, fails))
os.exit(fails == 0 and 0 or 1)
