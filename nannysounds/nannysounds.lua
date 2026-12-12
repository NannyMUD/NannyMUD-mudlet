-- nannysounds.lua: plays the game's own sound cues. With 'toggle msp' the game sends
-- '!!SOUND(name ...)' lines, in xml mode <sound class="name" .../>; both are hidden, played from
-- the sets under game/, and counted with the line each came after ('nanny sfx seen').
-- A cue does not say whose it is: the line before it does ("You ..." is yours).

NannySounds = NannySounds or {}
local G = NannySounds
G.VERSION = "0.10.0"

G.EXAMPLES = 3     -- lines kept per cue, the first ones seen
G.SAVE_AFTER = 30  -- s: counts are written this long after a change
G.WINDOW = 0.5     -- s: at most LIMIT sounds start in this long
G.LIMIT = 6        -- and other people's fights get only half of them
G.DEFAULT = { on = false, volume = 15, others = 45, combat = true, events = true, souls = true,
              reverb = true, voices = true, voice = "auto", ambience = true, ambvol = 40 }

-- the damage types the game names, and the family of sounds each uses; others sound blunt
G.FAMILY = {
  slash = "blade", chop = "blade", pierce = "blade", claw = "blade",
  crush = "blunt", ["hand-to-hand"] = "blunt", default = "blunt", lash = "blunt",
  bite = "bite", fire = "fire", cold = "cold", ice = "cold", electricity = "electricity",
  acid = "acid", drain = "drain", magic = "magic",
}
G.EVENT = { die = { "die", 80 }, unwield = { "unwield", 55 }, wield = { "wield", 55 },
            wear = { "wear", 50 }, remove = { "remove", 50 }, login = { "door", 60 },
            quit = { "door", 60 } }

local function home() return getMudletHomeDir() end
local function now() return (type(getEpoch) == "function" and getEpoch()) or os.time() end
local function seen_file() return home() .. "/nanny_gamesounds.lua" end
local function cfg_file() return home() .. "/nanny_sounds.lua" end

if not G.seen then
  G.seen = {}
  if type(table.load) == "function" then pcall(table.load, seen_file(), G.seen) end
end
if not G.cfg then
  G.cfg = {}
  if type(table.load) == "function" then pcall(table.load, cfg_file(), G.cfg) end
end
-- also after an update in a running session, for settings the new version adds
for k, v in pairs(G.DEFAULT) do if G.cfg[k] == nil then G.cfg[k] = v end end

function G.save_cfg()
  if type(table.save) == "function" then pcall(table.save, cfg_file(), G.cfg) end
end

function G.save()
  if G.saveT then pcall(killTimer, G.saveT) end
  G.saveT = nil
  if type(table.save) == "function" then pcall(table.save, seen_file(), G.seen) end
end

local function save_soon()
  if G.saveT or type(tempTimer) ~= "function" then return end
  G.saveT = tempTimer(G.SAVE_AFTER, function() G.saveT = nil ; G.save() end)
end

-- ---- the sound files ----

