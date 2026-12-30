# ElrohirMapper

Client-side automap for [NannyMUD](https://nanny.thorn.vip/). A Mudlet package that
computes each area's layout in Lua from the game's map data, sent over GMCP or as one `!NMAP`
line per move.

The game sends one message per move — room id, where you came from, the command you typed, the
room's name, area, exits and terrain.
It does no rendering and stores no coordinates. Everything you see is solved on the client:
which rooms form an area, where each one goes, and which edges have to bend.

## Install

Two steps, and the first one alone does nothing.

**1. The Mudlet package.** Download `ElrohirMapper.mpackage` from
[Releases](https://github.com/NannyMUD/NannyMUD-mudlet/releases) and drag it onto the Mudlet
window.

Or, in one line — note this is long and your client will wrap it, so join it back together
before pasting:

```
lua installPackage("https://github.com/NannyMUD/NannyMUD-mudlet/releases/latest/download/ElrohirMapper.mpackage")
```

**Updating.** Shortly after Mudlet starts, the mapper looks once for the newest version and
tells you when yours is older. It looks in Mudlet's package repository, and in this project's
newest release for as long as the mapper is not listed there.
Type `mapupdate`. It downloads the newest version and swaps it in, NannyBasics too if you have
it; if the download fails nothing is changed. Your map lives in the profile, not in the package, and is kept. By
hand: Mudlet refuses to install over a package
that is already there ("package ElrohirMapper is already installed"), so remove `ElrohirMapper`
under Toolbox → Package Manager first, then install the new one.

**The map window.** The map opens docked in a panel on the right of the window, with the room
you are in named in its title strip. Drag the bar at the panel's inner edge to make it wider or
narrower; the size is remembered. The X on its strip closes the map; right-click any strip or
bar, or type `mapwin dock`, to show it again. `mapwin dock` also closes the panel and gives the
space back to the text, and `mapwin dock <width>` sets its width. With
[NannyBasics](../basics) installed, its panes share the same
panel: drag a pane by its title strip to move it, and the bars between panes to resize them.

`mapwin embed` shows the map as a small window over the top right corner of the text instead,
and Mudlet's own **Map** button still works too. Mudlet may refuse to show the map in one of
these while another has been in use; `mapwin` says so when it happens. To change over, close
the one you have, restart Mudlet, then open the other.

Known issue, seen on Mudlet 5.0.1 with two sessions side by side in MultiView: after switching
to another program and back, the text of the session you are not in can go black. Nothing is
lost; click into that session and it redraws. It has only been seen after locking the map window
from its right-click menu; `mapwin lock` does the same job and has not caused it.

**2. Walk.** The map draws itself. The game sends the map data over GMCP, the channel Mudlet uses
for game data beside the text, and there is nothing to switch on in the game. Mudlet has GMCP
switched on by default.

The game also tells the mapper which room each exit leads to, once
that room is known, so walking through an area once connects the rooms you have visited, not
only the steps you took between them.

A client without GMCP can get the same data as a line of text on every move instead, which
this package reads and hides. It carries no exit destinations, so it maps less:

```
toggle map on    the text line; with GMCP on as well, the game uses GMCP
toggle map off   stop it
```

Not every area is mapped: the administrators open them one at a time.

If you used an earlier version of this package, start a new map with `mapwipe confirm`
first. The game numbers its rooms differently now, and an old map would mix the two.

Then walk. Type `maphelp` for the everyday commands and `maplegend` for what the colours,
dots, letters and lines on the map mean. `maphelp advanced` has the rest: shaping the map by
hand, mazes, diagnostics and tuning.

## What you get

Rooms are placed on a real grid rather than strung out from where you happened to walk in.
The engine solves each area as a graph: it finds the cycles, keeps a corridor straight, holds
a 45° diagonal at 45° where it can, and when a loop cannot close truthfully it decides which
edge is least bad to bend rather than letting the map drift. Up and down exits dock as
separate floors. Areas too small to deserve a tab fold into the world map. It relayouts as you
explore, in the background, without freezing the client.

Around the map:

- **Getting about.** Double-click a room to walk there. `mapgoto`, `mapnear` and named marks
  (`mapmark bank`, then `bank`) walk you; `mapavoid` keeps speedwalks out of a death trap.
- **Notes.** `mapnote` writes on a room, `mapnotes` and `mapsearch` find them again.
- **Mazes (experimental).** `mapcoins` tells the identical rooms of a maze apart by the coins you drop, draws
  them on a map of their own, and walks you to the ways not yet tried.
- **Pictures and other maps.** `mapexport` writes a map as a picture to print or put on a
  wiki; `mapimport` joins another character's map into yours; `maphelp share` says how to copy
  or back up a map.
- **Fixing the map.** Delete rooms and exits, record exits you type as commands, and draw
  areas together.

Every command is listed below, and in Mudlet `maphelp <word>` searches the same text.


<!-- help:begin (written by tools/help_md.lua from lua/help.lua: edit there) -->
## Commands

In Mudlet, `maphelp` lists these, `maphelp <command>` shows one in full and `maphelp <word>` finds every entry that mentions the word.

### Getting started

- **`maphelp [command or word]`** Bare, the everyday commands. 'maphelp advanced' lists the rest: shaping the map by hand, mazes, diagnostics and tuning. 'maphelp <command>' gives that command's full text; any other word lists every command and page that mentions it. The pages: 'maphelp setup' (the settings we recommend), 'maphelp mouse' (what clicking does), 'maphelp auto' (what happens by itself), 'maphelp 3d' (Mudlet's 3D map) and 'maphelp share' (moving your map).
- **`maphelp news [all|version]`** Bare, what is not released yet and what the latest release brought, each with the help that tells more. 'all' lists every release, a version number one of them.
- **`maplegend [pane]`** What the colours, dots, letters and lines on the map mean, and how to read a room. The colours are also listed down the right of the map pane until you close that with its X. Its Options tab has a box for each thing the map can draw, such as terrain colours, area borders and floor patches, how floors and unexplored exits are drawn, and what is kept for each room: click to change one, the same as its command, which shows when you point at it. To bring it back: 'maplegend pane', 'Legend' in the map's right-click menu, or the menu on the map's title strip; each closes it again too.
- **`mapwin [dock [width]|embed|left|right|lock|unlock|reset]`** Bare, close the map, or open it again where it was. 'mapwin dock' puts the map in a panel on the right, shared with NannyBasics' panes; again closes it, 'mapwin dock <width>' sets its width. 'mapwin embed' is a small window over a top corner of the text instead; there 'left' and 'right' pick the corner, 'lock' removes the frame, 'unlock' brings it back and 'reset' restores the first size. Mudlet can show the map in only one of these per session: to change over, close the one you have, restart Mudlet, then open the other.
- **`mapupdate`** Replace this package with the newest version, NannyBasics too if you have it. Shortly after Mudlet starts you are told when there is a newer one. It downloads first, so a failed download changes nothing; your map lives in the profile and is untouched.
- **`mapprompts [on|off]`** When one action sends several commands at once (a speedwalk, an alias, a key), show only the last prompt. On by default.

### Getting about

- **`mapgoto <id|area>`** Speedwalk to a room id, or to the nearest room of a named area (part of the name is enough). Double-clicking a room on the map walks there too, as does 'Walk here' in its right-click menu. Recorded exits ('crawl hole') are walked with their own command.
- **`mapdoors [on|off|list|forget <n|all>]`** When a step ends at a closed door, the mapper opens it and sends the step again, once. A walk stopped by a door opens it and goes on to where it was going, unless you typed something else in the meantime. A door that let you through, or that a room's text called closed as you stood there, is remembered, and walks open it as they come to it. A locked door stays locked: unlock it yourself. On by default. The doors it knows are marked on the map: yellow for a door that is usually closed, red for one that did not open. 'list' numbers them, 'forget' takes one away. NannyMUD only.
- **`mapfollow [on|off|list|forget <n|all>]`** For playing two characters in one Mudlet, the second following the first in a party. At some exits you type, such as 'enter door', the game leaves followers behind. With this on in the character that follows, it sends the leader's command itself when the game has not brought it along (a second at first, less once it has seen how fast the game is), and catches up. The exit is then marked in both maps, by itself: from then on the follower goes at once, and a walk of the leader's waits past it until the follower is there, two seconds at most (longer at an exit that moves you slowly). Both need the mapper. A hidden way or a teleport is followed once the leader has it as an exit ('maphidden keep', 'maprecordmove'). It keeps up through dark rooms; while the leader is in the dark itself, it waits for the next room the leader sees. 'list' numbers the marked exits, 'forget' takes one away. Off by default. If you type several commands at once yourself, nothing waits for the follower.
- **`mapshow <id>`** Centre the map on a room id and ring it, without walking: to see where a room you cannot reach lies. The map shows you there until your next move, which puts the view back. It says how many steps away the room is, or that no known path leads there. 'mapsearch <text>' finds ids.
- **`mapnear [terrain]`** Walk to the nearest room of a terrain: heal, shop, port and so on. Bare, the names you can search for.
- **`mapmark [name]`** Remember the room you are in under a name: from then on typing that name walks there ('mapmark bank', later 'bank'). Bare, it marks 'here', and 'mapreturn' walks back: mark, go and sell, return. 'mapmarks' lists the marks, 'mapunmark <name>' forgets one and gives the word back. The Marks tab beside the map lists them too: click a name to walk there, x to forget it, '+ Mark this room' to start a new one; with NannyBasics the pin on the room banner does the same. Marks are kept in the map.
- **`mapavoid [id,...|sel]`** Keep speedwalks out of a room (bare, the one you are in): a death trap, an aggressive monster. The same as 'Lock' in the map's right-click menu. 'mapavoids' lists them.
- **`mapunavoid [id,...|sel]`** Let speedwalks use an avoided room again. 'mapavoids' lists them.
- **`mapsearch <text>`** Find rooms whose name, area's name or notes contain the text, in any case. It lists them with the ids 'mapgoto' takes.

### Notes

- **`mapnote [text]`** Add a line of your own to the room you are in ('mapnote orc guard, 2 swords'); a room holds as many as you like. Bare, list its notes. 'mapnote del <n>' and 'mapnote clear' remove them; '#<id>' first means another room. Right-click a room on the map for 'Add note' and 'Notes'; clicking a room shows its notes in the map's corner, with the monsters seen there below them ('mapmobs seen off' shows only your notes). Notes are kept in the map.
- **`mapnotes [in <area>|.] [mobs [all]|notes] [text]`** Every room with notes or monsters seen, area by area, or only those whose lines contain the text ('mapnotes rabbit'). 'in <area>' looks in one area only ('mapnotes in forest rabbit'), also one drawn on another's map, 'in .' in the area you are in; part of the area's name will do. 'mobs' lists only monsters seen, 'notes' only your own notes ('mapnotes mobs orc'). A monster shows how many of the room's visits it was there for (9/10); a seldom one is 'rare' when no other room of the area has it, and a wanderer when one does, listed only with 'mobs all'. A clicked room shows its monsters under its notes; 'mapmobs seen off' leaves them out there, and they are still listed here.
- **`mapmobs [on [anyway]|off|seen on|off|clear [#id]|ignore [name|here]|unignore <name|here>]`** What it is for: finding where a monster lives ('mapnotes mobs <name>'), and seeing what lives in a room when you click it. In the game's xml mode ('toggle xml') the monsters each room shows are noted in it, with how often they were seen, so a monster always there reads apart from one that wanders by ('wanders', listed by 'mapnotes mobs all') and a rare spawn ('rare'). On unless you turn it off. 'mapmobs on' also turns the game's xml mode on when NannyBasics is installed to keep the game's colours; without it, 'mapmobs on anyway' does, and the text loses its colours. Keeping the list about the rooms, not about who passed through: a pet or follower of yours is in every room you are, so 'ignore <name>' never notes it and takes it out where it was noted; a '*' stands for any text, so "ignore *'s clay golem" is every player's golem. Other players' pets need nothing: a monster named after a player seen in a room ('Bram's wolf') is taken for that player's pet and never noted. A square where players gather and their pets come and go ('ignore here') notes nothing at all. Bare 'ignore' lists what is ignored, 'unignore' takes it back. 'clear' forgets the monsters of the room you are in, or of room #id. 'seen off' leaves the monsters out of what a clicked room shows, for when you want only your notes there; they are still noted and found. Bare, how many are noted and what noting costs.
- **`mapdesc [on|off|export|clear [#id]|#id]`** In the game's xml mode ('toggle xml') the description of each room you see is kept in it, the latest seen, so the map holds what every room says about where it is. On from the start. '#id' shows the one kept for that room; 'export' writes every room, with its area, place on the map, name, exits and description where one is kept, to elro_export/descs.tsv in your profile, for reading elsewhere. 'clear' forgets the description of the room you are in, or of room #id; 'off' stops keeping them and keeps those already kept. Bare, how many are kept.

### Pictures and other maps

- **`mapexport [area] [a4] [plain]`** Write one map as a picture: an SVG any browser opens and a wiki can show. White, pale terrain tints, every room numbered, and a list of the rooms with where each way off the map leads. Bare, the map you are on. 'a4' fits it on one sheet to print; 'plain' leaves the tints out. A picture, not a copy of your map: 'maphelp share' says how to copy that.
- **`mapview [fit|plain|reset|zoom <px>]`** A prototype: the map you are on drawn in the style of mapexport, in a second window. A red ring marks you; click a room to walk there; the wheel zooms, 'fit' shows the whole map. Mudlet's map stays where it is.
- **`mapimport [profile] [confirm|undo]`** Join another profile's map into this one: rooms, exits, recorded exits, marks, notes and avoided rooms it has that this one lacks. Bare, list your other profiles that have a saved map; with a name, what it would add; 'confirm' does it. Where the two disagree, this one is kept. Your map is saved first, and 'mapimport undo' puts it back (this session only; anything explored since is lost). If the other map draws an area into another one, the import says so by name; 'mapunmerge' reverses it. Close the other profile first, so its latest exploring is in its saved map.
- **`mapstarter [add]`** A new map starts with Lars Town as the newbie booklet draws it and the streets to the places a new player needs: the church, the shop, the tourist office, the adventurers' guild, the newbie areas and places to heal. The most important have their names written under them, and on a map the starter map began they are purple; the shop and the church show their own colour in the middle. Bare, list them; type a yellow word to walk there. 'add' joins them into a map that has rooms already, keeping yours where the two disagree.
- **`maptutorial [tips|stop]`** Shows a new player the way from the village church to a newbie area: the map draws it one room at a time, and a card over the game's text says what to type in each room. There it goes on with a card for each first lesson: getting gear and putting it on, wimpy, exploring. After that a card comes when it is needed: looting the first kill, the way to the pub when you are hurt, to the shop when you have things to sell, and to the guild when it is time to advance. Offered by itself when a new player logs in with an empty map; type it in the church to start it. 'tips' skips the way and the first lessons, and shows the later cards again as they are needed. 'stop' ends it; a card's X closes that card, and before the exploring starts the whole tutorial.
- **`maplandmarks [on|off]`** The church, the shop, the guild and the other places 'mapstarter' lists have their names written under them on the map. On unless you turn it off. Bare, says which it is. Kept in the map, so your choice holds.

### Mazes

- **`mapcoins [on|off|reset|relearn|twoway|back|go [n]|layout]`** Experimental: tried on a few mazes only, and it may change. For a maze whose rooms all look alike. Switch it on inside the maze ('on <room name>' if it cannot read the name): after each move into a room with no gold it drops a number of coins no other room has, so every room is known by its coins, and draws the rooms on a map of their own as you walk. Lines leave each room in the direction you walked, coloured by direction, with an arrow where they led; a short line marks a way not yet tried. Bare, the rooms numbered so far: where each way leads, which come back to the same room, which did not move you, which showed something else, and which are untested. 'go' walks to the nearest room with an untested way, 'go <n>' to room n, a step at a time; typing anything stops it. 'twoway' takes every way walked to lead back the way you came, for a maze that keeps to that. 'layout' has the mapper's engine tidy the coin map once. 'relearn' forgets every way but keeps the room numbers, since the coins are still lying there. 'reset' wipes it all and starts again at 1; 'off' stops dropping. In a cave of forward, right, back and left it keeps track of your facing and reads what each room says lies around you; 'back stay' is for a cave where back steps away without turning you, 'back turn' changes it again. Kept for this session only.
- **`mapmanual [on <name>|off|twoway|same <room> <room>|forget <room>|trace|dump|wipe <name> [confirm]]`** Experimental. For an area with no map from the game, a maze among them, whose rooms stay put. 'on <name>' learns it into a map area of that name: each room is known by its first line and its exit list, and every step you walk is kept. The area is taken to be a grid: a compass step, up, down or a prefixed one such as 'meta-north' always moves the same way, so two rooms that look alike are two rooms once the walk places them apart, and also when their exits lead to different places; a step into a room with no way back (a dive, a fall) is not taken as a move. While learning, a step in from a room on the game's map, or out to one, joins the two, so speedwalks and mapgoto go through; typed-ahead moves join nothing. Compass ways, up and down are exits; any other way the room names is a special exit, so a double-click walks there. 'off' stops learning, but a known area still shows where you are, or how many look-alike rooms you could be in. A room shown when you did not move (a flee, a summons) makes the mapper lose you until the next room tells it where you are. A step against a way that led the same place several times is not kept; learning stays on, also after a restart. Bare, the areas known and their untried exits. 'same <room> <room>' says two rooms the grid kept apart are one, for an area whose exit leads somewhere a grid cannot (a loop back in one step); refused when their ways differ. 'twoway on' takes a way walked to lead back where the room lists the way back (east and west, meta-north and meta-south) and it has not been walked; a walk overrides it. 'forget <room>' drops every sighting of one room, for a room that was split wrongly; the rooms split off with it fold back. 'trace' shows each move, room and prompt as it is taken, for finding why a room or a way was not kept. 'dump' writes the walk to a file in the profile folder, for a bug report. 'wipe <name> confirm' deletes one. Kept with the map.

### Fixing the map

- **`mapwipe [area] [confirm]`** Delete the whole map, or every room the game put in one area. Without 'confirm' it only says what it would delete. Your settings stay, such as mapborders and mapterrain.
- **`mapdelroom <id>|sel`** Delete a room and every exit to or from it, then redraw; 'sel' is every room selected on the map (also in its right-click menu as 'Delete rooms'). Use this rather than Mudlet's own delete: it clears the room's records and drawn lines too.
- **`mapdeledge <from> <to>`** Delete every exit from one room to another, compass and special.
- **`maprecordmove [command]`** Record a special or multi-step exit ('maprecordmove enter gate'); bare, it captures the next one you walk. A recorded exit is kept like any other and speedwalks use it.
- **`maprecordroute a,b,c`** Record the known way through rooms the map does not show (a blocked maze) as one exit, one way.
- **`maprecordundo`** Take back the exit just recorded, and restore the one it replaced.
- **`maphidden [keep|drop|block <n>|clear|blocked|unblock <n>]`** A move the game reports with no room to come from (a hidden way, a teleport) is noted with the commands you sent, never drawn on its own, also when it comes up to 15 seconds after the command. A way the game does not report at all (crawling through a hole) is noted when you take the next step. Bare, list this session's; keep one as a one-way exit, or drop it. 'maprecordundo' takes back a kept one. 'block' forgets it and never notes or draws those commands from that room again, wherever they lead (a bridge that moves), also when the game reports them as an ordinary special exit; 'blocked' lists the blocked ones, kept with the map, and 'unblock' takes one off.
- **`mapmerge <area>`** Merge that area into the one you are standing in, so both are drawn as one map. Rooms keep their own area's name. An area whose rooms are not joined is drawn as a map per piece, the largest under the area's name and each other one as 'area: room'; they become one again when you walk a way between them. A merged area stays on the map you merged it to, joined or not. A small island of several areas (one only a boat reaches, up to 250 rooms) is drawn as one map by itself; 'mapunmerge <area>' takes an area out of it. In a Mudlet that draws area transitions itself, right-click an area's box and pick 'Draw <area> on this map' to merge it into the map you are looking at.
- **`mapname <name>`** Give the map you are on a name of your own, for an island several areas share or an area known by another name than the game's. The map list, the labels and 'mapgoto' take it; rooms keep their own area's name. 'mapname' alone takes the name away.
- **`mapautomerge [on|off]`** Areas you can walk between in both directions are drawn as one map by themselves, smallest first, as long as the map stays within 500 rooms. A way over the world map or another big hub does not count, and your own merges are left as they are. A loose piece of the world map or a hub, cut off from the rest of it, is drawn with the smaller of the areas it leads to. An area that has joined stays where it is as you explore; only a map that grows well past the limit is divided again. 'mapunmerge <area>' takes one out for good and 'mapmerges' lists them.
- **`mapunmerge <area|all>`** Undo a merge: yours, one the game suggested, an area drawn with its island, or one that joined by itself (mapautomerge). 'mapmerges' lists them all. 'mapunmerge all' undoes every merge of your own at once, and the areas then join by themselves where they fit. Or right-click a room of the merged area and pick 'Give area its own map': that area stays on its own map from then on, until you merge it again or 'maphints on <area>'.
- **`maphints [on|off [area]]`** The game may suggest drawing an area on another's map (a town built by several wizards). Follow the suggestions or not, for all areas or one; bare, list them.

### Appearance

- **`mapterrain [on|off]`** Colour rooms by terrain; 'maplegend' says which colour is what. Kept in the map, so your choice holds.
- **`mapglyphs [on|off]`** A letter on rooms with an exit you type instead of a direction, the first letter of its name, or '*' for several kinds. While one of them has never been walked from that room the letter is light blue; an up or down not yet walked shows the same way, as 'U' or 'D', since no stub can show it.
- **`mapstubs [on|off|edges|classic|halo N]`** What the map draws for unexplored exits. 'classic', the default, is Mudlet's own stubs with a halo: once an area has a lot of them, only those within N cells of you show. 'edges' draws each unexplored exit as a short line instead, which is cheaper to draw in a big part-explored area. Nothing is lost either way.
- **`mapvert [on|stack|off]`** 'on' docks each floor beside the one it connects to, so every floor shows at once; a floor with no room beside its stair goes on its own level over it instead, and so does anything beyond it. 'stack' puts each floor on its own level, directly over or under its stair: right for Mudlet's 3D map, where up and down then stand upright instead of running across the map; in the 2D map you see one level at a time. 'off' places every floor on its own. Remembered.
- **`mapstitch [on|off]`** Mudlet's 3D map (5.1) can draw the areas next to the one you are in around its edges. Off unless you turn it on: this mapper lays each area out on its own, so neighbours drawn together can overlap. Bare, says which it is. Kept in the map, so your choice holds.
- **`maplevels [on|off]`** Mudlet can draw the rooms one level up and one level down as rings on the 2D map. On, and faint, in a Mudlet where the mapper can set how faint they are. In an older one it is off, since solid rings cover the level you are on: if you turn it on there, open the colour for the upper or lower level in Preferences and set its alpha channel to about 50. Bare, says which it is. Kept in the map, so your choice holds.
- **`mapflags [on|off]`** A small flag at the tip of each blue arrow out of an area, naming the area it leads to. On the world map, the areas only reached through that one are named under its flag. On unless you turn it off. Mudlet draws map text blurred, as it does room letters. In a Mudlet that draws area transitions itself, these replace the flags in every area: a box for each area a way out leads to, straight out from its exit, and smaller boxes for the areas behind it, joined by lines. Each box takes the colour of the room it leads into, and names in small letters the other areas drawn on that map. The ways back, the world map and the other big hubs, are larger gold boxes with nothing listed behind them. On the maps of the hubs themselves, point at a box to read what lies behind it. Click a box to view that area, double-click to walk there, right-click for the same as a menu. The mouse back and forward buttons step through the areas you viewed. Doors far apart get a box each. Clicking a room names them too, flags or not, and lists in the main window each area its exits lead to and the areas behind it, as links that walk you there. Bare, says which it is. Kept in the map, so your choice holds.
- **`mapborders [on|off]`** Each area lies on a coloured backdrop with an outline that follows its rooms. Where the mapper draws several areas on one map, an island or rooms it gave a neighbour, areas that touch differ in colour and each is named inside its outline, or beside it when there is no room inside. On unless you turn it off. Needs a Mudlet that can draw on the map. Bare, says which it is. Kept in the map, so your choice holds.
- **`mapfloors [on|off]`** With 'mapvert on', each floor above or below an area's main floor, its largest, lies on a patch of its own: blue for floors above, brown for floors below, or with 'mapborders on' a lighter or darker shade of the area's colour, more so the further up or down it is, with a tag that says how far, such as '1 up' or '2 down'. Point at a patch to read the same. On unless you turn it off. Needs a Mudlet that can draw on the map. Bare, says which it is. Kept in the map, so your choice holds.
- **`mapoverview [index|apart|join <area>]`** Writes the whole world as one picture to elro_export/overview.svg in your profile, to open in a browser: every area drawn room by room, placed beside the doors that lead into it. 'mapoverview index' draws only the world map and the areas set apart room by room, every other area a box with its name beside the doors and named ways that lead into it. The mainland is the world map and every area joined to it by doors: compass exits, and up, down, in and out. Only exits leading into an area place it: a one-way exit out of it says nothing about where it lies. What a boat, a portal or another named way leads to is a group of its own, drawn in a panel beside the mainland with whatever hangs off it by doors, titled with where it is reached from and how; so is an area nothing on the map leads to. An area whose rooms fall into pieces with no exits between them, each reached from somewhere else, is split, and each piece goes where its own doors put it, the further ones numbered: 'name 2'. A piece with no way to another area stays with the piece that leads to it. The world map's rows and columns, and those of the area a group starts from, are spread apart as far as what hangs off them there needs. Where areas would still overlap, the later one takes the nearest free place out from its door or to either side; a line that could not be kept short is faint, and a long named way, or a one-way exit out pulled long, is not drawn. Once a group stands, each area is lifted and placed again by all its doors, so neighbours end up beside each other and on the side their doors face. An area too big to fit beside its doors without pushing the map apart is only marked there, a small box with its name, and drawn whole in a panel of its own. Rooms of the world map not joined to its main part, and exits into the game's 'off the map' room, are left out. 'mapoverview apart <area>' makes an area (all its pieces) the start of a group of its own even where doors join it to the mainland, for a place reached by airship that the map records as a walk; 'mapoverview join <area>' puts it back. Bare 'apart' lists them. Kept in the map.
- **`mapareamin <n>`** The smallest cluster of rooms that keeps an area of its own instead of folding into the world map. Remembered.

## Advanced commands

Shaping the map by hand, mazes, diagnostics and tuning; `maphelp advanced` in Mudlet.

### Shaping the map by hand

- **`mapcur <id|area>`** Set the current room by hand: an id, or any room of a named area.
- **`mapfold <dir>`** Fold the branch through that exit into a submap.
- **`mapunfold <dir>`** Undo a fold. 'mapfolds' lists them.
- **`mapsteal <id,...>`** Steal rooms into the area you are standing in, in one relayout.
- **`mapunsteal <id,...>`** Return stolen rooms to their own area. 'mapsteals' lists them.
- **`mapouter [clear] [id,...]`** Mark rooms as on the outer face, drawn outermost; bare, list them, 'clear' unmarks.

### Mazes and shifting exits

- **`mapmaze [auto [area|.]|sel]`** Fold untruthful clusters into a submap: bare, the current room's; 'auto' the whole map, 'auto <area>' one area. 'sel' marks every room selected on the map as maze and folds once, for mirror mazes, which change nothing and so are invisible to 'auto'.
- **`mapunmaze [all|id,...]`** Release the current room's whole maze submap; with room ids (or 'here') release only those, leaving the rest folded; 'all' releases every submap and clears the maze override. 'mapmazes' lists them.
- **`mapmazelive [area|.|clear]`** What the last solve did with this area's maze doors: which are drawn as spokes, which fell back to a stub, and whether the area was vetoed; 'clear' lifts vetoes.
- **`mapmazefit [area|.]`** Report whether each maze could be one layout vertex: its doors, their directions, and where that vertex would sit. Changes nothing.
- **`mapexitlock [dir]`** Lock the current room's compass exits, or one, so the game's data cannot re-point them.
- **`mapexitunlock [dir]`** Clear exit locks on the current room; bare, all of them.
- **`mapmutreset [id|area|all]`** Wipe the counts of exits that changed; bare, the current room's.

### Appearance, in detail

- **`mapterrain list|here|halo`** 'list': how many rooms of each terrain the map holds. 'here': what the game sent for this room and what it became, which tells 'not sent' from 'not coloured'. 'halo <radius> [rim alpha] [centre alpha]' tunes the secondary ring; bare, the current values. Bare 'mapterrain' repaints from stored data.
- **`mapglyphs list|auto on|off`** 'list': which rooms are glyphed, their exit names and where each came from. 'auto on|off': count guessed special exits as evidence, or only advertised and recorded ones.
- **`mapvert [area|all]`** Up and down census, and what the last pack honoured and drew.

### Diagnostics

- **`mapprofile [on|off|ms]`** Time the phases of each move (graph, terrain, guess, relayout, view). 'on' starts and clears the sums; bare 'mapprofile' lists each phase over the moves since, with its total, average and longest time; a number also prints each move at least that many ms slow, for finding what a slow move is doing. 'nanny profile' lists these too, beside NannyBasics' own.
- **`mapecho [on|off]`** Report when a relayout finishes: time, frames, the solver's profile. Off by default, and then no relayout prints anything.
- **`mapoff [id]`** What is recorded for a room about exits that leave the map: the record, the stubs, the lines.
- **`mapstrict [on|off]`** Draw an exit only when the game reports the command you sent, and ignore a known room reported under another area. For a guild that rewrites what you see; following a party leader then draws no exits. Off by default.
- **`mapaudit [all]`** Exits whose geometry the exits walked both ways contradict: usually mistyped links.
- **`mapedges [id]`** Outgoing and incoming exits for a room; bare, the current one.
- **`mapmut [id]`** Per-exit change counters and lock state; bare, the current room.
- **`mapcrossings`** Every crossing as exit by exit, and what licensed it: cost, a proven wire, or nothing.
- **`mapcaps`** Why each branch was capped during a render.
- **`mapdump [sel|all]`** Dump this area's rooms, coordinates and exits; 'sel' the rooms selected on the map, 'all' every room's area and coordinates.

### Replay

- **`mapsteps`** List room placement steps (set 'lua elro.stepDebug=true' before 'maprelayout this').
- **`mapstep [back|id|step n|off|reset]`** Bare, advance one step; 'back' one step back; an id stops just before that room is placed.
- **`maptop [n]`** The slowest placement steps of the last relayout (set 'lua elro.stepTime=true' first).
- **`maplever [name ...]`** Force named levers to the front of every ranking; bare, list them, 'off' clears.

### Tuning, timing and state

- **`maprelayout [all|this]`** Redraw the maps that changed; 'all' every map, 'this' the one you are looking at, changed or not. It happens by itself; this is for after a setting change.
- **`mapauto on|off|idle N`** Automatic relayout: at once when the drawing is visibly wrong, otherwise N seconds after you stop (on, 3 seconds by default).
- **`mapknobs [reset]`** Every knob and probe overridden this session; 'reset' clears them. They survive mapreload, so a knob left set looks exactly like a code change that did nothing: run this before trusting any measurement.
- **`mapbg [on|off|cancel|slice N|gc N|hook N]`** Background relayout, which does not freeze the client: state, on or off, abort, or the per-frame budget in ms. 'gc N' collects between frames; 'hook N' reports the source lines that blew the frame budget.
- **`mapwd <secs|off>`** Watchdog: abort a runaway relayout and say where it was, instead of freezing Mudlet (60 seconds by default).
- **`mapcs [reset]`** Snapshot stats; 'reset' forces a full re-read of Mudlet's room state.
- **`mapdebug on|off`** Switch layout step tracing on or off.
- **`mapreload`** Re-read lua/modules.lua and every module from disk, with no reinstall; also drops the room-state snapshot ('mapcs reset' does that alone).
- **`mapsrc [path]`** Show or set the directory the modules are loaded from. Remembered.

## Recommended setup

What this mapper sets for you, and what to set yourself. Every choice below can be changed back.

- **In the game.** Nothing to switch on: the game sends the map data by itself. Mudlet's own GMCP setting has to be on, as it is by default.
- **The map window.** 'mapwin dock' puts the map in a panel on the right, shared with NannyBasics' panes. Mudlet's own Map button works too.
- **Floors in 2D.** 'mapvert on' (the default) docks each floor beside the one it connects to, so you see every floor at once. A floor with no room beside its stair goes on its own level over it.
- **Other levels in 2D.** Shown as faint rings, in a Mudlet where the mapper can make them faint. In an older one they are hidden: after 'maplevels on', set the alpha channel of the upper and lower level colours in Preferences to about 50. 'maplevels off' hides them. With 'mapborders on' each area there has a dashed outline and its name, in a lighter shade for a level above; click the name to look at that level.
- **Prompts.** 'mapprompts' is on by default: a speedwalk shows one prompt, not one per step.
- **The 3D map.** Mudlet 5.1's 3D map is an experiment you switch on yourself. With it, type 'mapvert stack' so floors stand on their own levels. Neighbouring areas stay off ('mapstitch'). 'maphelp 3d' has the rest.

## On the map, with the mouse

- **Double-click a room.** Walks there by the shortest way, using recorded exits where they are needed.
- **Click a room.** Shows its notes in the map's corner, and which areas its exits to other areas lead to: a blue arrow leaves the area.
- **Right-click a room.** Besides Mudlet's own entries: 'Walk here', 'Add note', 'Notes' and 'Delete rooms' (every selected room, cleanly; see 'mapdelroom'). Mudlet's 'Lock' keeps speedwalks out, the same as 'mapavoid'.
- **The docked panel.** Drag the bar at its inner edge to make it wider or narrower; the size is remembered. The X on the map's strip closes it; right-click any strip or bar to show it again, hide or show panes, or reset the layout. With NannyBasics, drag a pane by its title strip to move it, and the bars between panes to resize them.
- **In mapview.** Click a room to walk there; the wheel zooms.

## What happens by itself

- **As you walk.** Each move places the room and, when the drawing is visibly wrong or a few seconds after you stop, the area is laid out again in the background without freezing the client ('mapauto').
- **Small areas.** An area of only a few rooms is drawn on the world map instead of a tab of its own ('mapareamin').
- **The dark.** In a dark room the map shows you off the map; its exit stays unexplored, since it maps like any other once you bring a light.
- **Gates.** A magician's gate is not an exit: 'enter gate' maps the room you come out in without linking it to the room you left. A gate that always stands in the same spot can be recorded with 'maprecordmove enter gate'.
- **The game's suggestions.** The game may suggest drawing a town built by several wizards as one map; this is followed unless you say otherwise ('maphints').
- **Prompts.** A speedwalk or alias that sends several commands shows one prompt, not one per command ('mapprompts').
- **Updates.** Shortly after Mudlet starts you are told when there is a newer version ('mapupdate').
- **Maze coins.** The coin maze's own map is wiped at the next start ('mapcoins').

## The 3D map

Mudlet 5.1 has a new 3D map, still an experiment, so it is off until you switch it on. It draws the same map as the 2D one, in one of seven styles; 'diorama' looks like a model town on a board.

- **Switching it on.** lua setConfig("experiment.3dmap.modernmapper", true) or Settings, Advanced, Experiments, tick 'Modern 3D mapper'.
- **Picking a style.** Preferences, Mapper; or for example: lua setConfig("mapStyle", "diorama")
- **Floors.** Type 'mapvert stack' while you use the 3D map: each floor goes on its own level over its stairs, so up and down stand upright instead of running across the map. 'mapvert on' puts back the flat layout, which gives the better overview in 2D.
- **Other levels in 2D.** The rooms one level up and down show as faint rings, or are hidden in a Mudlet where the mapper cannot make them faint. 'maplevels on' and 'maplevels off' change it; how faint they are is the alpha channel of the colour for the upper or lower level in Preferences (255 is solid). With 'mapborders on' each area there has a dashed outline and its name, such as 'harbour below', in a lighter shade for a level above; click the name to look at that level.
- **Neighbouring areas.** Mudlet can draw the areas next to yours around its edges. This mapper keeps that off, because areas laid out one by one overlap when drawn together; 'mapstitch on' if you want it anyway.
- **Clicking.** Double-click a room to walk there and right-click for the same menu as on the 2D map.

## Moving your map

'mapexport' makes a picture to print. It does not copy your map. The map itself lives in your Mudlet profile, and Mudlet moves it:

- **To another profile of yours.** Settings, the Mapper tab, 'Copy map to other profile(s)': pick the profiles and press Copy.
- **To a file.** Settings, the Mapper tab, 'Save map...'. A backup, or something to hand to another player.
- **From a file.** Settings, the Mapper tab, 'Load map...'. This REPLACES the map in that profile; the two are not merged. Save your own first if you may want it back.
- **Joining two maps.** 'mapimport <profile>' adds what another profile's map has and this one lacks, and keeps this one's where they disagree. Bare 'mapimport' lists the profiles.

After a map is loaded or copied into a profile that is open, close and reopen that profile so the mapper reads the new map from the start.

The file carries everything: rooms, exits, the special exits you recorded, terrain, merges, folds, your marks and room notes, and the rooms speedwalks keep out of. Only the map window's size and corner belong to the profile. The receiving profile needs this package too.

A map shows where you have been. Handing one over hands over that exploring.

<!-- help:end -->

## Using it with another MUD

The GMCP handler and the `!NMAP` trigger are only adapters. The integration point is one
function:

```lua
elro.onRoom(id, fromId, dir, name, area, exits, terr)
```

| argument | |
|---|---|
| `id` | integer, stable and unique per room. The whole map is keyed on it |
| `fromId` | the room moved from, or `0` for none (login, teleport) |
| `dir` | the direction moved, e.g. `"east"`; `"none"` if there is no meaningful one |
| `name` | the room's short description |
| `area` | the server's own area name — drives which rooms share a tab |
| `exits` | comma-separated, e.g. `"east,west,up"` |
| `terr` | comma-separated terrain tokens, most specific first; may be `""` |

Call that on every move and the rest works. Nothing else in the client knows where the data
came from, so another protocol such as MSDP is a handler and a mapping of field names;
`elro.gmcp_room` in `lua/core.lua` is the GMCP one. `analysis/test_onroom.lua` drives it
exactly this way.

Two requirements on `id`: it must be stable across sessions, and it must never be **reused**
for a different room — the client treats a repeated id as the same place.

When the player is somewhere the map cannot show (the dark, a room the game keeps off the
map), call `elro.offgrid()`. On NannyMUD that is one trigger on the exact line
"A dark room."; another MUD changes only that trigger.

## Development

Lua lives in `lua/`, loaded in the order given by `lua/modules.lua`. `mapreload` re-reads them
without reinstalling the package, so an edit is one command away from being live.

```
sh tools/run-gate.sh full     # tests + the layout regression canary
sh tools/build-package.sh     # -> ElrohirMapper.mpackage (refuses if the gate is red)
```

The command reference above is written from `lua/help.lua` by `luajit tools/help_md.lua`; run it
after changing the help, and the gate fails until you do.

`DESIGN.md` is the architecture. The layout engine's own notes are in the header comments of
`lua/eqw.lua` and `lua/walk.lua`.

## License

MIT — see [LICENSE](LICENSE). The layout engine may be used in other applications, including
commercial ones, under the same licence.

Room names and other game text belong to NannyMUD and its authors and are included for use
with the game; see [NOTICE.txt](NOTICE.txt).
