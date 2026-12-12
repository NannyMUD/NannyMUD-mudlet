-- What changed, release by release: 'maphelp news' shows it, and tools/changelog.lua writes
-- CHANGELOG.md from it. An item is { what changed, the help that tells more }. The top entry
-- is "next" until a release gives it a number and a date.

elro = elro or {}
elro.CHANGES = {
  { version = "0.14.0", date = "2026-12-12", items = {
    { "maphidden lists the hidden ways you walked this session (a climb or a lever the game reports with no room to come from), each with the commands you sent, all the way through rooms the map does not show (a hall of portals); keep one as a one-way exit or forget it. Nothing is drawn until you keep it. With NannyBasics they show on the banner in the room they start from, dashed: right-click to keep or forget.", "maphelp maphidden" },
    { "A hidden way is noted with only the commands that moved you: one whose prompt came back with no room shown (a spell in a fight, a look) is left out.", "maphelp maphidden" },
    { "'maphidden block' forgets a hidden way and never notes or draws those commands from that room again, wherever they lead, for a bridge that moves. The blocks are kept with the map; 'maphidden blocked' lists them.", "maphelp maphidden" },
    { "maprecordroute records to the room its last step lands in. Before, a hidden step partway along ended the route in the room after it.", "maphelp maprecordroute" },
    { "maprecordmove also records a hidden move, one the game reports with no room to come from.", "maphelp maprecordmove" },
  } },
  { version = "0.13.0", date = "2026-12-11", items = {
    { "With NannyBasics, the room banner shows a room's mapmark names, and redraws at once when you add or drop a mark or a note there.", "maphelp mapmark" },
    { "mapdesc keeps each room's description in the map, in the game's xml mode, and 'mapdesc export' writes them all to a file with each room's area, place, name and exits.", "maphelp mapdesc" },
  } },
  { version = "0.11.4", date = "2026-12-07", items = {
    { "The game no longer sends a room's area. A room the map knows keeps its own, and a new one takes the area of the room you came from; before, every room walked went to 'world'. A room reached by teleport or login that the map does not know still does, and so does the first room past an area's border, which takes the area you left.", nil },
    { "In a room whose exits the game sends as a bare list, the mapper takes them as the directions they are; before, it read them as '1', '2', and so never added the way back between two rooms.", nil },
    { "The mapper loads after a fresh install or a restart over a map with a named exit not yet walked; before, it stopped with an error about 'special_list'.", nil },
  } },
  { version = "0.11.2", date = "2026-12-07", items = {
    { "mapprofile sums the phases of each move: bare 'mapprofile' lists them, a number still prints each move that slow, and 'nanny profile' shows them beside NannyBasics' own.", "maphelp mapprofile" },
    { "The right-click menus of the panes stay open until you pick something or click elsewhere.", nil },
  } },
  { version = "0.11.0", date = "2026-12-06", items = {
    { "mapshow <id> shows a room on the map without walking there, ringed until you move, and says how far it is or that no known path leads there.", "maphelp mapshow" },
    { "mapmobs seen off holds after a restart, and maphelp mapnotes tells of it.", "maphelp mapmobs" },
    { "In the game's xml mode a spell gate and a dark room are known again, so 'enter gate' records no exit.", "maphelp auto" },
    { "The layout watchdog no longer stays armed after a relayout that ran at once, was cancelled or failed; a minute later it used to stop another package's script.", "maphelp mapwd" },
  } },
  { version = "0.10.0", date = "2026-11-20", items = {
    { "mapmanual (experimental) maps an area the game sends no map for, from what its rooms show, taking it to be a grid except where an exit has no way back (a dive, a fall), and joins it to the game's map where you walk in and out while learning, so speedwalks go through; mapmanual same joins two rooms a warp makes look apart.", "maphelp mapmanual" },
    { "mapmobs notes the monsters each room shows in the game's xml mode, and tells wanderers from rare spawns; players' pets are left out by themselves, 'mapmobs ignore' takes a '*' for any text and 'mapmobs ignore here' a whole room where players gather.", "maphelp mapmobs" },
    { "mapmobs seen off keeps a clicked room's monsters out of its notes line, for when you want only your own notes there.", "maphelp mapmobs" },
    { "mapnotes looks in one area with 'in <area>', and at monsters or your own notes alone with 'mobs' or 'notes'.", "maphelp mapnotes" },
    { "Clicking a room names the areas its exits lead to; mapflags puts that name at each blue arrow.", "maphelp mapflags" },
    { "A room's letter turns light blue while it has an unwalked up, down or named exit.", "maphelp mapglyphs" },
    { "maplevels and mapstitch now hold between logins.", "maphelp maplevels" },
  } },
  { version = "0.9.1", date = "2026-11-12", items = {
    { "A room on another level no longer gets the yellow mark of a room sitting on an edge.", "maplegend" },
  } },
  { version = "0.9.0", date = "2026-11-12", items = {
    { "maphelp is one lookup: an exact command shows it in full, any other word searches.", "maphelp" },
    { "mapvert stack puts each floor on its own level for Mudlet's 3D map.", "maphelp mapvert" },
    { "Stitching and the rings of other levels are off by default.", "maphelp maplevels" },
    { "A spell gate is no longer recorded as an exit.", "maphelp auto" },
    { "mapcoins (experimental) tells a maze's identical rooms apart by dropped coins.", "maphelp mapcoins" },
  } },
  { version = "0.8.5", date = "2026-10-30", items = {
    { "Room notes: mapnote, mapnotes, found by mapsearch, shown for a clicked room.", "maphelp mapnote" },
    { "mapimport joins another profile's map into this one, with mapimport undo.", "maphelp mapimport" },
  } },
  { version = "0.8.4", date = "2026-10-27", items = {
    { "A room can hold several marks.", "maphelp mapmark" },
  } },
  { version = "0.8.3", date = "2026-10-16", items = {
    { "Two layout guards no longer let a move through that crosses a loop or bends edges.", nil },
  } },
  { version = "0.8.2", date = "2026-10-16", items = {
    { "A named mark saves the map at once.", "maphelp mapmark" },
  } },
  { version = "0.8.0", date = "2026-10-09", items = {
    { "maprecordroute and maprecordundo record a way through ground that cannot be mapped.", "maphelp maprecordroute" },
  } },
  { version = "0.7.1", date = "2026-10-06", items = {
    { "The docked map follows you again when two characters map in the same Mudlet.", "maphelp mapwin" },
  } },
  { version = "0.7.0", date = "2026-10-05", items = {
    { "The mapper and NannyBasics share one repository, one version and one update command.", "maphelp mapupdate" },
  } },
  { version = "0.6.0", date = "2026-10-05", items = {
    { "The map docks in a panel on the right, shared with NannyBasics' panes.", "maphelp mapwin" },
  } },
  { version = "0.5.0", date = "2026-10-04", items = {
    { "The map is drawn from the game's GMCP room data, with exits the game declares.", "maphelp setup" },
    { "A speedwalk shows one prompt, not one per step.", "maphelp mapprompts" },
  } },
}
return elro.CHANGES
