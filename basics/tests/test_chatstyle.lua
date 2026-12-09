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
  ScrollBox = { new = function(_, o) return widget(o) end },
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

-- under All a channel's messages are in sight; a conversation waits until opened
eq(N.current, "All", "All is selected")
eq(N.tabs.club_nd.unread or false, false, "...no count on a channel")
eq(bob.unread or false, false, "...nor on Bob's tab, read when your tell opened it")
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: still there?" })
has(bob.label.text, "&nbsp;1&nbsp;", "a new tell under All: a count on Bob's tab")
eq(bob.unread, true, "...but Bob's tell is unread until his tab is opened")

-- the list: a row each, the conversations under their heading
eq(bob.label.x, 6, "the tab is a row in the channel list")
eq(bob.label.y > N.tabs.club_nd.label.y, true, "...the conversation below the channels")
eq(N.dmHead.y > N.tabs.club_nd.label.y and N.dmHead.y < bob.label.y, true, "...under DIRECT MESSAGES")
has(bob.label.text, "@</span>&nbsp;Bob", "...as @ name")
N.select("club_nd")
N.channel({ channel = "tell", talker = "Bob", text = "Bob tells you: hello?" })
has(bob.label.text, "&nbsp;2&nbsp;", "another tab selected: the unread are counted")
N.select("@Bob")
eq(bob.label.text:find("&nbsp;2&nbsp;", 1, true), nil, "selected: the count is gone")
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
-- a tab in its own pane has a box of its own under its messages
nd.inputOn, nd.con.input = true, true
N.chat_split("club_nd")
eq(nd.con.input, false, "its own pane: the console's own line of an older version is gone")
N.split_fit(nd, 500, 200)
eq(nd.inBox ~= nil and nd.inBox.line.shown, true, "...a box of its own instead")
eq(nd.con.h, 200 - N.INPUT_H, "...under the messages, not over them")
has(nd.inBox.hint.text, "Message #nd ", "...saying where it sends")
nd.inBox.line.action("from the pane")
eq(sent[#sent], "ND from the pane", "...which sends the same")
N.chat_join("club_nd")
eq(nd.inBox.line.shown, false, "back in the chat pane: its own box hidden, the pane's box again")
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

-- 'reply' on the main line: the game answers "Ok.", so it shows under whoever told you last
N.channel({ channel = "tell", talker = "Dora", text = "Dora tells you: where is it?" })
N.chat_sent("reply in the east")
local dora = N.tabs["@Dora"]
has(out[dora.con.name], "Hero (you) tell Dora", "a reply shows in the conversation with who told you last")
has(out[dora.con.name], "in the east", "...with what you said")
N.channel({ channel = "tell", talker = "Hero", text = "You reply to Dora: in the east" })
eq(select(2, out[dora.con.name]:gsub("in the east", "")), 1, "...and once, should the game echo it too")
N.replyTo = nil
for _, m in ipairs(dora.hist) do m[5] = m[5] + 60 end
N.chat_sent("reply after a reload")
has(out[dora.con.name], "after a reload", "after a reload, the newest tell to you in the conversations kept")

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

-- the html look: a label over each console, drawn from the tab's kept messages
os.remove(HOME .. "/nanny_chathtml.txt")
N.webOn = nil
getLabelSizeHint = false              -- a Mudlet that cannot measure a label, until said otherwise
dofile(HERE .. "chatweb.lua")
eq(N.webOn, true, "html is on from the start")
local dana = N.tabs["@Dana"]
eq(dana.web ~= nil and dana.web.shown, true, "...each tab has its label")
N.cmd("chat html off")
eq(dana.web.shown, false, "'off' hides the labels")
N.webOn = nil
dofile(HERE .. "chatweb.lua")
eq(N.webOn, false, "...and stays off after a restart")
N.cmd("chat html on")
eq(dana.web.shown, true, "'on' brings them back")
N.select("@Dana")
out[dana.web.name] = ""
N.channel({ channel = "tell", talker = "Dana", text = "Dana tells you: a <b>bold</b> claim & more" })
local html = out[dana.web.name]
has(html, "a &lt;b&gt;bold&lt;/b&gt; claim &amp; more", "the message is escaped, not read as html")
has(html, "told to Dana and nobody else", "the conversation's intro is at the top")
eq(count(html, "<b style="), 1, "two tells in a row from Dana: one header")
out[dana.web.name] = ""
N.web_wheel(dana, { angleDeltaY = 120 })
has(out[dana.web.name], "newer; the wheel brings them back", "the wheel up steps back and says so")
eq(dana.webOff, 1, "...no further back than the oldest message")
N.web_wheel(dana, { angleDeltaY = -120 })
eq(dana.webOff, 0, "the wheel down comes back to the newest")
local f = io.open(HOME .. "/nanny_chathtml.txt") ; eq(f and f:read("*l"), "on", "the choice is kept") ; if f then f:close() end
-- more than fits: only the newest are drawn, or Qt would cut them off at the bottom
N.select("All")
for i = 1, 40 do N.channel({ channel = "say", talker = "Cara", text = "Cara says: line " .. i }) end
local all = N.tabs.All
local oldBox, oldWeb = widget({ name = "box" }), all.web
all.webBox = oldBox
N.web_ensure(all)
eq(all.webBox == nil and oldBox.shown == false and all.web ~= oldWeb, true,
  "a label an earlier build put in a scroll box: box hidden, a new label without")
-- measured: Qt's size hint, here 20 px a block, 300 px of room
local lastHtml = {}
local echo0 = echo
function echo(w, s) lastHtml[w] = s ; echo0(w, s) end
function getLabelSizeHint(w)
  -- the measuring label: 8 px a letter, 16 a line
  if w == "NChatMeasure" then return #((lastHtml[w] or ""):gsub("<[^>]+>", "")) * 8, 16 end
  local _, n = (lastHtml[w] or ""):gsub("<div", "") ; return 600, n * 20
end
out[all.web.name] = ""
N.web_render(all)
local _, blocks = lastHtml[all.web.name]:gsub("<div", "")
eq(blocks, 15, "measured: as many blocks as fit in 300 px, no more")
has(lastHtml[all.web.name], "line 40<", "...the newest among them")
eq(lastHtml[all.web.name]:find("line 26<", 1, true), nil, "...the older left out")
-- selecting by hand: 20 px a block from the bottom of 300, so line 40 starts at 282, 39 at 262
local clip0
function setClipboardText(s) clip0 = s end
-- letters 8 px wide from x 25 (padding and indent)
local SELS = "#34416a; color: #ffffff;'>"
N.web_click(all, { button = "LeftButton", x = 25, y = 285 })
N.web_drag(all, { x = 57, y = 285 })
has(lastHtml[all.web.name], SELS .. "line</span> 40<", "a drag along a line marks the letters passed")
N.web_release(all, {})
eq(clip0, "line", "...and the release copies them")
N.web_click(all, { button = "LeftButton", x = 65, y = 285 })
N.web_drag(all, { x = 41, y = 265 })
has(lastHtml[all.web.name], "li<span style='background-color: " .. SELS .. "ne 39</span>", "a drag up into the message above marks from that letter on")
has(lastHtml[all.web.name], SELS .. "line </span>40", "...and the start of the one below")
eq(lastHtml[all.web.name]:find(SELS .. "line 38", 1, true), nil, "...and no further")
N.web_release(all, {})
has(clip0, "Cara says: ne 39\n", "across messages: a line each, with who said it")
has(clip0, "Cara says: line ", "...the last one cut where the drag ended")
clip0 = nil
N.web_click(all, { button = "LeftButton", x = 30, y = 285 })
N.web_release(all, {})
eq(lastHtml[all.web.name]:find(SELS, 1, true), nil, "a click without a drag clears the mark")
eq(clip0, nil, "...and copies nothing")
-- a long message broken into lines of its own, each a letter-exact line
local lines = N.web_wrap("aaaa bbbb cccc", false, 80)
eq(#lines == 2 and lines[1][2] == 9 and lines[2][1] == 11, true, "words wrap at spaces to fit: 'aaaa bbbb' then 'cccc'")
lines = N.web_wrap("abcdefghijklmnop", false, 40)
eq(lines[1][2], 5, "a word wider than a line is cut where it fills one")
getLabelSizeHint = false
echo = echo0
eq(N.web_links("see https://nannymud.se/x?a=1&amp;b=2."),
  "see <a href='https://nannymud.se/x?a=1&amp;b=2' style='color: #00a8fc;'>https://nannymud.se/x?a=1&amp;b=2</a>.",
  "a web address is a link, the full stop after it left out")
N.web_pause(all, true)
eq(all.web.shown, false, "console view: the html steps aside for text to be selected")
N.select("@Dana")
eq(all.webPaused, nil, "another tab: All back to html")
N.select("All")
eq(all.web.shown and all.webPaused, nil, "...shown again when its tab is clicked")
-- where Mudlet cannot measure: a guess
out[all.web.name] = ""
N.web_render(all)
has(out[all.web.name], "line 40", "no box: the newest message is drawn")
eq(out[all.web.name]:find("line 1<", 1, true), nil, "...the oldest left out, as they would not fit")
has(out[all.web.name], "<b style=", "...and the first drawn has its header")
local clip
function setClipboardText(s) clip = s end
N.web_copy(all, false)
has(clip, "[" .. os.date("%H:%M"):sub(1, 2), "a right-click copies: each line with its time")
has(clip, "Cara says: line 40", "...who said it and what")
N.cmd("chat html off")
eq(dana.web.shown, false, "html off: the label is hidden, the console shows")

-- filters: a message's own menu, a channel's, and the list
os.remove(HOME .. "/nanny_chatfilter.txt")
N.chatRules = nil
local pops = {}
function echoPopup(w, s, cmds, hints) out[w] = (out[w] or "") .. s ; pops[#pops + 1] = { w = w, s = s, cmds = cmds, hints = hints } end
dofile(HERE .. "chatfilter.lua")
N.select("All")
eq(N.chat_parts("party", "", "Experience points divided.").notice, true, "a line nobody says is a notice")
eq(N.chat_parts("party", "Bob", "Bob says: hi").notice, nil, "...one someone says is not")
N.channel({ channel = "party", talker = "", text = "Experience points divided." })
N.channel({ channel = "party", talker = "", text = "Finn is now a member of the party and will receive 12 shares of the experience." })
local function pop_of(s) for i = #pops, 1, -1 do if pops[i].s:find(s, 1, true) then return pops[i] end end end
local pop = pop_of("will receive")
eq(pop.hints[1]:find("right-click", 1, true) ~= nil, true, "a message's words carry a menu, said on hover")
eq(pop.hints[2], "Copy this message", "...a click copies it")
eq(#pop.cmds, 6, "...a notice also offers to hide every notice on its channel")
pop_of("Experience points").cmds[2]()   -- hide this message in All
eq(out[all.con.name]:find("Experience points divided", 1, true), nil, "hidden in All: gone from All at once")
has(out[N.tabs.party.con.name], "Experience points divided", "...still in its own tab")
N.select("club_nd")
N.channel({ channel = "party", talker = "", text = "Experience points divided." })
eq(out[all.con.name]:find("Experience points divided", 1, true), nil, "...and the next one too")
eq(all.unread or false, false, "...not counted unread")
local said = ""
function cecho(s) said = said .. s end
N.cmd("chat filter")
has(said, "1. 'Experience points divided.' on #party, in All", "'nanny chat filter' lists it")
N.cmd("chat filter del 1")
eq(#N.chatRules, 0, "'del 1' takes it away")
N.channel({ channel = "party", talker = "", text = "Finn is now a member of the party and will receive 7 shares of the experience." })
pop.cmds[4]()               -- hide in both, numbers aside
eq(out[N.tabs.party.con.name]:find("will receive", 1, true), nil, "hidden in both: numbers do not matter")
local menu = N.filter_tab_items("party")
eq(menu[1][1], "Leave out of All", "a channel's row offers to leave it out of All")
menu[1][2]()
N.channel({ channel = "party", talker = "Bob", text = "Bob says: wait for me" })
eq(out[all.con.name]:find("wait for me", 1, true), nil, "...left out, its messages stay out of All")
has(out[N.tabs.party.con.name], "wait for me", "...and show in its own tab")
eq(N.filter_tab_items("party")[1][1], "Show in All", "...the row then offers it back")
N.cmd("chat all party on")
N.channel({ channel = "party", talker = "Bob", text = "Bob says: back" })
has(out[all.con.name], "back", "'nanny chat all party on' brings it back")
echoPopup = nil

-- the profiler: wraps, times, lists
dofile(HERE .. "profile.lua")
said = ""
N.cmd("profile on")
N.channel({ channel = "party", talker = "Bob", text = "Bob says: timed" })
N.cmd("profile")
has(said, "channel ", "'nanny profile' lists what was timed")
has(said, "total ms", "...with its times")
N.cmd("profile off")

-- Alt+Enter on the main line: to the chat tab selected
N.select("@Bob")
has(N.input_hint(N.tabs["@Bob"]), "Alt+Enter on the main line", "the box's hint tells of Alt+Enter")
cmdline = "see you at the bridge"
local nSent = #sent
N.chat_from_main()
eq(sent[#sent], "tell bob see you at the bridge", "Alt+Enter: the main line's text told to Bob")
eq(cmdline, "", "...and the main line cleared")
N.chat_from_main()
eq(#sent, nSent + 1, "nothing typed: nothing sent")
N.select("All")
said = ""
cmdline = "hello"
N.chat_from_main()
eq(#sent, nSent + 1, "All selected: nothing sent")
has(said, "select a channel", "...and a word on why")
cmdline = ""

-- 'nanny update' from 0.10: its tabs, nameless, with rows in the old bar, are made again
local old = { hist = {}, label = widget({ name = "NChatTab_oldline" }), con = widget({ name = "NChatCon_oldline" }) }
N.tabs.oldline = old
N.tabOrder[#N.tabOrder + 1] = "oldline"
N.select("oldline")
dofile(HERE .. "nannybasics.lua")
eq(N.tabs.oldline, nil, "after an update from 0.10: its tab let go")
eq(old.label.shown or old.con.shown, false, "...its row and console hidden")
local inOrder = false
for _, k in ipairs(N.tabOrder) do if k == "oldline" then inOrder = true end end
eq(inOrder, false, "...and out of the order")
eq(N.current, "All", "...All selected in its place")
N.channel({ channel = "oldline", talker = "Bob", text = "[OL] Bob: after the update" })
eq(N.tabs.oldline and N.tabs.oldline.name, "oldline", "its next message makes it anew")

print(string.format("%d checks, %d failed", checks, fails))
os.exit(fails == 0 and 0 or 1)
