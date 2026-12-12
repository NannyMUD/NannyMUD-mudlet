-- The game's sound cues: hidden, counted, and played from the right set at the right volume.
--   luajit nannysounds/tests/test_nannysounds.lua
local any ; any = setmetatable({}, { __index = function() return any end, __call = function() return any end })
setmetatable(_G, { __index = function(_, k) return function() return any end end })
NannySounds, NannyBasics, NannyXml = {}, {}, {}
function getMudletHomeDir() return os.getenv("TEMP") or "." end
table.save, table.load = nil, nil
-- Mudlet's lfs.dir, from the shell's listing; a folder that is not there lists nothing
local WIN = package.config:sub(1, 1) == "\\"
lfs = { dir = function(d)
  local p = io.popen(WIN and ('dir /b "' .. d:gsub("/", "\\") .. '" 2>nul') or ('ls "' .. d .. '" 2>/dev/null'))
  local names = {}
  for n in p:lines() do names[#names + 1] = n end
  p:close()
  local i = 0
  return function() i = i + 1 ; return names[i] end
end }
local console, deleted, trig = {}, 0, nil
function getLineNumber() return #console - 1 end
function getLines(a, b)
  local t = {}
  for i = a, b do t[#t + 1] = console[i + 1] end
  return t
end
function deleteLine() deleted = deleted + 1 end
local trigs = {}
function tempRegexTrigger(pat, fn)
  trigs[pat] = fn
  if pat:find("SOUND", 1, true) then trig = fn end
  return 1
end
local pending = {}
function tempTimer(_, fn) pending[#pending + 1] = fn ; return #pending end
function killTimer(id) if pending[id] then pending[id] = function() end end end
-- the heartbeat's wait runs out
local function fire()
  local p = pending
  pending = {}
  for _, fn in ipairs(p) do fn() end
end
local clock = 1000
function getEpoch() return clock end
local played = {}
function playSoundFile(t) played[#played + 1] = t end
local out = {}
function cecho(s) out[#out + 1] = s end
function echo(s) out[#out + 1] = s end

local HERE = (debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./") .. "../"
dofile(HERE .. "nannysounds.lua")
local G = NannySounds
G.seen = {}
G.SRC = HERE
G.cfg.on = true
G.cfg.me = nil
G.cfg.ambience = false
local music = {}
function playMusicFile(t) music[#music + 1] = { "play", t } end
function stopMusic(t) music[#music + 1] = { "stop", t } end

local fail, checks = 0, 0
local function eq(got, want, what)
  checks = checks + 1
  if got ~= want then
    fail = fail + 1
    print(string.format("FAIL %-56s got %s want %s", what, tostring(got), tostring(want)))
  end
end

-- recording an MSP line, and hiding it
local function arrive(s) console[#console + 1] = s ; line = s ; trig() end
console[1] = "You slashed the orc in the chest."
arrive("!!SOUND(combat/slash/hit_4* V=50 L=1 P=50 T=sound)")
local e = G.seen["combat/slash/hit_4*"]
eq(e and e.n, 1, "an MSP sound is counted")
eq(e and e.ex[1], "You slashed the orc in the chest.", "with the line before it")
eq(deleted, 1, "the MSP line is hidden")
line = "!!SOUND(broken"
eq(G.msp(line), false, "a line that is not a whole cue is left alone")

-- xml: alone on its line, or after text on the same line
console[#console + 1] = "Bob laughs."
G.xml(' class="nannymud/soul/he_laugh*" kind="feeling" gender="MALE"/', #console)
eq(G.seen["nannymud/soul/he_laugh*"].ex[1], "Bob laughs.", "an xml cue alone takes the line before")
G.xml(' class="nannymud/event/wield*" kind="sound"/', #console, "You wield the sword.")
eq(G.seen["nannymud/event/wield*"].ex[1], "You wield the sword.", "one with text takes its own line")

fire()

-- what each cue sounds like on its own
local function sets(name)
  local _, list = G.pick(name)
  if not list then return "none" end
  local t = {}
  for _, it in ipairs(list) do t[#t + 1] = it[1] .. "@" .. it[2] end
  return table.concat(t, " ")
end
eq(sets("combat/slash/miss*"), "miss@55", "a miss swings")
eq(sets("combat/slash/hit_2*"), "blade_light@58", "a light blade hit")
eq(sets("combat/chop/hit_5*"), "blade_mid@77", "a middling blade hit")
eq(sets("combat/pierce/hit_8*"), "blade_heavy@97", "the top blade hit")
eq(sets("combat/crush/hit_7*"), "blunt_heavy@90", "a heavy blunt hit")
eq(sets("combat/hand-to-hand/hit_1*"), "blunt_light@51", "fists")
eq(sets("combat/bite/hit_8*"), "bite_heavy@97", "a deep bite")
eq(sets("combat/fire/hit_3*"), "fire@64", "fire")
eq(sets("combat/whatever/hit_3*"), "blunt_light@64", "an unknown type sounds blunt")
eq(sets("combat/slash/weapon_break*"), "break@90", "a broken weapon")
eq(sets("nannymud/event/die*"), "die@80", "a death")
eq(sets("nannymud/event/login*"), "door@60", "a login")
eq(sets("nannymud/soul/he_burp*"), "soul_burp@70", "a soul with a sound")
eq(sets("nannymud/soul/he_point*"), "none", "a soul without one")

-- every set the module can name has files
for _, s in ipairs({ "miss", "miss_flurry", "bite", "bite_heavy", "fire", "cold", "electricity", "magic",
                     "acid", "drain", "break", "die", "unwield", "wield", "wear", "remove", "door",
                     "soul_burp" }) do
  eq(#G.set(s) > 0, true, "files for " .. s)
end
for _, fam in ipairs({ "blade", "blunt" }) do
  for _, tier in ipairs({ "light", "mid", "heavy" }) do
    eq(#G.set(fam .. "_" .. tier) > 0, true, "files for " .. fam .. "_" .. tier)
    eq(#G.set(fam .. "_" .. tier .. "_flurry") > 0, true, "files for " .. fam .. "_" .. tier .. "_flurry")
  end
end

-- whose it is
eq(G.who("You slashed the orc."), "mine", "your hit")
eq(G.who("The orc cut your abdomen."), "onme", "a hit on you")
eq(G.who("Warrior slashed Bob's back."), "other", "someone else's")

-- a heartbeat: each combatant's cues sound once, together
G.cfg.volume, G.cfg.others = 100, 50
math.random = function(a, b) if a then return b or a end return 0.5 end
local function folder(i) return played[i] and played[i].name:match("game[/\\]([%w_]+)[/\\]") end
played, G.recent, G.beat = {}, {}, {}
G.play("combat/slash/hit_3*", "You cut the orc.")
G.play("combat/slash/hit_8*", "You sliced the orc mightily.")
G.play("combat/slash/miss*", "You missed the orc.")
G.play("combat/crush/hit_4*", "The orc hit your head.")
G.play("combat/slash/miss*", "Bob missed the orc.")
G.play("combat/slash/miss*", "Bob missed the orc.")
eq(#played, 0, "nothing sounds until the heartbeat is in")
fire()
eq(#played, 3, "one sound for each of you, the orc on you, and Bob")
eq(folder(1), "blade_heavy_flurry", "your two hits are a flurry at the harder one's weight")
eq(played[1].volume, 97, "yours at full volume")
eq(folder(2), "blunt_mid", "the one on you")
eq(folder(3), "miss_flurry", "Bob's two misses")
eq(played[3].volume, 28, "someone else's at the others' share")
played = {}
G.play("combat/slash/hit_5*", "You slashed the orc.")
fire()
eq(folder(1), "blade_mid", "the next heartbeat starts afresh")

-- the room's acoustics, from its terrain
eq(G.space_of({ "cave", "indoors" }), "cave", "a cave inside is a cave")
eq(G.space_of({ "underground" }), "cave", "underground echoes like a cave")
eq(G.space_of({ "urban", "indoors" }), "hall", "indoors is a hall")
eq(G.space_of({ "forest" }, "forest"), "forest", "a forest has its own soft tail")
eq(G.space_of({ "urban", "road" }, "urban"), "street", "a town street slaps back")
eq(G.space_of({ "urban", "shop", "indoors" }), "hall", "a shop in town is a room")
eq(G.space_of({ "mountain", "forest" }), "heights", "a mountain forest echoes off the rock")
eq(G.space_of({ "plain", "road" }), "open", "open ground: the bounce off the ground")
eq(G.space_of({}), "open", "off the map: open ground")
eq(G.space_of(nil), nil, "no terrain sent at all: dry")
eq(G.space_of({}, "indoors"), "hall", "the environment alone will do")
for sp in pairs(G.SPACES) do
  if sp ~= "dry" then eq(#G.set(sp .. "/blade_mid") > 0 and #G.set(sp .. "/miss") > 0, true, "the " .. sp .. " sets are there") end
end
G.room({ terrain = { "cave" }, environment = "cave" })
eq(G.placed("blade_mid"), "cave/blade_mid", "in a cave the cave version plays")
eq(G.placed("nosuchset"), "nosuchset", "a set with no cave version plays dry")
G.cfg.reverb = false
eq(G.placed("blade_mid"), "blade_mid", "echo off plays dry")
G.cfg.reverb = true
played, G.recent = {}, {}
G.play("combat/slash/miss*", "You missed the orc.")
fire()
eq(played[1] and played[1].name:match("game[/\\]cave[/\\]miss[/\\]") ~= nil, true, "a miss in the cave echoes")
G.room({ terrain = { "forest" }, environment = "forest" })
eq(G.placed("blade_mid"), "forest/blade_mid", "out of the cave into the forest")
G.space = nil   -- the sets below are named as they play dry

-- the bag: every file of a set before any again, and never the same twice running
math.random = function(a, b) if a then return b or a end return 0.5 end
G.bags, G.lastfile = {}, {}
local seen, prev, twice = {}, nil, false
for _ = 1, #G.set("miss") * 3 do
  local f = G.next_file("miss")
  if f == prev then twice = true end
  seen[f], prev = true, f
end
local n = 0
for _ in pairs(seen) do n = n + 1 end
eq(n, #G.set("miss"), "every file comes round")
eq(twice, false, "none plays twice in a row")

-- the cap: a burst of other people's fights is cut first
played, G.recent = {}, {}
for _ = 1, 10 do G.emit("miss", 50, "other") end
eq(#played, 3, "others get half the cap")
for _ = 1, 10 do G.emit("miss", 50, "mine") end
eq(#played, 6, "yours fill the rest")
clock = clock + 1
G.emit("miss", 50, "mine")
eq(#played, 7, "and the window moves on")

-- voices: what a foe sounds like, from its name
eq(G.voice_of("the goblin"), "guttural", "a goblin grunts")
eq(G.voice_of("a big grey Wolf"), "beast", "a wolf growls")
eq(G.voice_of("the wolves"), "beast", "a plural still counts")
eq(G.voice_of("the ghost of a sailor"), "spirit", "a ghost wails")
eq(G.voice_of("the old witch"), "female", "a witch")
eq(G.voice_of("a green slime"), "none", "a slime makes no sound")
eq(G.voice_of("the merchant"), "male", "anyone else is a man")
eq(G.voice_of("the pirate captain"), "male", "a word inside another does not count")
for _, v in ipairs({ "male", "female", "guttural", "beast", "spirit" }) do
  for _, k in ipairs({ "effort", "pain", "death" }) do
    eq(#G.set("voice_" .. v .. "_" .. k) > 0, true, "files for voice_" .. v .. "_" .. k)
  end
end

-- your voice, learned from your own emotes only
G.cfg.me, G.cfg.voice = nil, "auto"
G.learn("nannymud/soul/she_smile*", "Bob smiles.")
eq(G.my_voice(), nil, "someone else's emote says nothing of you")
G.learn("nannymud/soul/she_smile*", "You smile happily.")
eq(G.my_voice(), "female", "yours does")
G.cfg.voice = "male"
eq(G.my_voice(), "male", "'voice male' overrides")
G.cfg.voice = "off"
eq(G.my_voice(), nil, "'voice off' silences you")
G.cfg.voice = "auto"

-- a heartbeat's voices, with chance forced
local function voiced()
  local t = {}
  for i = 1, #played do
    local v = played[i].name:match("game[/\\](voice_[%a_]+)[/\\]")
    if v then t[#t + 1] = v end
  end
  return table.concat(t, " ")
end
G.cfg.on = true
G.foe_seen({ name = "the orc", shape = "good" })
eq(G.foe, "the orc", "the foe from GMCP")
math.random = function(a, b) if a then return b or a end return 0 end
played, G.recent, G.spoke = {}, {}, {}
G.play("combat/slash/hit_7*", "You sliced the orc.")
fire()
eq(voiced(), "voice_guttural_pain voice_female_effort", "a hard hit: the orc cries, you grunt")
clock = clock + 1 ; played, G.recent = {}, {}
G.play("combat/slash/hit_7*", "You sliced the orc.")
G.play("combat/crush/hit_8*", "The orc smashed your head.")
fire()
eq(voiced(), "", "both rest a while between two sounds")
clock = clock + 5 ; played, G.recent = {}, {}
G.play("combat/crush/hit_8*", "The orc smashed your head.")
fire()
eq(voiced(), "voice_female_pain voice_guttural_effort", "hit hard: you cry, the orc grunts")
clock = clock + 5 ; played, G.recent = {}, {}
G.play("combat/slash/hit_3*", "Bob cut the orc.")
fire()
eq(voiced(), "", "no voices in someone else's fight")
math.random = function(a, b) if a then return b or a end return 0.99 end
clock = clock + 5 ; played, G.recent = {}, {}
G.play("combat/slash/hit_2*", "You cut the orc.")
fire()
eq(voiced(), "", "most swings are quiet")
G.foe_seen({})
eq(G.foe, nil, "no foe, no foe voice")

-- a death: the dying one's cry
played, G.recent = {}, {}
G.play("nannymud/event/die*", "You killed the big wolf.")
eq(folder(1), "voice_beast_death", "a wolf dies howling")
played, G.recent = {}, {}
G.play("nannymud/event/die*", "You killed the green slime.")
eq(folder(1), "die", "a slime just falls")
played, G.recent = {}, {}
G.cfg.voices = false
G.play("nannymud/event/die*", "You killed the big wolf.")
eq(folder(1), "die", "voices off: the plain sound")
G.cfg.voices = true

-- Mudlet's copies: a copy older than its file, of another size, or of a file gone, is removed
do
  local H = getMudletHomeDir()
  local fs = {
    [H .. "/media/_profile/NannySounds"] = { mode = "directory", list = { "game" } },
    [H .. "/media/_profile/NannySounds/game"] = { mode = "directory", list = { "old.ogg", "same.ogg", "size.ogg", "gone.ogg" } },
    [H .. "/media/_profile/NannySounds/game/old.ogg"] = { mode = "file", size = 10, modification = 100 },
    [H .. "/media/_profile/NannySounds/game/same.ogg"] = { mode = "file", size = 10, modification = 300 },
    [H .. "/media/_profile/NannySounds/game/size.ogg"] = { mode = "file", size = 11, modification = 300 },
    [H .. "/media/_profile/NannySounds/game/gone.ogg"] = { mode = "file", size = 10, modification = 300 },
    [H .. "/NannySounds/game/old.ogg"] = { mode = "file", size = 10, modification = 200 },
    [H .. "/NannySounds/game/same.ogg"] = { mode = "file", size = 10, modification = 200 },
    [H .. "/NannySounds/game/size.ogg"] = { mode = "file", size = 10, modification = 200 },
  }
  local real_lfs, real_remove, removed = lfs, os.remove, {}
  lfs = { attributes = function(p) return fs[p] end,
          dir = function(p) local i, l = 0, fs[p].list ; return function() i = i + 1 ; return l[i] end end }
  os.remove = function(p) removed[#removed + 1] = p:match("[^/]+$") ; return true end
  eq(G.clear_cache(), 3, "three stale copies")
  table.sort(removed)
  eq(table.concat(removed, " "), "gone.ogg old.ogg size.ogg", "the old, the resized and the orphan")
  lfs, os.remove = real_lfs, real_remove
end

-- an update while a bed plays starts it again from the new file
G.cfg.ambience, G.terrain, G.big, G.offmap = true, { "urban" }, false, false
G.playing, music = { nannysounds_town = true }, {}
dofile(HERE .. "nannysounds.lua")
eq(music[1] and music[1][1] == "stop" and music[1][2].tag, "nannysounds_amb", "an update stops the old beds")
eq(music[2] and music[2][1], "play", "and starts them again")
G.cfg.ambience, pending = false, {}
G.amb_update()

-- an update in a running session fills in the settings the new version adds
G.cfg.voices = nil
dofile(HERE .. "nannysounds.lua")
eq(G.cfg.voices, true, "a new setting gets its default after an update")
eq(sets("combat/ice/hit_3*"), "cold@64", "ice sounds cold")

-- ambience: the bed from the terrain
eq(G.amb_of({ "forest", "road" }), "forest", "a road through a forest is the forest")
eq(G.amb_of({ "forest", "waterside" }), "forest", "a forest by the water is still the forest")
eq(G.amb_of({ "river", "forest" }), "water", "a river is the river")
eq(G.amb_of({ "cave", "indoors" }), "cave", "a cave is a cave even indoors")
eq(G.amb_of({ "forest", "indoors" }), "indoors", "a hut in the forest is a room")
eq(G.amb_of({ "indoors" }), "indoors", "a room")
eq(G.amb_of({ "urban", "indoors" }), "indoors", "a room in town is a room")
eq(G.amb_of({ "indoors" }, true), "hall", "a large indoor place is a hall")
eq(G.amb_of({ "holy", "indoors" }, true), "church", "a holy room is a church")
eq(G.amb_of({ "unholy", "indoors" }), "chapel", "an unholy room is a dark chapel")
eq(G.amb_of({ "unholy" }), "unholy", "unholy ground outdoors")
eq(G.amb_of({ "urban", "road", "outdoors" }), "town", "a town street is the town")
eq(G.amb_of({ "square" }), "town", "a square too")
eq(G.amb_of({ "outdoors" }), "plain", "the open air")
eq(G.amb_of({ "hills", "grass" }), "heights", "the hills are windy")
eq(G.amb_of(nil), nil, "no terrain, no bed")
eq(G.amb_of({ "urban", "shop", "indoors" }), "shop", "a shop")
eq(G.amb_of({ "urban", "shop", "indoors" }, true), "shop", "a shop even in a long row of rooms")
eq(G.amb_of({ "urban", "shop" }), "town", "a stall in the street is the street")
for bed in pairs(G.AMB_SPOT) do
  eq(G.amb_file(bed) ~= nil, true, "a file for the bed " .. bed)
  eq(G.amb_file(bed .. "_in") ~= nil, true, "an intro for the bed " .. bed)
  eq(#G.set("amb/spot_" .. G.AMB_SPOT[bed][1]) > 0, true, "spot files for " .. bed)
end
for _, t in pairs(G.AMB_OF) do eq(G.amb_file(t) ~= nil, true, "a file for the bed " .. t) end

G.cfg.ambience, G.cfg.volume, G.cfg.ambvol = true, 100, 40
local function two(t) local a, b = G.amb_of(t) ; return tostring(a) .. "+" .. tostring(b) end
eq(two({ "river", "forest" }), "water+forest", "a river through a forest: both, the river first")
eq(two({ "forest", "waterside" }), "forest+water", "a forest by the water: both, the forest first")
eq(two({ "cave", "river" }), "cave+nil", "a cave stands alone")
eq(two({ "forest", "road", "grass" }), "forest+nil", "open ground goes under nothing")
eq(two({ "urban", "sea" }), "sea+town", "a harbour")

-- a new bed rises from its intro, and its loop takes over as the intro ends
music, played, pending, G.amb, G.ambT, G.playing = {}, {}, {}, nil, nil, {}
G.room({ terrain = { "forest" } })
eq(music[1] and music[1][2].name:match("amb[/\\]([%w_]+)%.ogg$"), "forest_in", "the forest rises first")
eq(music[1] and music[1][2].key, "nannysounds_forest_in", "under a key of its own")
eq(music[1] and music[1][2].loops, nil, "once")
eq(#music, 1, "the loop waits")
G.room({ terrain = { "sea" } })
eq(G.introT.nannysounds_forest, nil, "walking on before it is up: its loop never starts")
local stops = {}
for _, m in ipairs(music) do if m[1] == "stop" then stops[m[2].key] = m[2].fadeaway end end
eq(stops.nannysounds_forest_in, true, "and the rise fades away")
fire()
eq(music[#music][2].name:match("amb[/\\]([%w_]+)%.ogg$"), "sea", "the sea's loop takes over")
eq(music[#music][2].loops, -1, "looping")
G.cfg.ambience = false
G.amb_update()
G.cfg.ambience, pending = true, {}

G.AMB_INTRO = nil
music, played, pending, G.amb, G.ambT, G.playing = {}, {}, {}, nil, nil, {}
G.room({ terrain = { "forest" } })
eq(music[1] and music[1][1], "play", "entering a forest starts its bed")
eq(music[1] and music[1][2].name:match("amb[/\\](%w+)%.ogg$"), "forest", "the forest bed")
eq(music[1] and music[1][2].loops, -1, "looping")
eq(music[1] and music[1][2].volume, 40, "at the ambience share")
G.room({ terrain = { "forest", "road" } })
eq(#music, 1, "another forest room keeps it playing")
fire()
eq(played[1] and played[1].name:match("spot_(%a+)"), "birds", "a bird now and then")
eq(#pending, 1, "and the next one waits")
gmcp = { Nanny = { Time = { nanny = { night = 1 } } } }
G.amb_update()
eq(music[2] and music[2][1], "stop", "night falls: the day bed fades")
eq(music[2] and music[2][2].fadeaway, true, "fades away")
eq(music[#music][1] == "play" and music[#music][2].name:match("amb[/\\]([%w_]+)%.ogg$"), "forest_night", "the night bed")
gmcp = { Nanny = { Time = { nanny = { night = 0, part = "morning" } } } }
G.amb_update()
eq(G.amb, "forest_morning", "morning: the dawn chorus")
gmcp.Nanny.Time.nanny.part = "evening"
G.amb_update()
eq(G.amb, "forest_evening", "evening")
gmcp.Nanny.Time.nanny.part = "noon"
G.amb_update()
eq(G.amb, "forest", "the rest of the day: the day bed")
G.room({ terrain = { "sea" } })
gmcp.Nanny.Time.nanny.part = "morning"
G.amb_update()
eq(G.amb, "sea", "a bed with no morning version keeps its own")
G.room({ terrain = { "forest" } })
gmcp = nil
G.room({ num = 1, terrain = { "urban", "indoors" } })
eq(G.amb, "indoors", "into a house: a room")
G.room({ num = 1, terrain = { "urban", "indoors" } })
G.room({ num = 1, terrain = { "urban", "indoors" } })
eq(G.amb, "indoors", "looking about does not make it larger")
G.room({ num = 2, terrain = { "indoors" } })
G.room({ num = 3, terrain = { "indoors" } })
eq(G.amb, "hall", "three rooms in: a hall")
G.room({ num = 4, terrain = { "road" } })
G.room({ num = 5, terrain = { "indoors" }, exits = { "n", "s", "e", "w" } })
eq(G.amb, "hall", "four ways out: a hall at once")
G.room({ num = 6, terrain = { "indoors" }, exits = { "out" } })
eq(G.amb, "indoors", "a side room off it with one way out is a room")
G.room({ num = 0 })
eq(music[#music][2].name:match("amb[/\\]([%w_]+)%.ogg$"), "uncharted", "off the map")
G.room({ num = 12 })
G.room({ num = -1, terrain = {} })
eq(G.amb, "uncharted", "off the map as the game sends it: -1")
G.room({ num = 0, terrain = { "forest" } })
eq(G.amb, "forest", "off the map with a terrain: the terrain")
music = {}
G.room({ num = 13, terrain = { "river", "forest" } })
local vols = {}
for _, m in ipairs(music) do if m[1] == "play" then vols[m[2].name:match("amb[/\\]([%w_]+)%.ogg$")] = m[2].volume end end
eq(vols.water, 40, "the river at the full share")
eq(vols.forest, 20, "the forest under it at half")
eq(G.amb2, "forest", "the second bed is known")
G.room({ num = 12 })
eq(music[#music][1], "stop", "on the map with no terrain: quiet")
eq(next(G.playing), nil, "nothing left playing")
eq(G.amb, nil, "no bed")

-- a place that heals: its own bed, and the hum over it
music = {}
G.room({ num = 30, terrain = { "urban", "indoors", "heal" } })
vols = {}
for _, m in ipairs(music) do if m[1] == "play" then vols[m[2].name:match("amb[/\\]([%w_]+)%.ogg$")] = m[2].volume end end
eq(G.amb, "indoors", "an inn is still a room")
eq(G.heal, "heal", "and it heals")
eq(vols.heal, 28, "the hum at its share")
eq(G.playing.nannysounds_heal_over, true, "under a key of its own")
G.room({ num = 31, terrain = { "forest", "heal" } })
eq(G.amb, "forest", "a healing spring in the forest is the forest")
eq(G.playing.nannysounds_heal_over, true, "the hum goes on")
G.room({ num = 32, terrain = { "heal" } })
eq(G.amb == nil and G.heal, "heal", "nothing but the healing: the hum alone")
G.room({ num = 33, terrain = { "forest" } })
eq(G.heal, nil, "out of it")
eq(G.playing.nannysounds_heal_over, nil, "the hum fades")
G.room({ num = 12 })
G.cfg.ambience = false
G.room({ terrain = { "forest" } })
eq(G.amb, nil, "ambience off")
pending = {}

-- coins change hands in a shop
-- the trigger whose pattern starts like the line, fired with the sum
local function sale(text, n)
  for pat, fn in pairs(trigs) do
    if pat:find(text:match("^%a+ %a+"), 1, true) then matches = { text, n } ; fn() end
  end
end
played, G.recent, pending = {}, {}, {}
sale("You got 120 coins in total.", "120")
eq(played[1] and played[1].name:match("spot_(%a+)"), "coins", "selling: coins")
eq(#pending, 0, "a small sum: one handful")
sale("It cost you 1500 coins in total.", "1500")
eq(played[2] and played[2].name:match("spot_(%a+)"), "coins", "buying: coins")
fire()
eq(#played, 3, "a large sum: a second handful")
G.cfg.events = false
sale("You got 120 coins in total.", "120")
eq(#played, 3, "events off: quiet")
G.cfg.events = true

-- eating, drinking and magic healing, from the vitals
local function set_of(p) return p and p.name:match("([%w_]+)[/\\]%d+%.ogg$") end
local base = { tox = 0, soak = 10, full = 10, hsat = 0, hp = 50 }
local function vit(ch) local v = {} for k, x in pairs(base) do v[k] = ch[k] or x end ; return v end
local keep = played
played, G.recent, G.lastVitals = {}, {}, nil
G.vitals(vit({ soak = 40 }))
eq(#played, 0, "the first reading only sets where things stand")
G.vitals(vit({ soak = 40, full = 30 }))
eq(set_of(played[1]), "eat", "fuller: eating")
G.vitals(vit({ soak = 60, full = 30 }))
eq(set_of(played[2]), "drink", "wetter: a soft drink")
G.vitals(vit({ soak = 70, full = 30, tox = 20 }))
eq(set_of(played[3]), "drink_alcohol", "drunker too: something strong")
eq(#played, 3, "one drink, not two")
G.vitals(vit({ soak = 70, full = 30, tox = 20, hsat = 15 }))
eq(set_of(played[4]), "heal_magic", "health saturation rises: magic healing")
G.vitals(vit({ soak = 70, full = 30, tox = 20, hsat = 15, hp = 90 }))
eq(#played, 4, "other healing: nothing")
G.vitals(vit({ soak = 50, full = 20, tox = 10, hsat = 5 }))
eq(#played, 4, "wearing off: nothing")
G.cfg.events = false
G.vitals(vit({ full = 90 }))
eq(#played, 4, "events off: quiet")
G.cfg.events, played = true, keep

-- only the profile in front sounds
eq(G.focused, true, "in front until told otherwise")
G.cfg.ambience, G.playing, music, pending = true, {}, {}, {}
G.room({ num = 20, terrain = { "forest" } })
G.focus(false)
eq(next(G.playing), nil, "behind another profile: the beds fade")
sale("You got 120 coins in total.", "120")
G.amb_spot()
eq(#played, 3, "and nothing else sounds")
G.room({ num = 21, terrain = { "sea" } })
eq(next(G.playing), nil, "walking on behind: still quiet")
G.focus(true)
eq(G.playing.nannysounds_sea, true, "in front again: the bed for where you are now")
sale("You got 120 coins in total.", "120")
eq(#played, 4, "and the sounds are back")
G.cfg.ambience, pending = false, {}
G.amb_update()

-- switches
played, G.recent = {}, {}
G.cfg.combat = false
G.play("combat/slash/miss*", "You missed.")
fire()
eq(#played, 0, "combat off")
G.cfg.combat, G.cfg.on = true, false
G.play("combat/slash/miss*", "You missed.")
fire()
eq(#played, 0, "all off")
-- the listing
out = {}
G.list("")
local all = table.concat(out)
eq(all:find("no sound for it", 1, true) ~= nil, true, "a cue without a sound says so")
G.list("clear")
eq(next(G.seen), nil, "clear empties the list")

print(string.format("%d checks, %d failed", checks, fail))
os.exit(fail == 0 and 0 or 1)
