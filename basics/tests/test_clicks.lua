-- Clickable exits and monsters, and the room banner, against a fake console and fake widgets.
--   luajit basics/tests/test_clicks.lua
local HERE = (arg and arg[0] or ""):match("^(.-)tests[/\\][^/\\]*$") or "basics/"

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

-- a fake console: the current line, and every link made on it as "start+len:command"
local buf, sel, links = {}, nil, {}
local function push(s) buf = { s } ; line = s ; links = {} end
getLineNumber = function() return 0 end
moveCursor = function() return true end
selectSection = function(a, n) sel = { a, n } return true end
deselect = function() sel = nil end
resetFormat = function() end
setFgColor, setBgColor, setBold = function() end, function() end, function() end
getFgColor = function() return 192, 192, 192 end
replace = function(s) buf[1] = buf[1]:sub(1, sel[1]) .. s .. buf[1]:sub(sel[1] + sel[2] + 1) end
deleteLine = function() end
setLink = function(c) links[#links + 1] = sel[1] .. "+" .. sel[2] .. ":" .. c end
setPopup = function(_, cs) links[#links + 1] = sel[1] .. "+" .. sel[2] .. ":" .. cs[1] .. "|" .. #cs end
getMudletHomeDir = function() return os.getenv("TEMP") or "." end
cecho = function() end

-- fake widgets: each remembers what was done to it
local made = {}
local function widget(o)
  local w = { o = o, shown = false }
  function w:setStyleSheet(s) self.css = s end
  function w:echo(s) self.text = s end
  function w:move(x, y) self.x, self.y = x, y end
  function w:resize(a, b) self.w, self.h = a, b end
  function w:show() self.shown = true end
  function w:hide() self.shown = false end
  function w:setClickCallback(f) self.click = f end
  function w:setToolTip(t) self.tip = t end
  function w:setCursor() end
  made[o.name] = w
  return w
end
Geyser = { Container = { new = function(_, o) return widget(o) end },
           Label = { new = function(_, o) return widget(o) end } }
local slotted
local cleared
MudletBorders = { slot = function(id, spec) slotted = { id = id, spec = spec } end, park = function() end,
  slots = { ["nanny:banner"] = {}, ["nanny:chat"] = {} }, where = function(id) return id == "nanny:chat" and "c2" or "top" end,
  edge_of = function(c) return c == "top" and "top" or "right" end, clear_width = function(e) cleared = e end }
local handlers = {}
registerAnonymousEventHandler = function(ev, f) handlers[ev] = f return 1 end
killAnonymousEventHandler = function() end
tempTimer = nil
local sent = {}
send = function(c) sent[#sent + 1] = c end

NannyXml, NannyBasics = nil, {}
dofile(HERE .. "xmlcore.lua")
dofile(HERE .. "clicks.lua")
dofile(HERE .. "banner.lua")
local K, B = NannyBasics.clicks, NannyBasics.banner
K.on, B.on = true, true

-- exits: each way a link, found in order so "north" is not taken from "northeast"
push("<exit>  There are three obvious exits: northeast, north and meta-down.</exit>")
NannyXml.strip()
eq(buf[1], "  There are three obvious exits: northeast, north and meta-down.", "the exits line is cut")
eq(links[1], "33+9:send(\"northeast\")", "northeast is a link")
eq(links[2], "44+5:send(\"north\")", "...north after it, not inside northeast")
eq(links[3], "54+9:send(\"meta-down\")", "...and the last, after 'and'")
eq(#links, 3, "three links, nothing else")
push("<exit>  There is one obvious exit: up.</exit>")
NannyXml.strip()
eq(links[1], "29+2:send(\"up\")", "one exit, the full stop left out")
push("<exit>  There are no obvious exits.</exit>")
NannyXml.strip()
eq(#links, 0, "no exits, no links")

-- monsters: the name is a menu, look first
push("<monster>A large grey wolf.</monster>")
NannyXml.strip()
eq(links[1], "0+17:send(\"look at wolf\")|2", "a monster: look and kill on its name")
K.menus.monster = { "consider", "bash $ hard" }
push("<monster>A rat.</monster>")
NannyXml.strip()
eq(links[1], "0+5:send(\"consider rat\")|2", "a menu of your own: the target at the end without $")
eq(K.fill("bash $ hard", "rat"), "bash rat hard", "...or where the $ is")
K.menus.monster = nil
eq(K.monster_id("Gruk the troll (angry)."), "troll", "the id is the last word, brackets dropped")
push("Ålfen säger: <monster>Ölbryggaren</monster> är här.")
NannyXml.strip()
eq(links[1], "13+11:send(\"look at Ölbryggaren\")|2", "...counted in columns after å and ö")

-- switched off: nothing
K.on = false
push("<monster>A rat.</monster>")
NannyXml.strip()
eq(#links, 0, "clicks off: no links")
K.on = true

-- the banner: built on the first room, slotted at the top, exits sorted, unknown ones gold
gmcp = { Room = { Info = { num = 5, name = "A clearing", area = "darkwood", environment = "forest",
  terrain = { "forest", "road", "holy" }, exits = { south = 4, north = 0, up = 9 } } } }
handlers["gmcp.Room.Info"]()
eq(slotted and slotted.id, "nanny:banner", "the banner takes a slot")
eq(slotted.spec.cell, "top", "...at the top")
eq(cleared, "top", "alone on the top edge, an old dragged height is dropped")
slotted.spec.cb(0, 0, 800, 48)
eq(made.NBB_title.text:find("DARKWOOD", 1, true) ~= nil, true, "the area, in capitals")
eq(made.NBB_title.text:find("A clearing", 1, true) ~= nil, true, "...and the room")
eq(made.NBB_exit1.text, "N", "exits in compass order: N first")
eq(made.NBB_exit2.text, "S", "...then S")
eq(made.NBB_exit3.text, "Up", "...then Up")
eq(made.NBB_exit1.css:find("e8b840", 1, true) ~= nil, true, "an exit to a room the map lacks is gold")
eq(made.NBB_exit2.css:find("e8b840", 1, true) == nil, true, "...a known one is not")
made.NBB_exit2.click()
eq(sent[#sent], "south", "clicking an exit walks there")
eq(made.NBB_chip1.text, "✨", "a chip only for what the colour cannot show")
eq(made.NBB_chip1.tip, "holy", "...with the word on hover")
eq(made.NBB_chip2, nil, "no chip for forest or road")
eq(made.NBB_bg.css:find("#e1d7f5", 1, true) ~= nil, true, "holy ground edges the strip in the mapper's holy colour")
eq(made.NBB_bg.css:find("#0f3d1e", 1, true) ~= nil, true, "the forest background")

-- a smaller room: the extra buttons and chips go away
gmcp.Room.Info = { num = 6, name = "A cave", area = "darkwood", environment = "cave", terrain = { "cave" },
  exits = { out = 5 } }
slotted = nil
handlers["gmcp.Room.Info"]()
eq(slotted, nil, "a new room of the same height leaves the panes' layout alone")
eq(made.NBB_exit1.text, "out", "...and redraws the banner by itself: a word exit keeps its word")
slotted = { id = "nanny:banner", spec = { cb = function(...) B.fit(select(3, ...)) end } }
eq(made.NBB_exit2.shown, false, "the buttons left over are hidden")
eq(made.NBB_chip1.shown, false, "...and the chips")
eq(made.NBB_bg.css:find("#16161b", 1, true) ~= nil, true, "the cave background")
eq(B.height(), 72, "one height: room for the rose")

-- an update from a version with pictures: their layers are hidden and let go
local oldPic = { hide = function(self) self.hidden = true end }
B.pic = oldPic
dofile(HERE .. "banner.lua")
eq(oldPic.hidden and B.pic == nil, true, "after an update: an old picture layer is hidden and let go")

-- with the mapper: the room's number, exits into other areas, notes and monsters seen
local area = { [40] = 1, [41] = 1, [42] = 2 }
roomExists = function(id) return area[id] ~= nil end
getRoomArea = function(id) return area[id] end
getRoomAreaName = function(a) return a == 2 and "Darkwood" or "World" end
getRoomName = function(id) return "Room " .. id end
elro = { note_lines = function(id) return id == 40 and { "orc guard", "2 swords" } or {} end,
         mobs = { on = function() return true end, rows = function(id) return id == 40 and { { "An orc", 3, 4 } } or {} end,
                  describe = function(r) return r[1] .. " " .. r[2] .. "/" .. r[3] end } }
gmcp.Room.Info = { num = 40, name = "A gate", area = "world", environment = "outdoors", terrain = { "outdoors" },
  exits = { north = 42, south = 41 } }
handlers["gmcp.Room.Info"]()
slotted.spec.cb(0, 0, 1000, 72)
eq(made.NBB_title.text:find("A gate", 1, true) ~= nil and made.NBB_title.text:find("40", 1, true) ~= nil, true,
   "the room's number beside its name")
eq(made.NBB_rosenorth.text, "N", "on the tall strip the compass exits are a rose")
eq(made.NBB_rosenorth.css:find("8caaff", 1, true) ~= nil, true, "...one into another area in the map's blue")
eq(made.NBB_rosenorth.tip:find("Darkwood", 1, true) ~= nil, true, "...naming the area on hover")
eq(made.NBB_rosewest.text, "", "...a place with no exit left empty")
eq(made.NBB_cap1.text, "N → Darkwood", "...and a caption beside it names the area")
eq(made.NBB_cap2.shown, false, "...one caption per exit into another area")
made.NBB_cap1.click()
eq(sent[#sent], "north", "...which walks there when clicked")
eq(made.NBB_exit1.shown, false, "...and no compass exit left in the row")
slotted.spec.cb(0, 0, 1000, 48)
eq(made.NBB_rosenorth.shown, false, "the low strip has no room for the rose")
eq(made.NBB_exit1.text, "N → Darkwood", "...and the row names the area")
eq(made.NBB_exit1.css:find("8caaff", 1, true) ~= nil, true, "...in the map's blue")
eq(made.NBB_exit2.text, "S", "...one inside the area does not")
eq(made.NBB_chip1.text, "📝", "a chip for the room's notes")
eq(made.NBB_chip1.tip, "orc guard<br>2 swords", "...listing them on hover")
eq(made.NBB_chip2.tip:find("An orc 3/4", 1, true) ~= nil, true, "a chip for the monsters seen")
-- a marked room, and the parts left out one by one
elro.mark_names = function(id) return id == 40 and { "gate" } or {} end
handlers["gmcp.Room.Info"]()
slotted.spec.cb(0, 0, 1000, 48)
eq(made.NBB_chip1.text, "📍", "a chip for the room's mark")
eq(made.NBB_chip1.tip:find("gate", 1, true) ~= nil, true, "...naming it on hover")
B.set_part("marks", false)
eq(made.NBB_chip1.text, "📝", "marks off: the notes come first")
B.set_part("notes", false)
eq(made.NBB_chip1.tip:find("An orc", 1, true) ~= nil and made.NBB_chip2.shown == false, true, "notes off: only the monsters")
B.set_part("mobs", false)
eq(made.NBB_chip1.shown, false, "monsters off too: no chips")
B.set_part("marks", true) ; B.set_part("notes", true) ; B.set_part("mobs", true)
B.parts.fullnotes = true
B.set_part("marks", false)
eq(made.NBB_chip1.text:find("orc guard · 2 swords", 1, true) ~= nil, true, "notes in full: the text beside the icon")
B.parts.fullnotes = nil
B.set_part("marks", true)
-- a hidden way the mapper noted out of here: a dashed button that walks it; right-click keeps or forgets
local noted = { from = 40, to = 41, cmds = { "climb up", "jump" } }
local took
elro.hidden_from = function(id) return id == 40 and { noted } or {} end
elro.hid_take = function(verb, e) took = verb .. ":" .. tostring(e == noted) end
local popped
MudletBorders.popup = function(items) popped = items end
handlers["gmcp.Room.Info"]()
slotted.spec.cb(0, 0, 1000, 48)
local mb
for i = 1, 4 do if made["NBB_exit" .. i] and made["NBB_exit" .. i].text == "→ Room 41?" then mb = made["NBB_exit" .. i] end end
eq(mb ~= nil, true, "a noted route is a button naming where it leads, marked with a ?")
eq(mb and mb.css:find("dashed", 1, true) ~= nil, true, "...with a dashed border")
mb.click()
eq(sent[#sent - 1] .. "|" .. sent[#sent], "climb up|jump", "...a click walks it")
mb.click({ button = "RightButton" })
eq(popped and #popped, 3, "...a right-click offers keep, forget, and forget for good")
popped[3][2]()
eq(took, "block:true", "...which blocks it in the mapper")
popped[1][2]()
eq(took, "keep:true", "...and keep hands that way to the mapper")
handlers["elroHiddenChanged"](nil, 40)
elro.hidden_from = function() return {} end
handlers["elroHiddenChanged"](nil, 40)
mb = nil
for i = 1, 4 do if made["NBB_exit" .. i] and made["NBB_exit" .. i].shown and made["NBB_exit" .. i].text == "→ Room 41?" then mb = true end end
eq(mb, nil, "the mapper's change redraws the room without it")
-- the same way, seen where it came out: a button naming where it came from; any click offers to keep it
local came = { from = 41, to = 40, cmds = { "enter mirror", "west", "enter mirror" } }
elro.hidden_to = function(id) return id == 40 and came or nil end
handlers["elroHiddenChanged"](nil, 41, 40)
mb = nil
for i = 1, 4 do if made["NBB_exit" .. i] and made["NBB_exit" .. i].shown and made["NBB_exit" .. i].text == "← Room 41?" then mb = made["NBB_exit" .. i] end end
eq(mb ~= nil, true, "a way that came out here names the room it came from")
local ns = #sent
popped = nil
mb.click()
eq(#sent, ns, "...a click walks nothing")
eq(popped and #popped, 3, "...and offers keep, forget and forget for good")
popped[1][2]()
eq(took, "keep:false", "...keeping the way that came here")
MudletBorders.popup = nil
elro, roomExists, getRoomArea, getRoomAreaName, getRoomName = nil, nil, nil, nil, nil

-- the edge: the mapper's colours, healing first
eq(B.edge_of({ "holy", "heal" }), "#ff5f8c", "a healing place edges in the mapper's pink")
eq(B.edge_of({ "shop" }), "#96f53c", "...a shop in its lime")
eq(B.edge_of({ "forest" }), nil, "...plain ground has no edge")
elro = { terrain = { heal = { col = { 1, 2, 3 } } } }
eq(B.edge_of({ "heal" }), "#010203", "...and the loaded mapper's own table wins")
elro = nil

print(string.format("test_clicks: %d check(s), %d failure(s)", checks, fail))
os.exit(fail == 0 and 0 or 1)
