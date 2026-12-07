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
os.remove(getMudletHomeDir() .. "/nanny_banner_images.txt")
dofile(HERE .. "xmlcore.lua")
dofile(HERE .. "clicks.lua")
dofile(HERE .. "banner.lua")
local K, B = NannyBasics.clicks, NannyBasics.banner
eq(B.images, false, "the banner's pictures are off until asked for")
K.on, B.on, B.images = true, true, true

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
eq(made.NBB_chip1.text, "✨", "a chip only for what the picture cannot show")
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
eq(B.height(), 72, "one height, with pictures or without: room for the rose")

-- pictures: the best fit by name, yours before the package's
local dirs = { [getMudletHomeDir() .. "/NannyBasics/banner"] = { "forest+snow.png", "town.png", "cave.png", "forest.png" },
               [getMudletHomeDir() .. "/nanny_banner"] = { "cave.png" } }
lfs = { dir = function(d)
  local l, i = dirs[d], 0
  if not l then error("no such folder") end
  return function() i = i + 1 return l[i] end
end }
B.scan()
eq(B.art.cave.path:find("nanny_banner", 1, true) ~= nil, true, "your own picture replaces the package's")
local function pick(t) local set, key = B.scene(t) local n, _, ex = B.pick(set, key) return tostring(n) .. (ex and "!" or "") end
eq(pick({ "forest", "snow" }), "forest+snow!", "an exact fit")
eq(pick({ "snow", "forest", "road", "heal" }), "forest+snow!", "road and heal do not change the picture")
eq(pick({ "forest", "snow", "river" }), "forest+snow", "the largest part that has a picture")
eq(pick({ "jungle", "snow" }), "forest+snow", "a word falls back to its group")
eq(pick({ "forest", "jungle" }), "forest", "...but its own word first")
eq(pick({ "urban", "square" }), "town", "urban and square are town")
B.art.road, B.used.road = { words = { "road" }, vars = { { path = "x" } }, path = "x" }, true
eq(pick({ "town", "road" }), "town", "a road picture loses to the place it runs through")
eq(pick({ "urban", "road" }), "town", "...even to a group word")
eq(pick({ "road", "outdoors" }), "road!","...and shows where nothing else has a picture")
eq(pick({ "track" }), "road", "a track is a road while it has no picture of its own")
B.art.road, B.used.road = nil, nil
eq(pick({ "desert" }), "nil", "no picture for it: the colour")
eq(select(2, B.scene({ "water", "forest" }, "By the Old Brook")), "forest+river", "plain water by a brook is a river")
eq(select(2, B.scene({ "water" }, "A quiet pond")), "lake", "...by a pond a lake")
eq(select(2, B.scene({ "water", "waterside", "outdoors" }, "the coast")), "beach+waterside", "...on the coast a beach")
eq(select(2, B.scene({ "indoors", "shop" })), "indoors", "shop is a chip while no picture is named for it")
B.art["indoors+shop"], B.used.shop = { words = { "indoors", "shop" }, vars = { { path = "x" } }, path = "x" }, true
eq(pick({ "indoors", "shop" }), "indoors+shop!", "...and decides once one is")
B.art["indoors+shop"], B.used.shop = nil, nil
eq(select(2, B.scene({ "water" }, "Open water")), "water", "...and stays water without a telling name")
eq(select(2, B.scene({ "indoors" }, "The River Inn")), "indoors", "a name alone makes no water")
eq(select(2, B.scene({ "indoors", "heal" }, "The River Inn")), "indoors+tavern", "a healing inn is a tavern")
eq(select(2, B.scene({ "indoors", "heal" }, "The bakery")), "bakery+indoors", "...a healing bakery a bakery")
eq(select(2, B.scene({ "indoors", "shop" }, "The village smithy")), "indoors+smithy", "an indoor smithy, shop or not")
eq(select(2, B.scene({ "forest" }, "The old forge")), "forest", "...but only indoors")
eq(select(2, B.scene({ "indoors", "holy" }, "The temple of Tymora")), "indoors+temple", "a temple, holy or not")
eq(select(2, B.scene({ "indoors", "unholy" }, "A dark temple")), "indoors", "...but an unholy one keeps the unholy picture")
eq(pick({ "indoors", "heal" }), "nil", "...and one with no picture for it falls back as before")
eq(select(2, B.scene({ "water", "lake" }, "The brook")), "lake+water", "the terrain's own kind of water wins")
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png", "default.png" }
B.scan()
eq(pick({ "desert" }), "default", "...or default.png, when there is one")
eq(pick({ "forest", "snow" }), "forest+snow!", "...which never beats a fit")
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png" }
B.scan()
gmcp.Room.Info = { num = 7, name = "A white wood", area = "darkwood", environment = "forest",
  terrain = { "forest", "snow", "holy" }, exits = {} }