-- game/ beside this file in development, else where Mudlet unpacked the package
G.SRC = G.SRC or (debug.getinfo(1, "S").source:match("^@(.*[/\\])"))
function G.dirs()
  local d = {}
  if G.SRC then d[#d + 1] = G.SRC .. "game" end
  d[#d + 1] = home() .. "/NannySounds/game"
  return d
end

G.files = {}       -- set -> its files, read once
function G.set(name)
  if G.files[name] then return G.files[name] end
  local list = {}
  if type(lfs) == "table" and lfs.dir then
    for _, d in ipairs(G.dirs()) do
      local ok = pcall(function()
        for f in lfs.dir(d .. "/" .. name) do
          if f:match("%.ogg$") or f:match("%.wav$") then list[#list + 1] = d .. "/" .. name .. "/" .. f end
        end
      end)
      if ok and #list > 0 then break end
    end
  end
  table.sort(list)
  G.files[name] = list
  return list
end

-- ---- what a cue sounds like ----

-- a cue's name as the game sent it -> what it is: { cat = "combat", fam, hit = grade | miss |
-- brk } or { cat = "events" | "souls", set, vol }; nil for one with no sound
function G.cue(name)
  local c = (name or ""):gsub("^nannymud/", ""):gsub("%*$", "")
  local dtype, what = c:match("^combat/([^/]+)/(.+)$")
  if dtype then
    local fam = G.FAMILY[dtype] or "blunt"
    if what == "miss" then return { cat = "combat", fam = fam, miss = true } end
    if what == "weapon_break" then return { cat = "combat", brk = true, set = "break", vol = 90 } end
    local n = tonumber(what:match("^hit_(%d+)$"))
    return n and { cat = "combat", fam = fam, hit = n } or nil
  end
  local ev = c:match("^event/(.+)$")
  if ev and G.EVENT[ev] then return { cat = "events", set = G.EVENT[ev][1], vol = G.EVENT[ev][2] } end
  local verb = c:match("^soul/%a+_(.+)$")
  if verb and #G.set("soul_" .. verb) > 0 then return { cat = "souls", set = "soul_" .. verb, vol = 70 } end
  return nil
end

-- One combatant's cues in a heartbeat -> the set and volume that sound for them all: the
-- hardest hit's weight, a flurry for two hits or more; misses alone swing.
function G.beat_sound(b)
  if b.hits == 0 then return b.misses >= 2 and "miss_flurry" or "miss", 55 end
  local vol = math.min(100, math.floor(45 + b.top * 6.5))
  local fam = b.fam
  if fam == "blade" or fam == "blunt" then
    local tier = b.top <= 3 and "light" or b.top <= 6 and "mid" or "heavy"
    return fam .. "_" .. tier .. (b.hits >= 2 and "_flurry" or ""), vol
  end
  if fam == "bite" then return b.top >= 7 and "bite_heavy" or "bite", vol end
  return fam, vol
end

-- one cue on its own as a { set, volume } list: what 'seen' and the tests read
function G.pick(name)
  local c = G.cue(name)
  if not c then return nil end
  if c.cat ~= "combat" or c.brk then return c.cat, { { c.set, c.vol } } end
  local set, vol = G.beat_sound({ hits = c.hit and 1 or 0, misses = c.miss and 1 or 0,
                                  top = c.hit or 0, fam = c.fam })
  return "combat", { { set, vol } }
end

-- whose a cue is, from the line before it: "mine", "onme" (a hit on you) or "other"
function G.who(prev)
  prev = prev or ""
  if prev:match("^You[%s']") then return "mine" end
  if prev:find("%f[%a][Yy]ou%f[%A]") or prev:find("%f[%a][Yy]our%f[%A]") then return "onme" end
  return "other"
end

G.recent = {}      -- start times of the sounds in the last WINDOW
local function room_for(who)
  local t, keep = now(), {}
  for _, s in ipairs(G.recent) do if t - s < G.WINDOW then keep[#keep + 1] = s end end
  G.recent = keep
  local cap = who == "other" and math.floor(G.LIMIT / 2) or G.LIMIT
  if #keep >= cap then return false end
  keep[#keep + 1] = t
  return true
end

-- the next file of a set: each played once, in a shuffled order, before any plays again
G.bags, G.lastfile = {}, {}
function G.next_file(set)
  local files = G.set(set)
  if #files == 0 then return nil end
  local bag = G.bags[set]
  if not bag or #bag == 0 then
    bag = {}
    for i = 1, #files do bag[i] = i end
    for i = #bag, 2, -1 do local j = math.random(i) ; bag[i], bag[j] = bag[j], bag[i] end
    -- the one just played does not come straight back
    if #bag > 1 and bag[#bag] == G.lastfile[set] then bag[1], bag[#bag] = bag[#bag], bag[1] end
    G.bags[set] = bag
  end
  local i = table.remove(bag)
  G.lastfile[set] = i
  return files[i]
end

-- ---- the room's acoustics ----
-- Every set also comes as heard in a cave and indoors (game/cave/<set>, game/hall/<set>);
-- the room's terrain from GMCP Room.Info picks one.
-- Outdoors too has an echo of its own, for the ground, the trees, the walls or the rocks;
-- only with no terrain at all is a sound dry.
G.SPACE_OF = { cave = "cave", underground = "cave", indoors = "hall", urban = "street", square = "street",
               mountain = "heights", cliffs = "heights", forest = "forest", jungle = "forest",
               swamp = "forest" }
G.SPACE_RANK = { "cave", "hall", "street", "heights", "forest" }
G.SPACES = { cave = true, hall = true, street = true, heights = true, forest = true, open = true, dry = true }

function G.space_of(terrain, environment)
  local has = {}
  for _, t in ipairs(type(terrain) == "table" and terrain or {}) do has[G.SPACE_OF[t] or "open"] = true end
  if environment and environment ~= "" then has[G.SPACE_OF[environment] or "open"] = true end
  for _, s in ipairs(G.SPACE_RANK) do
    if has[s] then return s end
  end
  if has.open or type(terrain) == "table" then return "open" end
end

function G.room(info)
  if type(info) ~= "table" then return end
  G.space = G.space_of(info.terrain, info.environment)
  G.terrain = info.terrain
  -- the game sends -1 for a room kept off the map
  G.offmap = (tonumber(info.num) or 0) <= 0
  -- how far into connected indoor rooms you are; a look at the same room does not count
  local inside = false
  for _, t in ipairs(type(info.terrain) == "table" and info.terrain or {}) do
    if t == "indoors" then inside = true end
  end
  if not inside then G.inside_run = 0
  elseif info.num ~= G.last_num then G.inside_run = (G.inside_run or 0) + 1 end
  G.last_num = info.num
  local exits = 0
  for _ in pairs(type(info.exits) == "table" and info.exits or {}) do exits = exits + 1 end
  G.big = inside and (G.inside_run >= G.HALL_RUN or exits >= G.HALL_EXITS)
  G.amb_update()
end

-- ---- ambience ----
-- A looping bed for the kind of place you are in, from the room's terrain, with short sounds
-- dropped over it now and then; a night version where there is one. Indoors is quiet.
G.AMB_RANK = { "unholy", "cave", "underground", "sea", "river", "lake", "waterfilled", "urban",
               "square", "swamp",
               "jungle", "forest", "beach", "mountain", "cliffs", "hills", "snow", "ice", "desert",
               "sand", "water", "waterside", "meadow", "plain", "grass", "garden", "cultivated",
               "road", "track", "outdoors" }
G.AMB_OF = { unholy = "unholy", cave = "cave", underground = "cave", sea = "sea", beach = "sea",
             river = "water", lake = "water", waterfilled = "water", water = "water",
             waterside = "water", swamp = "swamp", jungle = "forest", forest = "forest",
             mountain = "heights", cliffs = "heights", hills = "heights", snow = "snow", ice = "snow",
             desert = "desert", sand = "desert", meadow = "plain", plain = "plain", grass = "plain",
             garden = "plain", cultivated = "plain", road = "plain", track = "plain",
             outdoors = "plain", urban = "town", square = "town" }
-- bed -> spot set, and the shortest and longest wait between two
G.AMB_SPOT = { forest = { "birds", 8, 25 }, forest_night = { "night", 15, 40 },
               plain = { "birds", 45, 100 }, plain_night = { "night", 20, 50 },
               swamp = { "frogs", 8, 25 }, swamp_night = { "frogs", 8, 25 },
               cave = { "drip", 5, 15 }, sea = { "wave", 6, 14 }, heights = { "gust", 10, 30 },
               snow = { "gust", 10, 30 }, desert = { "gust", 15, 40 }, unholy = { "growl", 40, 90 },
               town = { "town", 7, 20 }, uncharted = { "gust", 20, 50 }, indoors = { "creak", 30, 90 },
               hall = { "hall", 15, 45 }, church = { "hall", 60, 150 }, chapel = { "growl", 60, 150 },
               shop = { "shop", 25, 60 },
               forest_morning = { "birds", 4, 12 }, forest_evening = { "birds", 20, 50 },
               plain_morning = { "birds", 15, 40 }, plain_evening = { "night", 30, 60 },
               town_morning = { "town", 15, 35 }, town_evening = { "town", 12, 30 } }
G.AMB_FADE = 3500  -- ms, an old bed fading away
G.AMB_INTRO = 4.0  -- s, a new bed rising from <bed>_in.ogg before its loop takes over

G.AMB_UNDER = 0.5  -- the second bed's share
G.AMB_HEAL = 0.7   -- the share of the hum over a place that heals, whatever its own bed
G.AMB_ALONE = { cave = true, unholy = true, plain = true }
G.HALL_RUN, G.HALL_EXITS = 3, 4   -- indoor rooms in a row, or exits, that make a large hall

-- the bed for a room's terrain list, nil for none. Second: another outdoor bed the room also
-- has, played under the first. Indoors: a church, an unholy chapel, a cave, a large hall
-- (`big`), a shop or a single room.
function G.amb_of(terrain, big)
  local has = {}
  for _, t in ipairs(type(terrain) == "table" and terrain or {}) do has[t] = true end
  local bed, second
  for _, t in ipairs(G.AMB_RANK) do
    if has[t] then
      local b = G.AMB_OF[t]
      if not bed then bed = b
      elseif b ~= bed and not G.AMB_ALONE[b] and not G.AMB_ALONE[bed] then second = b ; break end
    end
  end
  if has.indoors then
    if has.holy then return "church" end
    if has.unholy then return "chapel" end
    if bed == "cave" then return bed end
    if has.shop then return "shop" end
    return big and "hall" or "indoors"
  end
  return bed, second
end

function G.is_night()
  local t = type(gmcp) == "table" and gmcp.Nanny and gmcp.Nanny.Time
  return type(t) == "table" and type(t.nanny) == "table" and tonumber(t.nanny.night) == 1
end

-- the version of a bed for the part of the day: night, morning or evening; nil for the day
function G.day_part()
  if G.is_night() then return "night" end
  local t = type(gmcp) == "table" and gmcp.Nanny and gmcp.Nanny.Time
  local part = type(t) == "table" and type(t.nanny) == "table" and t.nanny.part
  if part == "morning" or part == "evening" then return part end
end

-- a bed's file, nil when the package has none
function G.amb_file(bed)
  for _, d in ipairs(G.dirs()) do
    local p = d .. "/amb/" .. bed .. ".ogg"
    local f = io.open(p, "rb")
    if f then f:close() ; return p end
  end
end

function G.amb_volume()
  return math.max(1, math.floor(G.cfg.volume * G.cfg.ambvol / 100 + 0.5))
end

-- a bed as it plays now: its night, morning or evening version when it has one, nil when there
-- is no file
local function as_now(bed)
  local part = bed and G.day_part()
  if part and G.amb_file(bed .. "_" .. part) then bed = bed .. "_" .. part end
  if bed and G.amb_file(bed) then return bed end
end

-- a bed's loop under `key`, after its intro when it has one: Mudlet would fade in every pass of
-- a loop, so the rise is a file of its own
G.introT = G.introT or {}     -- music key -> the timer that starts its loop
local function loop(key, bed, vol)
  pcall(playMusicFile, { name = G.amb_file(bed), volume = vol, loops = -1, key = key, tag = "nannysounds_amb" })
end
local function start(key, bed, vol)
  local intro = G.AMB_INTRO and type(tempTimer) == "function" and G.amb_file(bed .. "_in")
  if not intro then return loop(key, bed, vol) end
  pcall(playMusicFile, { name = intro, volume = vol, key = key .. "_in", tag = "nannysounds_amb" })
  G.introT[key] = tempTimer(G.AMB_INTRO, function()
    NannySounds.introT[key] = nil
    loop(key, bed, vol)
  end)
end
local function stop(key)
  if G.introT[key] then
    if type(killTimer) == "function" then pcall(killTimer, G.introT[key]) end
    G.introT[key] = nil
  end
  if type(stopMusic) == "function" then
    pcall(stopMusic, { key = key, fadeaway = true, fadeout = G.AMB_FADE })
    pcall(stopMusic, { key = key .. "_in", fadeaway = true, fadeout = G.AMB_FADE })
  end
end

-- Only the profile in front makes sounds; one behind it keeps track of where you are. Mudlet
-- says so on a switch; until then a profile counts as in front.
if G.focused == nil then G.focused = true end
function G.focus(on)
  if G.focused == on then return end
  G.focused = on
  G.amb_update()
end

-- start the right beds for here, fading away those that are no longer
G.playing = G.playing or {}   -- music key -> true
function G.amb_update()
  local bed, second, heal
  if G.cfg.on and G.cfg.ambience and G.focused then
    bed, second = G.amb_of(G.terrain, G.big)
    if not bed and G.offmap then bed = "uncharted" end
    for _, t in ipairs(type(G.terrain) == "table" and G.terrain or {}) do
      if t == "heal" then heal = G.amb_file("heal") and "heal" end
    end
  end
  bed, second = as_now(bed), as_now(second)
  if not bed then second = nil end
  local want = {}
  local function share(k) return math.max(1, math.floor(G.amb_volume() * k + 0.5)) end
  if bed then want["nannysounds_" .. bed] = { bed, G.amb_volume() } end
  if second then want["nannysounds_" .. second .. "_under"] = { second, share(G.AMB_UNDER) } end
  if heal then want.nannysounds_heal_over = { heal, share(G.AMB_HEAL) } end
  for key in pairs(G.playing) do
    if not want[key] then
      stop(key)
      G.playing[key] = nil
    end
  end
  for key, w in pairs(want) do
    if not G.playing[key] and type(playMusicFile) == "function" then
      start(key, w[1], w[2])
      G.playing[key] = true
    end
  end
  G.amb, G.amb2, G.heal = bed, second, heal
  if bed then G.amb_next() end
end

-- the next short sound over the bed, at a random moment
function G.amb_next()
  if G.ambT or type(tempTimer) ~= "function" then return end
  local spot = G.amb and G.AMB_SPOT[G.amb]
  if not spot then return end
  G.ambT = tempTimer(spot[2] + math.random() * (spot[3] - spot[2]), function()
    NannySounds.ambT = nil
    NannySounds.amb_spot()
    NannySounds.amb_next()
  end)
end

-- the beds again from the start, from their files and at the volume now set
function G.amb_restart()
  if type(stopMusic) == "function" then pcall(stopMusic, { tag = "nannysounds_amb" }) end
  for key, t in pairs(G.introT) do
    if type(killTimer) == "function" then pcall(killTimer, t) end
    G.introT[key] = nil
  end
  G.playing = {}
  G.amb_update()
end

function G.amb_spot()
  local spot = G.amb and G.AMB_SPOT[G.amb]
  if not spot or type(playSoundFile) ~= "function" or not G.focused then return end
  local p = G.next_file("amb/spot_" .. spot[1])
  if not p then return end
  local v = math.max(1, math.floor(G.amb_volume() * (0.25 + math.random() * 0.3) + 0.5))
  pcall(playSoundFile, { name = p, volume = v, tag = "nannysounds_amb" })
end

-- the set as heard here: its cave or hall version when there is one
function G.placed(set)
  local sp = G.cfg.reverb and (G.forced or G.space)
  if sp and sp ~= "dry" and #G.set(sp .. "/" .. set) > 0 then return sp .. "/" .. set end
  return set
end

-- play a set for `who` at `vol` (0-100 before the player's volume), a little louder or softer
function G.emit(set, vol, who)
  if type(playSoundFile) ~= "function" or not G.focused then return end
  local scale = G.cfg.volume / 100 * (who == "other" and G.cfg.others / 100 or 1)
  if scale <= 0 or not room_for(who) then return end
  local p = G.next_file(G.placed(set))
  if not p then return end
  local v = math.max(1, math.floor(vol * scale * (0.9 + math.random() * 0.2) + 0.5))
  if not pcall(playSoundFile, { name = p, volume = v, tag = "nannysounds" }) then
    pcall(playSoundFile, p, v)
  end
end

-- the cues of the heartbeat so far, by whose; they sound together a moment after the first
G.BEAT = 0.12      -- s: a heartbeat's lines arrive together, well inside this
G.beat = {}
function G.flush()
  G.beatT = nil
  local beat = G.beat
  G.beat = {}
  for _, who in ipairs({ "mine", "onme", "other" }) do
    local b = beat[who]
    if b then
      local set, vol = G.beat_sound(b)
      G.emit(set, vol, who)
    end
  end
  G.voices(beat)
end

-- ---- voices ----
-- A foe's voice from its name, yours from your own soul cues or 'nanny sfx voice'. Voices are
-- only for your own fight, and each speaker rests VOICE_GAP between two.
G.VOICE_GAP = 3
G.VOICE_VOL = { effort = 75, pain = 85, death = 75 }
G.VOICE_WORDS = {
  { "spirit", { "ghost", "shade", "wraith", "spirit", "zombie", "skeleton", "lich", "vampire", "ghoul",
                "banshee", "spectre", "specter", "phantom", "wight", "mummy", "revenant", "undead" } },
  { "none", { "slime", "jelly", "ooze", "golem", "statue", "blob", "pudding", "mold", "fungus" } },
  { "guttural", { "orc", "troll", "ogre", "giant", "goblin", "hobgoblin", "gnoll", "minotaur", "cyclops",
                  "demon", "devil", "kobold", "bugbear", "ettin", "titan", "brute" } },
  { "beast", { "wolf", "werewolf", "bear", "dog", "hound", "hellhound", "cat", "wildcat", "lion", "tiger",
               "panther", "boar", "pig", "rat", "spider", "snake", "serpent", "dragon", "wyvern", "bat",
               "bull", "horse", "jackal", "hyena", "fox", "beast", "monster", "crocodile", "lizard", "wolves" } },
  { "female", { "woman", "women", "lady", "queen", "girl", "witch", "priestess", "maiden", "wife", "mother",
                "sister", "daughter", "princess", "nun", "barmaid", "waitress", "mistress", "duchess",
                "countess", "empress", "goddess", "nymph", "sorceress", "enchantress", "matron", "hag",
                "housewife", "grandmother", "granny", "widow", "bride", "huntress", "amazon", "dryad" } },
}

-- the voice of a thing called `name`: male, female, guttural, beast, spirit or none
function G.voice_of(name)
  local s = " " .. (name or ""):lower():gsub("[^%a]", " ") .. " "
  for _, group in ipairs(G.VOICE_WORDS) do
    for _, w in ipairs(group[2]) do
      if s:find(" " .. w .. "s? ") then return group[1] end
    end
  end
  return "male"
end

function G.my_voice()
  local v = G.cfg.voice
  if v == "auto" then v = G.cfg.me end
  if v == "male" or v == "female" then return v end
end

G.spoke = {}       -- speaker -> when it last made a sound
-- `who` ("me" or "foe") makes a sound of `kind` with chance p, when rested
function G.speak(who, kind, p)
  local voice = who == "me" and G.my_voice() or (who == "foe" and G.voice_of(G.foe))
  if not voice or voice == "none" then return false end
  if math.random() >= p then return false end
  local t = now()
  if G.spoke[who] and t - G.spoke[who] < G.VOICE_GAP then return false end
  G.spoke[who] = t
  G.emit("voice_" .. voice .. "_" .. kind, G.VOICE_VOL[kind], "mine")
  return true
end

-- the voices of one heartbeat: you swing with a grunt, a hard hit draws a cry
function G.voices(beat)
  if not G.cfg.voices then return end
  local mine, onme = beat.mine, beat.onme
  if mine then
    if mine.top >= 6 and G.foe then G.speak("foe", "pain", 0.35) end
    G.speak("me", "effort", mine.top >= 7 and 0.6 or 0.33)
  end
  if onme then
    if onme.top >= 5 then G.speak("me", "pain", onme.top >= 7 and 0.85 or 0.5) end
    if G.foe then G.speak("foe", "effort", 0.25) end
  end
end

-- a death cue: the dying one's cry when the line before names it, else the plain sound
function G.death(prev)
  local victim = G.cfg.voices and (prev or ""):match("killed (.-)%.?%s*$")
  local voice = victim and G.voice_of(victim)
  if voice and voice ~= "none" and #G.set("voice_" .. voice .. "_death") > 0 then
    G.emit("voice_" .. voice .. "_death", G.VOICE_VOL.death, G.who(prev))
    return true
  end
  return false
end

-- your own soul cues say your voice: "You smile." then soul/she_smile
function G.learn(name, prev)
  local g = (name or ""):match("soul/(%a+)_")
  local voice = ({ he = "male", she = "female", it = "none" })[g or ""]
  if voice and G.who(prev) == "mine" and G.cfg.me ~= voice then
    G.cfg.me = voice ; G.save_cfg()
  end
end

function G.foe_seen(foe)
  G.foe = type(foe) == "table" and type(foe.name) == "string" and foe.name ~= "" and foe.name or nil
end

function G.play(name, prev)
  if not G.cfg.on then return end
  local c = G.cue(name)
  if not c or not G.cfg[c.cat] then return end
  local who = G.who(prev)
  if c.set == "die" and G.death(prev) then return end
  if c.cat ~= "combat" or c.brk then G.emit(c.set, c.vol, who) return end
  local b = G.beat[who]
  if not b then b = { hits = 0, misses = 0, top = 0 } ; G.beat[who] = b end
  if c.hit then
    b.hits = b.hits + 1
    if c.hit >= b.top then b.top, b.fam = c.hit, c.fam end
  else
    b.misses = b.misses + 1
  end
  if not G.beatT then
    if type(tempTimer) == "function" then G.beatT = tempTimer(G.BEAT, function() NannySounds.flush() end)
    else G.flush() end
  end
end

-- ---- hearing the cues ----

-- the console line before line `n`, nil when there is none
local function before(n)
  if not n or n < 1 or type(getLines) ~= "function" then return nil end
  local ok, t = pcall(getLines, n - 1, n)
  local s = ok and type(t) == "table" and t[1] or nil
  if s and s:match("%S") then return s end
end

-- one cue: its name as the game sent it, 'sound', 'music' or 'feeling', and the line it followed
function G.heard(name, kind, prev)
  if not name or name == "" then return end
  local e = G.seen[name]
  local new = not e
  if new then e = { n = 0, kind = kind, ex = {} } ; G.seen[name] = e end
  e.n = e.n + 1
  if prev and #e.ex < G.EXAMPLES then e.ex[#e.ex + 1] = prev end
  if new then G.save() else save_soon() end
  G.learn(name, prev)
  G.play(name, prev)
end

-- '!!SOUND(nannymud/event/login* V=50 L=1 P=50 T=sound)'
function G.msp(s)
  local what, name, rest = (s or ""):match("^!!(%u+)%((%S+)(.-)%)%s*$")
  if not what then return false end
  G.heard(name, rest:match("T=(%a+)") or what:lower(),
          before(type(getLineNumber) == "function" and getLineNumber() or nil))
  return true
end

-- a <sound .../> element's attributes, from the xml reader; its line's own text when it has
-- some, else the line before
function G.xml(attr, here, text)
  local name = (attr or ""):match('class="([^"]*)"')
  local prev = text and text:match("%S") and text or before(here)
  G.heard(name, (attr or ""):match('kind="([^"]*)"') or "sound", prev)
end

-- the xml reader comes with NannyBasics and the mapper; wait for it a moment if it loads later
function G.hook_xml()
  if type(NannyXml) ~= "table" or not NannyXml.on_line then return false end
  NannyXml.on_line("nannysounds", function(info)
    for _, w in ipairs(info.wholes) do
      if w[1] == "sound" then NannySounds.xml(w[2], info.here, not info.empty and info.text or nil) end
    end
  end)
  return true
end
if not G.hook_xml() and type(tempTimer) == "function" then tempTimer(3, function() NannySounds.hook_xml() end) end

if type(tempRegexTrigger) == "function" then
  if G.mspT then pcall(killTrigger, G.mspT) end
  G.mspT = tempRegexTrigger([[^!!(SOUND|MUSIC)\(]], function()
    if NannySounds.msp(line) and type(deleteLine) == "function" then deleteLine() end
  end)
end

-- a sale in a shop: coins change hands, a second handful for a large sum
G.COINS_VOL, G.COINS_MANY = 60, 1000
function G.coins(n)
  if not (G.cfg.on and G.cfg.events) then return end
  G.emit("amb/spot_coins", G.COINS_VOL, "mine")
  if (tonumber(n) or 0) >= G.COINS_MANY and type(tempTimer) == "function" then
    tempTimer(0.2, function() NannySounds.emit("amb/spot_coins", NannySounds.COINS_VOL * 0.8, "mine") end)
  end
end
if type(tempRegexTrigger) == "function" then
  for _, t in ipairs(G.coinT or {}) do pcall(killTrigger, t) end
  G.coinT = {}
  for _, pat in ipairs({ [[^(?:> )?You got (\d+) coins? in total\.]], [[^(?:> )?It cost you (\d+) coins? in total\.]] }) do
    G.coinT[#G.coinT + 1] = tempRegexTrigger(pat, function() NannySounds.coins(matches[2]) end)
  end
end

-- eating, drinking and magic healing, from what Char.Vitals says rose: drink that makes you
-- drunker is strong, other drink soft; health saturation rises only from magic healing, and
-- other healing makes no sound
G.MEAL_VOL, G.HEAL_VOL = 55, 60
function G.vitals(v)
  if type(v) ~= "table" then return end
  local last, now = G.lastVitals, {}
  for _, k in ipairs({ "tox", "soak", "full", "hsat" }) do now[k] = tonumber(v[k]) end
  G.lastVitals = now
  if not last or not (G.cfg.on and G.cfg.events) then return end
  local function up(k) return now[k] and last[k] and now[k] > last[k] end
  if up("tox") then G.emit("drink_alcohol", G.MEAL_VOL, "mine")
  elseif up("soak") then G.emit("drink", G.MEAL_VOL, "mine")
  elseif up("full") then G.emit("eat", G.MEAL_VOL, "mine") end
  if up("hsat") then G.emit("heal_magic", G.HEAL_VOL, "mine") end
end

-- ---- command ----

local function say(s) cecho("\n<cyan>[nanny]: " .. s .. "\n<reset>") end
local function onoff(b) return b and "on" or "off" end

function G.list(rest)
  if rest == "clear" then
    G.seen = {} ; G.save()
    say("the list of game sounds heard is empty again.")
    return
  end
  local list = {}
  for name, e in pairs(G.seen) do list[#list + 1] = { name, e } end
  table.sort(list, function(a, b)
    if a[2].n ~= b[2].n then return a[2].n > b[2].n end
    return a[1] < b[1]
  end)
  if #list == 0 then say("no game sounds heard yet.") return end
  say(#list .. " game sounds heard, most frequent first; 'nanny sfx seen clear' empties the list.")
  for _, it in ipairs(list) do
    local cat = G.pick(it[1])
    cecho(string.format("<white>%6d  <yellow>%s <grey>(%s%s)\n", it[2].n, it[1], it[2].kind or "?",
                        cat and "" or ", no sound for it"))
    for _, ex in ipairs(it[2].ex or {}) do cecho("<grey>          after: ") ; echo(ex .. "\n") end
  end
  cecho("<reset>")
end

function G.cmd(rest)
  rest = (rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local word, arg = rest:match("^(%S*)%s*(.-)$")
  if word == "on" or word == "off" then
    G.cfg.on = word == "on" ; G.save_cfg()
    if G.cfg.on and type(send) == "function" then send("toggle msp on", false) end
    G.amb_update()
    say("game sounds are " .. word .. (G.cfg.on and " (asked the game for them with 'toggle msp on')." or "."))
  elseif (word == "volume" or word == "others") and tonumber(arg) then
    G.cfg[word] = math.max(0, math.min(100, math.floor(tonumber(arg))))
    G.save_cfg()
    say((word == "volume" and "volume " or "other people's fights at ") .. G.cfg[word] .. "%.")
    if word == "volume" then G.amb_restart() end
  elseif word == "ambience" and tonumber(arg) then
    G.cfg.ambvol = math.max(0, math.min(100, math.floor(tonumber(arg)))) ; G.save_cfg()
    say("ambience at " .. G.cfg.ambvol .. "% of the volume.")
    G.amb_restart()
  elseif word == "ambience" and (arg == "on" or arg == "off") then
    G.cfg.ambience = arg == "on" ; G.save_cfg()
    say("ambience " .. arg .. ".")
    G.amb_update()
  elseif word == "voice" and (arg == "male" or arg == "female" or arg == "off" or arg == "auto") then
    G.cfg.voice = arg ; G.save_cfg()
    say("your voice: " .. arg .. (arg == "auto" and " (learned from your own emotes: " .. (G.cfg.me or "not yet") .. ")." or "."))
  elseif (word == "combat" or word == "events" or word == "souls" or word == "voices") and (arg == "on" or arg == "off") then
    G.cfg[word] = arg == "on" ; G.save_cfg()
    say(word .. " sounds " .. arg .. ".")
  elseif word == "seen" then
    G.list(arg)
  elseif word == "reverb" and (arg == "on" or arg == "off") then
    G.cfg.reverb = arg == "on" ; G.save_cfg()
    say("the room's echo " .. arg .. ".")
  elseif word == "test" then
    -- 'nanny sfx test [cue] [space]'
    local cue, sp = arg:match("^(%S*)%s*(%a*)$")
    if sp == "" and G.SPACES[cue] then cue, sp = "", cue end
    local was = G.cfg.on
    G.cfg.on, G.recent, G.forced = true, {}, sp ~= "" and sp or nil
    if cue:match("^voice_") then G.emit(cue, 70, "mine")
    else G.play(cue ~= "" and cue or "combat/slash/hit_8*", "You test.") ; G.flush() end
    G.cfg.on, G.forced = was, nil
  elseif word == "" then
    say(string.format("game sounds %s, volume %d%%, other people's fights at %d%%; combat %s, events %s, souls %s; echo %s (here: %s); voices %s (yours: %s).",
        onoff(G.cfg.on), G.cfg.volume, G.cfg.others, onoff(G.cfg.combat), onoff(G.cfg.events), onoff(G.cfg.souls),
        onoff(G.cfg.reverb), G.space or "dry", onoff(G.cfg.voices), G.my_voice() or
        (G.cfg.voice == "off" and "off" or "unknown, emote once or 'nanny sfx voice male|female'")))
    say(string.format("ambience %s at %d%%, here: %s.", onoff(G.cfg.ambience), G.cfg.ambvol,
        (G.amb or "none") .. (G.amb2 and (" with " .. G.amb2 .. " under it") or "")))
    if #G.set("miss") == 0 then say("the sound files are missing: reinstall NannySounds.") end
  else
    say("'nanny sfx on|off', 'volume <0-100>', 'others <0-100>', 'combat|events|souls|reverb|voices on|off', 'voice male|female|off|auto', 'ambience on|off|<0-100>', 'test [cue] [open|forest|street|heights|hall|cave|dry]', 'seen [clear]'.")
  end
end

-- the room's terrain: asked for (the map and NannyBasics ask too), and read on every move
local function want_rooms()
  if type(sendGMCP) == "function" then pcall(sendGMCP, 'Core.Supports.Add ["Room 1", "Char 1", "Nanny.Time 1"]') end
end
if type(registerAnonymousEventHandler) == "function" then
  if G.roomH then pcall(killAnonymousEventHandler, G.roomH) end
  G.roomH = registerAnonymousEventHandler("gmcp.Room.Info", function()
    NannySounds.room(type(gmcp) == "table" and gmcp.Room and gmcp.Room.Info)
  end)
  if G.foeH then pcall(killAnonymousEventHandler, G.foeH) end
  G.foeH = registerAnonymousEventHandler("gmcp.Char.Foe", function()
    NannySounds.foe_seen(type(gmcp) == "table" and gmcp.Char and gmcp.Char.Foe)
  end)
  if G.timeH then pcall(killAnonymousEventHandler, G.timeH) end
  G.timeH = registerAnonymousEventHandler("gmcp.Nanny.Time", function() NannySounds.amb_update() end)
  if G.vitalsH then pcall(killAnonymousEventHandler, G.vitalsH) end
  G.vitalsH = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
    NannySounds.vitals(type(gmcp) == "table" and gmcp.Char and gmcp.Char.Vitals)
  end)
  if G.offH then pcall(killAnonymousEventHandler, G.offH) end
  G.offH = registerAnonymousEventHandler("sysDisconnectionEvent", function()
    NannySounds.terrain, NannySounds.lastVitals = nil, nil
    NannySounds.amb_update()
  end)
  if G.connH then pcall(killAnonymousEventHandler, G.connH) end
  G.connH = registerAnonymousEventHandler("sysConnectionEvent", want_rooms)
  if G.focusH then pcall(killAnonymousEventHandler, G.focusH) end
  G.focusH = registerAnonymousEventHandler("sysProfileFocusChangeEvent", function(_, on)
    NannySounds.focus(on == true or on == 1 or on == "1")
  end)
end
want_rooms()
-- Mudlet plays a copy it makes in the profile's media folder the first time, and never copies
-- again; after an update those copies are the old sounds, so the changed ones go
function G.clear_cache()
  if type(lfs) ~= "table" or not lfs.attributes then return 0 end
  local removed = 0
  local function walk(cache, src)
    pcall(function()
      for f in lfs.dir(cache) do
        if f ~= "." and f ~= ".." then
          local c, s = cache .. "/" .. f, src .. "/" .. f
          local ca = lfs.attributes(c)
          if ca and ca.mode == "directory" then walk(c, s)
          elseif ca then
            local sa = lfs.attributes(s)
            if not sa or sa.size ~= ca.size or (sa.modification or 0) > (ca.modification or 0) then
              if os.remove(c) then removed = removed + 1 end
            end
          end
        end
      end
    end)
  end
  walk(home() .. "/media/_profile/NannySounds", home() .. "/NannySounds")
  return removed
end
G.clear_cache()

-- an update leaves the old beds playing from what they read; start them again from the new files
if next(G.playing) then G.amb_restart() end
if type(gmcp) == "table" and gmcp.Room then G.room(gmcp.Room.Info) end

-- the command: 'nanny sfx' with NannyBasics, else 'sfx' on its own
NannyBasics = NannyBasics or {}
NannyBasics.verbs = NannyBasics.verbs or {}
NannyBasics.verbs.sfx = G.cmd
if type(tempTimer) == "function" and type(tempAlias) == "function" then
  tempTimer(5, function()
    if NannySounds.alias or (NannyBasics and NannyBasics.VERSION) then return end
    NannySounds.alias = tempAlias([[^sfx(?:\s+(.*))?$]], function() NannySounds.cmd(matches[2]) end)
  end)
end

return G
