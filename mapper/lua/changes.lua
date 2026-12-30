-- What changed, release by release: 'maphelp news' shows it, and tools/changelog.lua writes
-- CHANGELOG.md from it. An item is { what changed, the help that tells more }. The top entry
-- is "next" until a release gives it a number and a date.

elro = elro or {}
elro.CHANGES = {
  { version = "0.15.0", date = "2026-12-30", items = {
    { "'mapupdate' takes the newest version from Mudlet's package repository, where each version is checked before it is let in, as soon as the mapper is listed there. Until then it comes from this project's own page, as before.", "maphelp mapupdate" },
    { "After an update, the panes no longer hang below the window for players with buttons of their own in Mudlet's toolbar.", nil },
    { "Playing two characters in one Mudlet, one following the other in a party: 'mapfollow on' in the one that follows takes it through typed exits where the game leaves followers behind. Each such exit is learned the first time, and a walk of the leader's waits there for the follower.", "maphelp mapfollow" },
    { "A closed door in your way is opened and your step sent again, also on a walk, which then goes on. Doors that let you through are remembered and opened as a walk comes to them. They are marked on the map, red when locked. 'mapdoors off' leaves them to you, as does the box in the Options tab.", "maphelp mapdoors" },
    { "Mudlet's own mapper, which comes with every new profile, is switched off while this one is installed, so that the two do not work on the same map. It comes back if you remove this one.", nil },
    { "Removing the mapper in Mudlet's Package Manager removes its window and gives the space back at once; it used to stay until a restart, and could leave an empty strip after it. Your map is kept. 'mapupdate' also checks that a download is whole before it takes the old version out.", nil },
    { "A new player is offered a tutorial in the church: the map draws the way to a newbie area one room at a time, and a card says what to type in each room. Later cards show looting, healing, selling and advancing when each is needed. 'maptutorial' starts it by hand.", "maphelp maptutorial" },
    { "The list of colours beside the map is no longer empty until a restart when NannyBasics is installed after the mapper.", "maphelp maplegend" },
    { "Area borders, floor patches and the levels above and below are on from the start, the levels faint and only in a Mudlet that can make them so. What you turned off yourself stays off, and the Options tab beside the map has a box for each.", "maphelp mapborders" },
    { "Unexplored exits are drawn as Mudlet's own stubs again; a map that has the short lines changes over once. 'mapstubs edges' brings them back.", "maphelp mapstubs" },
    { "Diagonal exits that close a large loop are drawn at a true 45 degrees where the loop has room for it, and no longer at a slant. 'maprelayout all' redraws the maps you have.", "maphelp maprelayout" },
    { "Walls that go round a yard are drawn round it: where a castle's battlements must cross the way in, they cross it at the gate and no longer behind the yard. Where we know of a balcony over such a yard, it faces the yard. 'maprelayout all' redraws the maps you have.", "maphelp maprelayout" },
    { "Floors no longer change sides from one session to the next: the same rooms are drawn the same way each time. 'maprelayout all' settles the maps you have.", "maphelp mapvert" },
    { "With 'maplevels on' and 'mapborders on', the areas on the level above and below have a faint dashed outline and a name such as 'harbour below', in a lighter shade for a level above. Click the name to look at that level.", "maphelp maplevels" },
    { "An exit you type as 'in' or 'out' has its dotted line to the room it leads to, like every other typed exit. Needs a Mudlet that can draw on the map.", "maphelp mapglyphs" },
    { "The dashed lines of two stairs next to each other no longer cross where there is room to avoid it.", "maphelp mapvert" },
    { "Two parts of an area joined by a recorded route of plain steps, both ways, are drawn on the same level. A cave with a way up to each could put one of them on the cave's level.", "maphelp maprecordroute" },
    { "The stairs up from a floor drawn on a level of its own stay beside it there, and no longer come out in the middle of the map above it.", "maphelp mapvert" },
    { "Exploring no longer makes the game hang for a moment: borders, floor patches and boxes are worked out in the background, and only those that changed are drawn again.", "maphelp mapborders" },
    { "A part of a merged area that no way joins to the rest keeps its own map when you walk into it.", "maphelp mapmerge" },
    { "Small areas are drawn together with the areas they lead to, up to 500 rooms on a map, so passing through a few of them no longer changes the map each time. 'mapunmerge <area>' takes one out, 'mapautomerge off' turns it off, and 'mapunmerge all' undoes your own merges so that areas join by themselves.", "maphelp mapautomerge" },
    { "A command that moves you a few seconds later, such as touching or drinking something, is noted as a hidden way too. Once you keep it, a walk waits there until you have been moved, and followers are taken along.", "maphelp maphidden" },
    { "A way the game does not report, such as crawling through a hole, is noted to the room it leads to and no longer to the one after it, and once kept the map follows you through it. One you kept before is put right the next time you walk it and take a step further.", "maphelp maphidden" },
    { "More floors sit beside their stairs: one with no room right there may now be up to three times as far off, on a longer dashed line, before it goes on its own level. 'maprelayout all' redraws the maps you have.", "maphelp mapvert" },
    { "Boxes, borders, floor patches and landmark names come back at once after you load another map or look at one with mapimport, and mapwipe keeps your settings.", "maphelp mapwipe" },
    { "mapmerge takes an area's name in any case and says so when your map has no such area. 'mapwin' opens the map again where it was. A label of your own is no longer taken for a landmark's name.", "maphelp mapmerge" },
    { "mapgoto <area> and mapnear start where the walk before them ends, and send nothing while you are off the map. mapsearch and 'mapnotes in' find an area drawn on another's map by its own name.", "maphelp mapgoto" },
    { "'mapterrain off' holds after a restart, a command given while the map is being laid out is no longer lost, and an exit you delete shows as unexplored again.", "maphelp mapterrain" },
    { "mapgoto finds an area that is merged into another area's map, by its own name, and walks between two areas drawn on one map.", "maphelp mapgoto" },
    { "The pane beside the map has an Options tab: a box for each thing the map can draw, from terrain colours to area borders, how floors and unexplored exits are drawn, and what is kept for each room, each changed with a click. mapterrain and mapglyphs are now remembered.", "maphelp maplegend" },
    { "With 'mapvert on', a floor reached down one stair and up another is no longer drawn on top of other rooms.", "maphelp mapvert" },
    { "'mapvert stack' no longer stops partway through the maps, and a map's borders, boxes and floor patches follow its rooms as soon as it is redrawn.", "maphelp mapvert" },
    { "mapfloors on lays a patch under each floor above or below an area's main one, blue for up and brown for down, tagged with how far, so you see which rooms make up a floor. Needs a Mudlet that can draw on the map.", "maphelp mapfloors" },
    { "The boxes at the ways out of an area also name the other areas drawn on that map, such as ones you merged. The other big hubs are one gold box like the world map, with nothing listed behind. On the maps of the hubs themselves the smaller boxes are gone: point at a box to read what lies behind it. Boxes keep off area names, and area names off rooms and lines.", "maphelp mapflags" },
    { "mapborders on lays each area on a coloured backdrop with an outline. On a map that holds several, such as an island, areas that touch differ in colour and each has its name inside, so you can see where one ends and the next begins. An area keeps its colour when others are added to the map. The backdrop grows with you as you explore; on the largest maps it waits until the map is redrawn. Needs a Mudlet that draws map overlays.", "maphelp mapborders" },
    { "mapflags is on unless you turn it off, so each blue arrow out of an area says where it leads. An arrow into an area with a newbie area gets a second box under the area's name, 'newbie area', and the legend says what a blue arrow is.", "maphelp mapflags" },
    { "The pane beside the map has a Marks tab: every mark, click its name to walk there, x to forget it, and '+ Mark this room' puts 'mapmark ' in the input line for you to type the name. With NannyBasics, the pin on the room banner starts a mark the same way. The legend's text follows the main window's font size.", "maphelp mapmark" },
    { "The map pane lists what its colours mean down its right side, with an X to close it; 'maplegend pane' brings it back. Transport and port are left out of the legend until the game sends them.", "maphelp maplegend" },
    { "A new map starts with Lars Town as the newbie booklet draws it and the streets to the places a new player needs: the church, shop, tourist office, adventurers' guild, the newbie areas and places to heal. The most important are purple and glow gold with a short word under them (Church, Shop, Guild), the shop and church with their own colour in the middle, and have a word to walk there, and the map draws round rooms. 'mapstarter add' joins them into a map you have already.", "maphelp mapstarter" },
    { "Clicking a room lists each area its exits lead to and the areas behind it, as links that walk you there. With mapflags on, a world arrow's flag also names the areas only reached through the one it leads to.", "maphelp mapflags" },
    { "Area transitions: in a Mudlet that draws them itself, mapflags shows a box for each area a way out leads to, and the areas behind it, joined by lines, each coloured by the room it leads into, the world map as a gold box, and several portals out of one room as one list: click to view, double-click to walk there, the mouse back and forward buttons step through the areas viewed.", "maphelp mapflags" },
    { "An area whose rooms are not joined is drawn as a map per piece, so loose rooms no longer sit in a row above it: the largest keeps the area's name, each other one is 'area: room', and a single room is drawn on the map it leads to. The banner and the flags name the area a room belongs to, whatever map it is drawn on. Run 'maprelayout all' once to redraw the map this way.", "maphelp mapmerge" },
    { "A small island shared by several areas, one only a boat reaches, is drawn as one map under the area with most rooms there. 'mapmerges' lists them and 'mapunmerge <area>' takes one out.", "maphelp mapunmerge" },
    { "Right-click a room of a merged area and pick 'Give area its own map' to undo the merge. An area transition's right-click menu has 'Draw <area> on this map', which merges it into the map you are looking at.", "maphelp mapunmerge" },
    { "'mapname <name>' names the map you are standing on, an island for one, since the game does not say what it is called.", "maphelp mapname" },
    { "The layout watchdog counts each area by itself, so 'maprelayout all' on a large map is no longer stopped after a minute.", "maphelp mapwd" },
    { "A room reached by a named way from a floor above or below is drawn beside it, where it used to be left above the map when the level under it was crowded.", "maphelp mapvert" },
    { "mapoverview writes a picture of the whole world: every area placed beside the doors that lead into it, with lines between the doors, and what a boat or a portal leads to in panels of its own. An area in pieces reached from different places is split, each piece where its own doors put it. 'mapoverview apart <area>' puts an area in a panel of its own by hand, 'mapoverview join <area>' puts it back; 'mapoverview index' draws every area but the world as a box. An area too big for its place is marked there and drawn in a panel.", "maphelp mapoverview" },
  } },
  { version = "0.14.0", date = "2026-12-12", items = {
    { "maphidden lists the hidden ways you walked this session (a climb or a lever the game reports with no room to come from), each with the commands you sent, all the way through rooms the map does not show (a hall of portals); keep one as a one-way exit or forget it. Nothing is drawn until you keep it. With NannyBasics they show on the banner in the room they start from, dashed: right-click to keep or forget.", "maphelp maphidden" },
    { "Someone who sends you away when you talk to them ('say help') is noted as a hidden way too, and a walk through it waits until you have arrived.", "maphelp maphidden" },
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