B.art["forest+snow"].vars[1].meta = { w = 400, h = 72, tint = "#204060" }
handlers["gmcp.Room.Info"]()
eq(made.NBB_pic.css:find("forest+snow.png", 1, true) ~= nil, true, "the picture is shown")
eq(made.NBB_pic.shown, true, "...once")
eq(made.NBB_bg.css:find("#246d35", 1, true) ~= nil, true, "the strip behind it in the forest's colour")
eq(made.NBB_bg.css:find("#e1d7f5", 1, true) ~= nil, true, "...still edged for holy ground")
eq(made.NBB_shade.shown, true, "a shade behind the title on a picture")
slotted.spec.cb(0, 0, 1000, 72)
eq(made.NBB_pic.x .. "," .. made.NBB_pic.w, "360,400", "a narrow picture right of the middle, its own width")
eq(made.NBB_bg.css:find("stop:0.560 #246d35", 1, true) ~= nil, true, "...the colour brightest where it is")
B.art["forest+snow"].vars[1].meta.w = 1400
slotted.spec.cb(0, 0, 1000, 72)
eq(made.NBB_pic.x .. "," .. made.NBB_pic.w, "0,1000", "a wide one across the strip")
-- several of one kind: the room's number picks one
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png", "forest+snow_2.png", "forest+snow.png" }
B.scan()
eq(#B.art["forest+snow"].vars, 2, "forest+snow_2 is a second forest+snow, not a picture of its own")
eq(B.art["forest+snow"].path:find("nanny_banner/forest+snow.png", 1, true) ~= nil, true, "...the plain name first")
B.art["forest+snow"].vars[1].meta = { w = 400, h = 72, tint = "#204060" }
B.art["forest+snow"].vars[2].meta = { w = 400, h = 72, tint = "#600000" }
gmcp.Room.Info.num = 8
handlers["gmcp.Room.Info"]()
eq(made.NBB_pic.css:find("forest+snow.png", 1, true) ~= nil, true, "room 8 gets the first")
gmcp.Room.Info.num = 9
handlers["gmcp.Room.Info"]()
eq(made.NBB_pic.css:find("forest+snow_2.png", 1, true) ~= nil, true, "...room 9 the second")
gmcp.Room.Info.environment = "elsewhere"
handlers["gmcp.Room.Info"]()
eq(made.NBB_bg.css:find("#254a6e", 1, true) ~= nil, true, "...an environment without a colour: the kind's first picture's")
gmcp.Room.Info.environment = "forest"
gmcp.Room.Info.num = 7
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png" }
B.scan()
local m = B.meta({ path = HERE .. "art/tiles/forest.png" })
eq(m.h == 72 and m.w > 100 and m.tint ~= nil, true, "a real picture's size and tint read from the PNG")

-- an update mid-session: the older copy's strip lacks the newer layers, which are made and drawn under the title
B.pic, B.dip, B.shade = nil, nil, nil
made.NBB_title.raised = nil
function made.NBB_title:raise() self.raised = true end
handlers["gmcp.Room.Info"]()
eq(B.pic ~= nil and B.dip ~= nil and B.shade ~= nil, true, "an older strip gets the layers it lacks")
eq(made.NBB_title.raised, true, "...and the title is raised above them")

-- what was seen: a room counts once, misses listed first by rooms
B.seen = {}
B.note("desert", 1) ; B.note("desert", 2) ; B.note("desert", 1) ; B.note("forest+snow", 3)
eq(B.seen.desert.n, 2, "two rooms, however often walked")
local rows = B.seen_list(true)
eq(#rows == 1 and rows[1].key, "desert", "misses only: the one without a picture")
B.cmd("wrong")
eq(B.seen["forest+holy+snow"] == nil and B.seen["forest+snow"].wrong, 1, "'wrong' notes the room's own kind of place")

-- 'images off': the colour only, the rose kept
B.cmd("images off")
slotted.spec.cb(0, 0, 1000, B.height())
eq(made.NBB_pic.shown, false, "images off: no picture")
eq(made.NBB_rosenorth.shown, true, "...the rose still there")
B.cmd("images on")
eq(made.NBB_pic.shown, true, "images on: the picture again")

-- a room's own picture comes before any by kind of place
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png", "room-7.png" }
B.scan()
eq(B.art["room-7"], nil, "room-7.png is not a kind of place")
gmcp.Room.Info = { num = 7, name = "A white wood", area = "darkwood", environment = "forest",
  terrain = { "forest", "snow" }, exits = {} }
handlers["gmcp.Room.Info"]()
eq(made.NBB_pic.css:find("room-7.png", 1, true) ~= nil, true, "room 7 shows its own picture")
gmcp.Room.Info.num = 8
handlers["gmcp.Room.Info"]()
eq(made.NBB_pic.css:find("forest+snow", 1, true) ~= nil, true, "...room 8 the kind's")
dirs[getMudletHomeDir() .. "/nanny_banner"] = { "cave.png" }
B.scan()

-- a terrain without a picture: the name decides
gmcp.Room.Info = { num = 30, name = "The east wood, on a rope bridge", area = "world", environment = "outdoors",
  terrain = { "bridge", "outdoors" }, exits = {} }
handlers["gmcp.Room.Info"]()
eq(B.room.pic, "forest", "no picture for bridge: 'wood' in the name gives forest")
gmcp.Room.Info.name = "A rope bridge"
handlers["gmcp.Room.Info"]()
eq(B.room.pic, nil, "...and nothing when the name tells nothing")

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
