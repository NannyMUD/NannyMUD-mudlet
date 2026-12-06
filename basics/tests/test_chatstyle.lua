-- The chat's discord look: the real nannybasics.lua against fake widgets and consoles.
--   luajit basics/tests/test_chatstyle.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
gmcp = {}
NannyBasics, MudletBorders = {}, {}
local HOME = os.getenv("TEMP") or os.getenv("TMPDIR") or "."
os.remove(HOME .. "/nanny_chatstyle.txt")
os.remove(HOME .. "/nanny_chatsplit.txt")
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return HOME end
function calcFontSize() return 8, 15 end
function getMousePosition() return nil end
yajl = { to_string = function() return "{...}" end }
function tempTimer() return 1 end
function killTimer() end

-- what each console shows, as text, with a mark where a line named you
local out = {}
function echo(w, s) out[w] = (out[w] or "") .. s end
function clearWindow(w) out[w] = "" end
function setBgColor(w, r) if r == 64 then out[w] = (out[w] or "") .. "{named}" end end

local function widget(o)
  local w = { o = o, name = o and o.name, shown = true }
  setmetatable(w, { __index = function() return function() end end })
  function w:echo(s) self.text = s end
  function w:move(x, y) self.x, self.y = x, y end
  function w:resize(a, b) self.w, self.h = a, b end
  function w:show() self.shown = true end
  function w:hide() self.shown = false end
  function w:get_width() return 600 end
  function w:get_height() return 300 end
  function w:setColor(r, g, b) self.bg = { r, g, b } end
  return w
end
Geyser = setmetatable({ Container = { new = function(_, o) return widget(o) end },
  Label = { new = function(_, o) return widget(o) end },
  HBox = { new = function(_, o) return widget(o) end },
  MiniConsole = { new = function(_, o) return widget(o) end },
  Gauge = { new = function(_, o) local g = widget(o) ; g.front, g.back, g.text = widget({}), widget({}), widget({}) ; return g end } },
  { __index = function() return any end })

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "nannybasics.lua")
local N = NannyBasics

local fails, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fails = fails + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end
local function has(s, part, what) eq(type(s) == "string" and s:find(part, 1, true) ~= nil, true, what) end
local function count(s, part) local n, i = 0, 1 ; while true do local a, b = s:find(part, i, true) ; if not a then return n end ; n, i = n + 1, b + 1 end end

N.st = { name = "Hero" }
eq(N.chatStyle, "classic", "classic from the start")

-- a line taken apart
local p = N.chat_parts("tell", "Bob", "Bob tells you: are you around?")
eq(p.name .. "|" .. p.verb .. "|" .. p.body, "Bob|tells you|are you around?", "an incoming tell")
p = N.chat_parts("tell", "Hero", "You tell Bob: omw")
eq(p.name .. "|" .. p.verb .. "|" .. tostring(p.me), "Hero|tell Bob|true", "your own tell, under your name")
p = N.chat_parts("say", "Hero", "You say: hello")
eq(p.verb .. "|" .. p.body, "say|hello", "your own say")
p = N.chat_parts("adventurers", "Alda", "[Adv] Alda: grats Hero!")
eq(p.tag .. "|" .. p.name .. "|" .. p.verb .. "|" .. p.body, "[Adv]|Alda||grats Hero!", "a club line")
p = N.chat_parts("adventurers", "", "[Adv] Alda smiles happily.")
eq(tostring(p.emote) .. "|" .. p.name .. "|" .. p.body, "true|Adv|Alda smiles happily.", "an emote on a line, under the line's name")

p = N.chat_parts("club_nd", "", "[ND] The pub of the hour is: Wimpy's Burgers")
eq(p.name .. "|" .. p.body .. "|" .. tostring(p.emote), "ND|The pub of the hour is: Wimpy's Burgers|false",
  "an announcement with a colon stays whole, under the line's name")
p = N.chat_parts("club_combat", "", "[=|-COMBAT-|=] The Spirit whispers: Double points today.")
eq(p.name .. "|" .. p.verb .. "|" .. p.body, "The Spirit|whispers|Double points today.", "a nameless speaker with a verb")

-- switched to discord
N.chat_style("discord")
eq(N.chatStyle, "discord", "'nanny chat style discord' switches")
local fh = io.open(HOME .. "/nanny_chatstyle.txt", "r")
eq(fh and fh:read("*l"), "discord", "...and is kept")
if fh then fh:close() end
local all = N.tabs.All
eq(all.con.x, N.SIDE_W, "the messages start right of the channel list")
eq(all.con.bg and all.con.bg[1], N.DISCORD_BG[1], "...on discord's grey")

N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: are you around?" })
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: need help at the bridge" })
N.channel({ channel = "tell", talker = "Hero", text = "You tell Bob: omw" })
N.channel({ channel = "adventurers", talker = "Alda", text = "[Adv] Alda: grats on the level, Hero!" })
local s = out[all.con.name]
eq(count(s, "Bob"), 2, "two messages in a row from Bob: one header (and Bob in your reply's verb)")
has(s, "● Bob tells you  #tell", "...the header names the channel under All")
has(s, "  are you around?\n  need help at the bridge\n", "...both lines under it")
has(s, "Hero (you) tell Bob", "your own line under your name")
has(s, "{named}▌ grats on the level, Hero!", "a line naming you is marked")
has(s, "● Alda  [Adv]", "a club line's header shows its tag")
N.channel({ channel = "club_nd", talker = "", text = "[ND] The pub of the hour is: Wimpy's Burgers" })
N.channel({ channel = "club_nd", talker = "", text = "[ND] The pig of the hour is: Hero" })
s = out[all.con.name]
has(s, "● ND  ", "a line's announcement: the line's name, its tag not repeated")
eq(count(s, "● ND"), 1, "...two in a row under one header")
eq(N.tabs.club_nd.label.text:find("club_", 1, true), nil, "the list leaves out 'club_'")
eq(N.tabs.tell.con.x, N.SIDE_W, "a new channel's messages beside the list too")
local tell = out[N.tabs.tell.con.name]
eq(tell:find("#tell", 1, true), nil, "a channel's own tab does not repeat its name")

-- the list: a row each, the unread counted
eq(N.tabs.tell.label.x, 6, "the tab is a row in the channel list")
eq(N.tabs.tell.label.y > N.tabs.All.label.y, true, "...below All")
has(N.tabs.tell.label.text, "#</span>&nbsp;tell", "...as # name")
has(N.tabs.tell.label.text, "&nbsp;3&nbsp;", "...with its unread count")
N.select("tell")
eq(N.tabs.tell.label.text:find("&nbsp;3&nbsp;", 1, true), nil, "selected: the count is gone")

-- a while later the same speaker gets a new header
local hist = N.tabs.tell.hist
N.channel({ channel = "tell", talker = "Hero", text = "You tell Bob: still there?" })
hist[#hist][5] = hist[#hist - 1][5] + N.GROUP_GAP + 1
N.chat_style("discord")
eq(count(out[N.tabs.tell.con.name], "Hero (you)"), 2, "after a pause the same speaker starts a new group")

-- back to classic: the tab bar again, a line per message
N.chat_style("classic")
eq(all.con.y, N.TAB_H, "classic: messages below the tab bar")
eq(all.con.bg and all.con.bg[1], 0, "...on black")
has(out[all.con.name], "Bob tells you: are you around?", "...each line whole, as before")
eq(out[all.con.name]:find("●", 1, true), nil, "...without headers")

os.remove(HOME .. "/nanny_chatstyle.txt")
print(string.format("%d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
