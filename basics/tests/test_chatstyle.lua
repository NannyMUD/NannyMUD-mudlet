-- The chat pane: the real nannybasics.lua against fake widgets and consoles.
--   luajit basics/tests/test_chatstyle.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
gmcp = {}
NannyBasics, MudletBorders = {}, {}
local HOME = os.getenv("TEMP") or os.getenv("TMPDIR") or "."
os.remove(HOME .. "/nanny_chatsplit.txt")
function getMainWindowSize() return 2560, 1143 end
function getMudletHomeDir() return HOME end
function calcFontSize() return 8, 15 end
function getMousePosition() return nil end
yajl = { to_string = function() return "{...}" end }
function tempTimer() return 1 end
function killTimer() end
local sent = {}
function send(s) sent[#sent + 1] = s end
os.remove(HOME .. "/nanny_chatcmd.txt")
os.remove(HOME .. "/nanny_chatfold.txt")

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
  function w:enableCommandLine() self.input = true end
  function w:disableCommandLine() self.input = false end
  function w:setCmdAction(f) self.action = f end
  function w:setAction(f) self.action = f end
  return w
end
-- fonts as Mudlet takes them: a family that is not installed is refused with nil, err
local INSTALLED = { ["JetBrains Mono"] = true, ["Segoe UI"] = true, ["Bitstream Vera Sans Mono"] = true }
local fontOf = {}
function setFont(w, f)
  if not INSTALLED[f] then return nil, "no such font" end
  fontOf[w] = f ; return true
end
function getFont() return "Bitstream Vera Sans Mono" end
function getAvailableFonts() local l = {} ; for f in pairs(INSTALLED) do l[#l + 1] = f end ; return l end
cmdline = ""
function getCmdLine() return cmdline end
function printCmdLine(_, s) cmdline = s end
function clearCmdLine() cmdline = "" end
Geyser = setmetatable({ Container = { new = function(_, o) return widget(o) end },
  CommandLine = { new = function(_, o) return widget(o) end },
  Label = { new = function(_, o) return widget(o) end },
  HBox = { new = function(_, o) return widget(o) end },
  MiniConsole = { new = function(_, o) return widget(o) end },
  Gauge = { new = function(_, o) local g = widget(o) ; g.front, g.back, g.text = widget({}), widget({}), widget({}) ; return g end } },
  { __index = function() return any end })

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "border.lua")
dofile(HERE .. "chatcmds.lua")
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

local all = N.tabs.All
eq(all.con.x, N.SIDE_W, "the messages start right of the channel list")
eq(all.con.bg and all.con.bg[1], N.DISCORD_BG[1], "...on discord's grey")

N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: are you around?" })
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: need help at the bridge" })
eq(N.current, "All", "a tell to you opens its conversation without switching to it")
N.channel({ channel = "tell", talker = "Hero", text = "You tell Bob: omw" })
eq(N.current, "@Bob", "your own tell brings the conversation to the front")
N.select("All")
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
local bob = N.tabs["@Bob"]
eq(N.tabs.tell, nil, "tells go to a conversation, not one tab for all tells")
eq(bob and bob.con.x, N.SIDE_W, "a new channel's messages beside the list too")
local tell = out[bob.con.name]
eq(tell:find("#tell", 1, true), nil, "a channel's own tab does not repeat its name")
has(tell, "Hero (you) tell Bob", "your tell is in the conversation with Bob")

-- under All nothing is counted unread: it is all in sight
eq(N.current, "All", "All is selected")
eq(bob.label.text:find("&nbsp;3&nbsp;", 1, true), nil, "...no count on Bob's tab")

-- the list: a row each, the conversations under their heading
eq(bob.label.x, 6, "the tab is a row in the channel list")
eq(bob.label.y > N.tabs.club_nd.label.y, true, "...the conversation below the channels")
eq(N.dmHead.y > N.tabs.club_nd.label.y and N.dmHead.y < bob.label.y, true, "...under DIRECT MESSAGES")
has(bob.label.text, "@</span>&nbsp;Bob", "...as @ name")
N.select("club_nd")
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: hello?" })
has(bob.label.text, "&nbsp;1&nbsp;", "another tab selected: the unread are counted")
N.select("@Bob")
eq(bob.label.text:find("&nbsp;1&nbsp;", 1, true), nil, "selected: the count is gone")
N.select("All") ; N.select("@Bob")
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: seen it?" })
eq(N.tabs.All.unread, false, "a message in the tab you are reading is not unread under All")
N.channel({ channel = "say", talker = "Hero", text = "You say: check me" })
eq(N.tabs.say.unread or false, false, "your own say is not unread in its tab")
eq(N.tabs.All.unread, false, "...nor under All")

-- the box under a conversation tells Bob and nobody else
local box = N.inputLine
local function type_in(s) box.action(s) end
eq(box.shown, true, "a conversation selected: the input box shows")
has(N.inputHint.text, "Message @Bob", "...with who it goes to while empty")
eq(box.y > bob.con.h - 1, true, "...below the messages")
eq(box.x, N.SIDE_W + 12, "...floating, inset from the edges")
has(tell, "told to Bob and nobody else", "...the conversation says so")
type_in("  on my way  ")
eq(sent[#sent], "tell bob on my way", "...and tells Bob what you type")
type_in("")
eq(#sent, 1, "...an empty line sends nothing")
N.select("All")
eq(box.shown, false, "All has no input box")
eq(N.tabs.All.con.h, 300, "...and its messages fill the pane")
local nd = N.tabs.club_nd
N.select("club_nd")
type_in("cheers")
eq(sent[#sent], "ND cheers", "a line's tab sends with its tag's word")
has(N.inputHint.text, "Message #nd", "...its hint names it")
-- a draft stays with its tab
cmdline = "half a thought"
N.select("@Bob")
eq(cmdline, "", "switching tabs: the box is emptied, never sent on to the next tab")
N.select("club_nd")
eq(cmdline, "half a thought", "...and the draft comes back with its own tab")
N.channel({ channel = "club_combat", talker = "", text = "[=|-COMBAT-|=] The Spirit whispers: Double points today." })
N.select("club_combat")
eq(box.shown, false, "a tag that is no word gives no input box")
N.chat_cmd_set("club_combat", "combat")
eq(box.shown, true, "...until 'nanny chat cmd' gives it one")
type_in("gg")
eq(sent[#sent], "combat gg", "...which it sends with")
N.select("club_nd")
N.chat_cmd_set("club_nd", "off")
eq(box.shown, false, "'off' takes the box away")
N.chat_cmd_set("club_nd", nil)
eq(box.shown, true, "...and without it the tag's word is back")
N.chat_cmd_set("club_combat", nil)
-- a command learned from use: typed in the main line, your words came back on the line
N.chat_sent("combat good fight all")
N.channel({ channel = "club_combat", talker = "Hero", text = "[=|-COMBAT-|=] Hero: good fight all" })
eq(N.chatCmd.club_combat, "combat", "your words back on the line: its command learned")
eq(N.tabs.club_combat.cmd, "combat", "...and the box sends with it")
N.chat_sent("ctalk hello")
N.channel({ channel = "club_combat", talker = "Hero", text = "[=|-COMBAT-|=] Hero: hello" })
eq(N.chatCmd.club_combat, "combat", "...a command once known is kept")
N.chat_sent("dtalk unrelated")
N.channel({ channel = "club_diners", talker = "Hero", text = "[Diners] Hero: something else" })
eq(N.chatCmd.club_diners, nil, "...words that do not match teach nothing")
N.chat_cmd_set("club_combat", nil)
-- a tab in its own pane has the console's own line
N.chat_split("club_nd")
eq(nd.con.input, true, "its own pane: the console's own input line")
nd.con.action("from the pane")
eq(sent[#sent], "ND from the pane", "...which sends the same")
N.chat_join("club_nd")
eq(nd.con.input, false, "back in the chat pane: the box again")
N.select("@Bob")
N.channel({ channel = "tell", talker = "Hero", text = "You reply to alda: sure" })
eq(N.tabs["@Alda"] ~= nil, true, "a reply goes to the conversation with who you replied to")

-- a tell through a line goes to the conversation and is answered through the line
N.channel({ channel = "knitters", talker = "", text = "[Knitters] Cara tells you: hej på dig" })
local tob = N.tabs["@Cara"]
eq(tob ~= nil, true, "a tell through a line opens the conversation")
eq(N.tabs.knitters, nil, "...and not the line's tab")
has(out[tob.con.name], "● Cara tells you  [Knitters]", "...under who told you, with the line's tag")
eq(tob.cmd, "tell cara", "...answered with a plain tell while the line's command is not known")
N.chat_cmd_set("knitters", "exp")
N.channel({ channel = "knitters", talker = "", text = "[Knitters] Cara tells you: again" })
eq(tob.cmd, "expto cara", "...through the line once its command is set")
local n0 = #sent
N.select("@Cara")
type_in("hej själv")
eq(sent[#sent], "expto cara hej själv", "...the input sends it so")
has(out[tob.con.name], "Hero (you) tell Cara", "...and what you told shows, which the game does not send")
eq(tob.cmd, "expto cara", "...without losing the way")
N.channel({ channel = "tell", talker = "Cara", text = "Cara tells you: plain now" })
eq(tob.cmd, "tell cara", "a plain tell answers with tell again")
eq(#sent, n0 + 1, "one send per line typed")

-- the commands the lines talk with, from the list
N.channel({ channel = "explorers", talker = "Alda", text = "[Explorers] Alda: anyone near the bridge?" })
eq(N.tabs.explorers.cmd, "Ex", "a listed line's tab sends with its command, not its tag")
N.channel({ channel = "explorers", talker = "", text = "[Explorers] Cara tells you: over here" })
eq(tob.cmd, "Exto cara", "...and a tell through it is answered through it")
-- your own line on a line that names nobody
N.channel({ channel = "club_combat", talker = "", text = "[=|-COMBAT-|=] Hero: testing" })
has(out[N.tabs.club_combat.con.name], "Hero (you)", "your line, the game naming nobody: under your name")
eq(out[N.tabs.club_combat.con.name]:find("{named}", 1, true), nil, "...not marked as naming you")

-- closed until the next tell
N.dm_close("@Alda")
eq(N.tabs["@Alda"].closed, true, "a conversation can be closed")
eq(N.tabs["@Alda"].label.shown, false, "...and leaves the list")
N.channel({ channel = "tell", talker = "Alda", text = "Alda tells you: ping" })
eq(N.tabs["@Alda"].closed, nil, "...and opens again with the next tell")
N.select("@Bob")

-- the channels folded away: All and the conversations stay
os.remove(HOME .. "/nanny_chatfold.txt")
N.select("All")
N.chat_fold(true)
eq(N.tabs.club_nd.label.shown, false, "folded: a channel leaves the list")
eq(N.tabs.All.label.shown and bob.label.shown, true, "...All and the conversations stay")
has(N.chanHead.text, "▸ CHANNELS (", "...the heading says how many are folded")
N.select("@Bob")
N.channel({ channel = "club_nd", talker = "", text = "[ND] news" })
eq(N.tabs.club_nd.label.shown, true, "...a channel with an unseen message comes out")
N.select("club_nd") ; N.select("@Bob")
eq(N.tabs.club_nd.label.shown, false, "...and goes back once read and left")
N.chat_fold(false)
eq(N.tabs.club_nd.label.shown, true, "unfolded: back in the list")
os.remove(HOME .. "/nanny_chatfold.txt")

-- the messages in a monospace font: the first one installed, a refused one skipped
eq(fontOf[bob.con.name], "JetBrains Mono", "discord: the first installed monospace font, Cascadia refused")
eq(N.font_find("jetbrains mono"), "JetBrains Mono", "a font found in any case")
local _, near = N.font_find("jetbrains sans")
eq(near and near[1], "JetBrains Mono", "...and a wrong name names close ones")

-- a while later the same speaker gets a new header
local hist = bob.hist
N.channel({ channel = "tell", talker = "Hero", text = "You tell Bob: still there?" })
hist[#hist][5] = hist[#hist - 1][5] + N.GROUP_GAP + 1
N.chat_redraw()
eq(count(out[bob.con.name], "Hero (you)"), 2, "after a pause the same speaker starts a new group")
has(out[bob.con.name], "told to Bob and nobody else", "printed again, the conversation still says what its line does")
eq(rawget(N, "tabBar"), nil, "no tab bar: the channel list is the only look")

-- an update into a session an older version started: the pane's box is kept, and what that
-- version lacked is made on the reload
local oldBar = widget({ name = "NannyChatTabs" })
N.tabBar, N.sideBar, N.dmHead, N.chanHead, N.inputLine = oldBar, nil, nil, nil, nil
dofile(HERE .. "nannybasics.lua")
eq(N.sideBar ~= nil and N.dmHead ~= nil and N.chanHead ~= nil and N.inputLine ~= nil, true,
  "after an update from an older version: the channel list, its headings and the box are made")
eq(oldBar.shown, false, "...the old tab bar is hidden")
eq(N.tabs["@Bob"] ~= nil, true, "...the tabs are kept")
N.channel({ channel = "tell", talker = "Dana", text = "Dana tells you: still there?" })
eq(N.tabs["@Dana"] ~= nil and N.tabs["@Dana"].label.shown, true, "...and a new tell gets its row in the list")

print(string.format("%d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
