-- What changed in NannySounds, by the release it came out in; tools/changelog.lua writes
-- CHANGELOG.md from it. An item is { what changed, the command that tells more }. `own` was
-- NannySounds' own version, before it took the bundle's number (the 0.14.0 package still says 0.11.0).

NannySounds = NannySounds or {}
NannySounds.CHANGES = {
  { version = "0.14.0", date = "2026-12-12", items = {
    { "A place that heals keeps its own sound and has a warm hum over it, with a soft chime now and then.", "nanny sfx ambience" },
    { "Eating, a soft drink, something strong and magic healing each have a sound, from what your vitals say rose; other healing makes none.", "nanny sfx" },
    { "The credits name the right author for several sounds, and list one that was missing.", nil },
  } },
  { version = "0.13.0", date = "2026-12-11", own = "0.10.0, for testing", items = {
    { "First release: sounds for the game's own cues. Hits and misses graded by how hard they land, a whole heartbeat's blows as one sound, spells, deaths, wielding and wearing, logins and emotes, each sound one of several so it does not repeat. Off until you turn it on.", "nanny sfx" },
    { "Voices in your own fight: you grunt as you swing and cry out when hit hard; your foe sounds like what it is, from its name (an orc guttural, a wolf bestial, a ghost ghostly). A kill is an \"oof\", a soft fall and a puff as it vanishes.", "nanny sfx voice" },
    { "An echo for the kind of place you are in: open ground, forest, a town street, mountains, indoors or a cave.", "nanny sfx reverb" },
    { "The sound of the place you are in, from the room's terrain: forest, open ground, swamp, river, sea, mountains, snow, desert, caves, unholy ground, a town, a shop, a single room, a large hall, a church, a dark chapel, and off the map. The forest, open ground and town also have morning, evening and night versions. Moving to another kind of place crosses the two over.", "nanny sfx ambience" },
    { "Coins change hands when you buy or sell in a shop.", nil },
    { "With several profiles open, only the one in front makes sounds.", nil },
    { "Its choices are in NannyBasics' settings window as well as under 'nanny sfx'.", "nanny settings" },
  } },
}
