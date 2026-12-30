# Changelog

What changed in each release of the mapper (ElrohirMapper), NannyBasics and NannySounds. In
the game, 'maphelp news' and 'nanny news' show the first two. Written by tools/changelog.lua
from mapper/lua/changes.lua, basics/changes.lua and nannysounds/changes.lua: edit there.

## 0.15.0 (2026-12-30)

### Mapper

- 'mapupdate' takes the newest version from Mudlet's package repository, where each version is checked before it is let in, as soon as the mapper is listed there. Until then it comes from this project's own page, as before. (`maphelp mapupdate`)
- After an update, the panes no longer hang below the window for players with buttons of their own in Mudlet's toolbar.
- Playing two characters in one Mudlet, one following the other in a party: 'mapfollow on' in the one that follows takes it through typed exits where the game leaves followers behind. Each such exit is learned the first time, and a walk of the leader's waits there for the follower. (`maphelp mapfollow`)
- A closed door in your way is opened and your step sent again, also on a walk, which then goes on. Doors that let you through are remembered and opened as a walk comes to them. They are marked on the map, red when locked. 'mapdoors off' leaves them to you, as does the box in the Options tab. (`maphelp mapdoors`)
- Mudlet's own mapper, which comes with every new profile, is switched off while this one is installed, so that the two do not work on the same map. It comes back if you remove this one.
- Removing the mapper in Mudlet's Package Manager removes its window and gives the space back at once; it used to stay until a restart, and could leave an empty strip after it. Your map is kept. 'mapupdate' also checks that a download is whole before it takes the old version out.
- A new player is offered a tutorial in the church: the map draws the way to a newbie area one room at a time, and a card says what to type in each room. Later cards show looting, healing, selling and advancing when each is needed. 'maptutorial' starts it by hand. (`maphelp maptutorial`)
- The list of colours beside the map is no longer empty until a restart when NannyBasics is installed after the mapper. (`maphelp maplegend`)
- Area borders, floor patches and the levels above and below are on from the start, the levels faint and only in a Mudlet that can make them so. What you turned off yourself stays off, and the Options tab beside the map has a box for each. (`maphelp mapborders`)
- Unexplored exits are drawn as Mudlet's own stubs again; a map that has the short lines changes over once. 'mapstubs edges' brings them back. (`maphelp mapstubs`)
- Diagonal exits that close a large loop are drawn at a true 45 degrees where the loop has room for it, and no longer at a slant. 'maprelayout all' redraws the maps you have. (`maphelp maprelayout`)
- Rooms in a square joined on the slant too, such as a market place, are drawn close together. They could end up spread three squares apart, with the lines beside them at a slant. 'maprelayout all' redraws the maps you have. (`maphelp maprelayout`)
- Far fewer parts of a map stand by themselves at its edge: one reached by a typed exit, such as 'enter mirror', is drawn near the room that leads there, with a dotted line to it, also where the map is crowded. 'maprelayout all' redraws the maps you have. (`maphelp maprelayout`)
- The coloured backdrop of an area follows its long exits too, however long they are. (`maphelp mapborders`)
- Walls that go round a yard are drawn round it: where a castle's battlements must cross the way in, they cross it at the gate and no longer behind the yard. Where we know of a balcony over such a yard, it faces the yard. 'maprelayout all' redraws the maps you have. (`maphelp maprelayout`)
- Floors no longer change sides from one session to the next: the same rooms are drawn the same way each time. 'maprelayout all' settles the maps you have. (`maphelp mapvert`)
- With 'maplevels on' and 'mapborders on', the areas on the level above and below have a faint dashed outline and a name such as 'harbour below', in a lighter shade for a level above. Click the name to look at that level. (`maphelp maplevels`)
- An exit you type as 'in' or 'out' has its dotted line to the room it leads to, like every other typed exit. Needs a Mudlet that can draw on the map. (`maphelp mapglyphs`)
- The dashed lines of two stairs next to each other no longer cross where there is room to avoid it. (`maphelp mapvert`)
- Two parts of an area joined by a recorded route of plain steps, both ways, are drawn on the same level. A cave with a way up to each could put one of them on the cave's level. (`maphelp maprecordroute`)
- The stairs up from a floor drawn on a level of its own stay beside it there, and no longer come out in the middle of the map above it. (`maphelp mapvert`)
- Exploring no longer makes the game hang for a moment: borders, floor patches and boxes are worked out in the background, and only those that changed are drawn again. (`maphelp mapborders`)
- A part of a merged area that no way joins to the rest keeps its own map when you walk into it. (`maphelp mapmerge`)
- Small areas are drawn together with the areas they lead to, up to 500 rooms on a map, so passing through a few of them no longer changes the map each time. 'mapunmerge <area>' takes one out, 'mapautomerge off' turns it off, and 'mapunmerge all' undoes your own merges so that areas join by themselves. (`maphelp mapautomerge`)
- A few rooms of the world map that lie between two areas, cut off from the rest of it, are drawn with one of those areas and no longer on a map of their own. (`maphelp mapautomerge`)
- A command that moves you a few seconds later, such as touching or drinking something, is noted as a hidden way too. Once you keep it, a walk waits there until you have been moved, and followers are taken along. (`maphelp maphidden`)
- A way the game does not report, such as crawling through a hole, is noted to the room it leads to and no longer to the one after it, and once kept the map follows you through it. One you kept before is put right the next time you walk it and take a step further. (`maphelp maphidden`)
- More floors sit beside their stairs: one with no room right there may now be up to three times as far off, on a longer dashed line, before it goes on its own level. 'maprelayout all' redraws the maps you have. (`maphelp mapvert`)
- Boxes, borders, floor patches and landmark names come back at once after you load another map or look at one with mapimport, and mapwipe keeps your settings. (`maphelp mapwipe`)
- mapmerge takes an area's name in any case and says so when your map has no such area. 'mapwin' opens the map again where it was. A label of your own is no longer taken for a landmark's name. (`maphelp mapmerge`)
- mapgoto <area> and mapnear start where the walk before them ends, and send nothing while you are off the map. mapsearch and 'mapnotes in' find an area drawn on another's map by its own name. (`maphelp mapgoto`)
- 'mapterrain off' holds after a restart, a command given while the map is being laid out is no longer lost, and an exit you delete shows as unexplored again. (`maphelp mapterrain`)
- mapgoto finds an area that is merged into another area's map, by its own name, and walks between two areas drawn on one map. (`maphelp mapgoto`)
- The pane beside the map has an Options tab: a box for each thing the map can draw, from terrain colours to area borders, how floors and unexplored exits are drawn, and what is kept for each room, each changed with a click. mapterrain and mapglyphs are now remembered. (`maphelp maplegend`)
- With 'mapvert on', a floor reached down one stair and up another is no longer drawn on top of other rooms. (`maphelp mapvert`)
- 'mapvert stack' no longer stops partway through the maps, and a map's borders, boxes and floor patches follow its rooms as soon as it is redrawn. (`maphelp mapvert`)
- mapfloors on lays a patch under each floor above or below an area's main one, blue for up and brown for down, tagged with how far, so you see which rooms make up a floor. Needs a Mudlet that can draw on the map. (`maphelp mapfloors`)
- The boxes at the ways out of an area also name the other areas drawn on that map, such as ones you merged. The other big hubs are one gold box like the world map, with nothing listed behind. On the maps of the hubs themselves the smaller boxes are gone: point at a box to read what lies behind it. Boxes keep off area names, and area names off rooms and lines. (`maphelp mapflags`)
- mapborders on lays each area on a coloured backdrop with an outline. On a map that holds several, such as an island, areas that touch differ in colour and each has its name inside, so you can see where one ends and the next begins. An area keeps its colour when others are added to the map. The backdrop grows with you as you explore; on the largest maps it waits until the map is redrawn. Needs a Mudlet that draws map overlays. (`maphelp mapborders`)
- mapflags is on unless you turn it off, so each blue arrow out of an area says where it leads. An arrow into an area with a newbie area gets a second box under the area's name, 'newbie area', and the legend says what a blue arrow is. (`maphelp mapflags`)
- The pane beside the map has a Marks tab: every mark, click its name to walk there, x to forget it, and '+ Mark this room' puts 'mapmark ' in the input line for you to type the name. With NannyBasics, the pin on the room banner starts a mark the same way. The legend's text follows the main window's font size. (`maphelp mapmark`)
- The map pane lists what its colours mean down its right side, with an X to close it; 'maplegend pane' brings it back. Transport and port are left out of the legend until the game sends them. (`maphelp maplegend`)
- A new map starts with Lars Town as the newbie booklet draws it and the streets to the places a new player needs: the church, shop, tourist office, adventurers' guild, the newbie areas and places to heal. The most important are purple, with a short word under them (Church, Shop, Guild) that you can type to walk there; the shop and church have their own colour in the middle. 'maplandmarks off' hides the words. 'mapstarter add' joins them into a map you have already. (`maphelp mapstarter`)
- Clicking a room lists each area its exits lead to and the areas behind it, as links that walk you there. With mapflags on, a world arrow's flag also names the areas only reached through the one it leads to. (`maphelp mapflags`)
- Area transitions: in a Mudlet that draws them itself, mapflags shows a box for each area a way out leads to, and the areas behind it, joined by lines, each coloured by the room it leads into, the world map as a gold box, and several portals out of one room as one list: click to view, double-click to walk there, the mouse back and forward buttons step through the areas viewed. (`maphelp mapflags`)
- An area whose rooms are not joined is drawn as a map per piece, so loose rooms no longer sit in a row above it: the largest keeps the area's name, each other one is 'area: room', and a single room is drawn on the map it leads to. The banner and the flags name the area a room belongs to, whatever map it is drawn on. Run 'maprelayout all' once to redraw the map this way. (`maphelp mapmerge`)
- A small island shared by several areas, one only a boat reaches, is drawn as one map under the area with most rooms there. 'mapmerges' lists them and 'mapunmerge <area>' takes one out. (`maphelp mapunmerge`)
- Right-click a room of a merged area and pick 'Give area its own map' to undo the merge. An area transition's right-click menu has 'Draw <area> on this map', which merges it into the map you are looking at. (`maphelp mapunmerge`)
- 'mapname <name>' names the map you are standing on, an island for one, since the game does not say what it is called. (`maphelp mapname`)
- The layout watchdog counts each area by itself, so 'maprelayout all' on a large map is no longer stopped after a minute. (`maphelp mapwd`)
- A room reached by a named way from a floor above or below is drawn beside it, where it used to be left above the map when the level under it was crowded. (`maphelp mapvert`)
- mapoverview writes a picture of the whole world: every area placed beside the doors that lead into it, with lines between the doors, and what a boat or a portal leads to in panels of its own. An area in pieces reached from different places is split, each piece where its own doors put it. 'mapoverview apart <area>' puts an area in a panel of its own by hand, 'mapoverview join <area>' puts it back; 'mapoverview index' draws every area but the world as a box. An area too big for its place is marked there and drawn in a panel. (`maphelp mapoverview`)

### NannyBasics

- 'nanny update' takes the newest version from Mudlet's package repository, where each version is checked before it is let in, as soon as NannyBasics is listed there. Until then it comes from this project's own page, as before. (`nanny help update`)
- 'nanny update' no longer updates NannySounds. It is a test version, installed and updated by hand. (`nanny help update`)
- After an update, the panes no longer hang below the window for players with buttons of their own in Mudlet's toolbar.
- Removing NannyBasics in Mudlet's Package Manager removes its panes and gives their space back at once; they used to stay until a restart, and could leave an empty strip after it. Your settings are kept. 'nanny update' also checks that a download is whole before it takes the old version out.
- 'nanny rot auto' and 'nanny tome probe' stop when the connection drops. They could go on at the login prompt.
- 'nanny gmcp' and the help page about the game's toggles are gone: the game now sends its data to every client that asks, and this package does.
- The game's text comes in colours from the start for a new player: monsters, exits, what lies in a room and how hard each hit is. Played before without colours? 'nanny xml on' gives you them; if you have your own in the game, those stay. 'nanny xml defaults off' leaves the text plain. (`nanny help xml`)
- 'nanny import <profile>' takes another profile's NannyBasics choices: your own colours, the chat tabs and filters, the banner, the strip, the panes and the sounds. It first shows what it would take; 'confirm' takes it and the profile reloads, 'all' also takes one character's state, and 'nanny import undo' puts back what was there. (`nanny help import`)
- With ElrohirMapper, the room banner has a pin: click it to give the room a name, which walks you back there when typed. On a marked room, the pin shows its names and clicking it adds another.
- Tooltips on the banner, the strip and the panes are dark, like the Tab hint, instead of the system's default.
- The damage figure on the foe's gauge no longer shows wild numbers such as -185% when you fight several foes of the same name in a row: the game's line that one died now tells it that the next is another, so the last one's kill no longer counts as a hit on it. Rates learned wrongly put themselves right after a few fights. (`nanny help vitals`)
- Experimental, for playing two characters, and still being worked on: 'nanny peek' opens a small pane with the latest lines of your other open profile, its health and spell points on top, and a line below to type commands to it, or type them on the main line and press Alt+Shift+Enter. What your own window shows too is left out, except a hit on that character. (`nanny help peek`)
- The game's pager fills the window: its 'stty rows' is set from the height of the main window, at login and when the height changes. The columns are left alone. 'nanny rows off', or the settings window, turns it off. (`nanny help rows`)
- The score card's paragon level and its bar are right again. The game had stopped sending a number they were worked out from, so the card stayed at an old level, and could show experience below zero.

## 0.14.0 (2026-12-12)

### Mapper

- maphidden lists the hidden ways you walked this session (a climb or a lever the game reports with no room to come from), each with the commands you sent, all the way through rooms the map does not show (a hall of portals); keep one as a one-way exit or forget it. Nothing is drawn until you keep it. With NannyBasics they show on the banner in the room they start from, dashed: right-click to keep or forget. (`maphelp maphidden`)
- Someone who sends you away when you talk to them ('say help') is noted as a hidden way too, and a walk through it waits until you have arrived. (`maphelp maphidden`)
- A hidden way is noted with only the commands that moved you: one whose prompt came back with no room shown (a spell in a fight, a look) is left out. (`maphelp maphidden`)
- 'maphidden block' forgets a hidden way and never notes or draws those commands from that room again, wherever they lead, for a bridge that moves. The blocks are kept with the map; 'maphidden blocked' lists them. (`maphelp maphidden`)
- maprecordroute records to the room its last step lands in. Before, a hidden step partway along ended the route in the room after it. (`maphelp maprecordroute`)
- maprecordmove also records a hidden move, one the game reports with no room to come from. (`maphelp maprecordmove`)

### NannyBasics

- 'nanny lag on' prints, after each move, how long the room took to come back, from your command leaving to the room arriving; bare 'nanny lag' gives the average and the slowest. It shows when the game is slow to build a room you enter. (`nanny help lag`)
- With the mapper, a hidden way you walked out of a room and have not kept shows on the banner and the strip in that room, as a dashed button. A click walks it; a right-click keeps it on the map, forgets it, or forgets it for good. A kept exit's right-click can also delete it for good, for a way that moves. (`nanny help banner`)
- Where a hidden way comes out, the banner shows it as a teal dashed button naming the room you came from, so you can keep or forget it there instead of going back. (`nanny help banner`)
- More than three exits that are not a direction fold into a '+N more' button on the banner and the strip; a click lists them. (`nanny help banner`)
- Tab offers a route of several commands as the room it leads to ('top of the stairs'), and typing that walks it. (`nanny help complete`)
- An exit the map keeps as several commands shows on the banner as an arrow and the room it leads to, cut to one length; hover lists the commands. (`nanny help banner`)

### NannySounds

- A place that heals keeps its own sound and has a warm hum over it, with a soft chime now and then. (`nanny sfx ambience`)
- Eating, a soft drink, something strong and magic healing each have a sound, from what your vitals say rose; other healing makes none. (`nanny sfx`)
- The credits name the right author for several sounds, and list one that was missing.

## 0.13.0 (2026-12-11)

### Mapper

- With NannyBasics, the room banner shows a room's mapmark names, and redraws at once when you add or drop a mark or a note there. (`maphelp mapmark`)
- mapdesc keeps each room's description in the map, in the game's xml mode, and 'mapdesc export' writes them all to a file with each room's area, place, name and exits. (`maphelp mapdesc`)

### NannyBasics

- With the mapper, the banner shows a 📍 for a room you have marked with mapmark, with the mark's name; hover to read them all. 'nanny banner marks off' leaves it out. (`nanny help banner`)
- The banner's notes and monsters can each be left out ('nanny banner notes off', 'nanny banner mobs off', or in the settings window), apart from the terrain chips. 'nanny banner fullnotes on' writes the notes themselves on the banner's line, as much as fits beside the room's name. (`nanny help banner`)
- NannySounds, a new package being tested, is installed by hand once; after that 'nanny update' brings its newest version along. (`nanny help update`)
- With NannySounds installed, the settings window has its choices too: the game's sounds on or off, their volume and other people's fights, fights, events, emotes, voices, echo, and the ambience and its level. (`nanny help settings`)
- Strigoi: the shadow curse's bar starts from its own line in the game, and no longer misses a cast when your spell points rose just before it went off. (`nanny help vitals`)
- The pictures behind the text, the map, the chat and the party keep their own proportions: as wide as the pane, with dark bands above and below where the pane is taller, trimmed top and bottom where it is wider. They were stretched to fit. (`nanny help backdrops`)
- A new picture behind the text: ruins under the NannyMUD banner above, a castle in the hills below, dark between them where the text goes. As wide as the text, with only the dark middle growing or shrinking to fit its height. (`nanny help backdrops`)
- The map's picture without its frame, and trimmed mostly from the bottom, so the NannyMUD banner at its top stays in view. (`nanny help backdrops`)

### NannySounds 0.10.0, for testing

- First release: sounds for the game's own cues. Hits and misses graded by how hard they land, a whole heartbeat's blows as one sound, spells, deaths, wielding and wearing, logins and emotes, each sound one of several so it does not repeat. Off until you turn it on. (`nanny sfx`)
- Voices in your own fight: you grunt as you swing and cry out when hit hard; your foe sounds like what it is, from its name (an orc guttural, a wolf bestial, a ghost ghostly). A kill is an "oof", a soft fall and a puff as it vanishes. (`nanny sfx voice`)
- An echo for the kind of place you are in: open ground, forest, a town street, mountains, indoors or a cave. (`nanny sfx reverb`)
- The sound of the place you are in, from the room's terrain: forest, open ground, swamp, river, sea, mountains, snow, desert, caves, unholy ground, a town, a shop, a single room, a large hall, a church, a dark chapel, and off the map. The forest, open ground and town also have morning, evening and night versions. Moving to another kind of place crosses the two over. (`nanny sfx ambience`)
- Coins change hands when you buy or sell in a shop.
- With several profiles open, only the one in front makes sounds.
- Its choices are in NannyBasics' settings window as well as under 'nanny sfx'. (`nanny settings`)

## 0.12.0 (2026-12-09)

### NannyBasics

- A settings window: the cog at the banner's right end opens it, as does 'Settings…' in any pane's right-click menu or 'nanny settings'. Every choice is a click, and it is kept at once. (`nanny help settings`)
- Sounds, off until you turn them on: for tells, and for each channel you pick one for (also from the tab's right-click menu). Six come with the package; 'speak it' reads the alert aloud, and your own files go in nanny_sounds. (`nanny help sound`)
- Party alerts: a member low on health, or left behind for a few seconds, can sound, colour their name in the party pane and put a line in the main window. (`nanny help settings`)
- Strigoi: the harvest's line in the strip pulses to remind you, its text and bar amber in a harvest's last minute, and a red 'harvest · not on' while none is, from guild level 16, where harvest comes. (`nanny help vitals`)
- The strip's guild card, foe card and compass rose can each be left out, from the settings window or 'nanny vitals guild|foe|rose off'; the others take their room. On a narrow strip the guild column and yours give way before the foe's gets too small to read. Its height from the start makes room for every line of the guild card. (`nanny help vitals`)
- The compass rose goes where you choose: in the strip, in the banner or nowhere, from the settings window or 'nanny rose strip|banner|off'. The banner's clock and terrain chips can be left out, and 'nanny banner buttons on' puts every exit as a button on its line. (`nanny help rose`)
- A new player starts without the score and guild panes, since the strip shows the same; any pane's right-click menu opens them. A layout that already has them keeps them. (`nanny help reset`)
- A side panel can be dragged wider: up to where the text keeps a quarter of the window, where it stopped at 60% of it.
- The party pane shows damage: what a hit took stays pale on the member's HP bar for a moment, then drains away. It can be turned off in the settings window. (`nanny help settings`)
- The pictures behind the text, the map, the chat and the party show again: the package could not find its own copies of them.

## 0.11.8 (2026-12-07)

### NannyBasics

- Strigoi: the guild bars take the game's 'next' again, now that it sends it, for where the next guild level starts; the costs 'foresee' prints still mark where your level began.
- The strip's session row under the foe is shorter: the experience gained and per hour, with the time since it began on hover, so a guild's figure on its right (the Simyarin's confidence) fits. (`nanny help vitals`)

## 0.11.7 (2026-12-07)

### NannyBasics

- The kill burst's experience text has a dark shadow, and the fight's experience at the right end of the foe's gauge is pale cyan instead of gold, so both read on the gold gauge of a healthy foe. (`nanny help fx`)
- The kill burst stays in front of the timer bars along the foot of the foe's gauge; before, a bar that redrew during the burst covered SLAIN. (`nanny help fx`)
- Strigoi: the strip shows experience per hour again, in the row under the foe; guild points per beat move to the guild's column beside the wasp. Hover your name in the strip for your race, gold, quest points and stats, which only the score card showed. (`nanny help vitals`)
- The strip's guild column is as wide as its lines need, no longer a fixed share; the foe's column gets the rest. (`nanny help vitals`)
- Strigoi: the guild pane drops what the game no longer sends: the penalty gauge and the stack row ('nanny stack' is gone with it). Its GP bar fills toward the next guild level again, at the costs 'foresee' prints, as the strip's does.
- With the mapper, right-click a purple exit (one your map learned that the room does not list) on the banner or the rose to delete it from the map, as 'mapdeledge' does. (`nanny help banner`)
- The banner's clock shows a small picture in place of the emoji: the sun rising in the morning, the sun by day, the sun setting in the evening, and at night the moon in its true phase. 'nanny banner clock' runs it through the day and the moon's phases to show them. (`nanny help banner`)
- The kill burst no longer shows a gold bar far to the right of the strip as its stars land: the XP bar's glow, which starts just left of the bar, was taken as placed from the right edge. (`nanny help fx`)
- The weight gauge is gone from the strip and the score card: the game no longer sends what you carry.
- Strigoi: the strip's thin guild bar fills toward the next guild level again. The game no longer sends what the next level costs, so the client works it out the way 'foresee' shows it, and takes the costs 'foresee' prints whenever you type it.

## 0.11.6 (2026-12-07)

### NannyBasics

- A kill plays a short burst on the foe's gauge: a flash, shards, SLAIN with the foe's name, and the experience gained, which in the strip bursts into stars that fly to your XP bar. Fleeing gets nothing. The experience shown is the kill's own, not the hits' before it; 'nanny fx trace on' prints how it was counted. 'nanny fx kill off' turns it off, 'nanny fx test' shows it. (`nanny help fx`)
- The strip shows again how much of the foe's health each round took ('-3.4%' by its name), now worked out from the experience the round gave, once a rate is learned for that foe. (`nanny help foe`)
- The foe's gauge moves with each hit again: the shape gives it to a tenth, and the experience each hit brings places it within that, at a rate learned per foe from its changes of shape. (`nanny help foe`)
- The foe's gauge counts, at its right end, the experience the fight has given so far, every hit's and the kill's, and keeps the last fight's, grey, until the next. (`nanny help fx`)
- Tab completes an exit of several commands whole, joined by your command separator ('move rocks;squeeze through gap'), where before it offered each command alone. (`nanny help complete`)

## 0.11.5 (2026-12-07)

### NannyBasics

- Strigoi: the Cooldowns card's bars are back. The game no longer says what is on cooldown, so a bar starts when you send a power and your SP drops, and runs for the length learned before; the rotation's openers skip a power on it again. (`nanny help cd`)
- The banner shows the game's clock: a card with the time, the part of the day and the weekday, tinted for the hour, under a sun or at night the moon in its phase; hover for the date, the season and the real time. (`nanny help banner`)
- Dark: the guild pane shows the runes on you and on your blade, solid balance, your blessing, the points you have to spend and those the next level needs, and when your powers are suspended.
- The guild panes follow the game's new packages: Vampire shows potence, its blood age and potency as the game words them, and BP in the header; Druid, Vikings and Vampire leave out the level, points or generation the game no longer sends, instead of showing '?'.
- Strigoi: the rotation sees a power land by the SP it spends and sends the next at the next beat; since the game stopped sending the stack it waited three beats on each and noted 'no reply'. 'You are busy.' is taken as 'too soon': the same command goes again at the next beat, so an opener such as enrage is no longer lost to it. (`nanny help rot`)
- Strigoi: the harvest bar runs from the game's lines alone, from a harvest that worked to 'The essence of the dead fades'; since the game stopped sending the harvest's bonus, the bar ended moments after it started. The harvest line names the stats it raised, read from the same lines. A harvest renewed while it is on (the fade, then a gain at once) starts the bar again without teaching its cut-short length, and the lengths learned since the game changed are forgotten once, so the next harvest teaches it afresh; 'nanny cd forget <name>' does the same for any bar. One whose end you missed (logged out meanwhile) goes a minute past its length. (`nanny help cd`)
- Strigoi: each stat card shows its step on the game's scale, from -5 for 'crippled' through 0 for 'normal' to +5 for 'exceptional', green up and red down, and a card never wraps.

## 0.11.4 (2026-12-07)

### Mapper

- The game no longer sends a room's area. A room the map knows keeps its own, and a new one takes the area of the room you came from; before, every room walked went to 'world'. A room reached by teleport or login that the map does not know still does, and so does the first room past an area's border, which takes the area you left.
- In a room whose exits the game sends as a bare list, the mapper takes them as the directions they are; before, it read them as '1', '2', and so never added the way back between two rooms.
- The mapper loads after a fresh install or a restart over a map with a named exit not yet walked; before, it stopped with an error about 'special_list'.

### NannyBasics

- The game no longer sends a room's area: the banner takes it from the mapper's map instead. (`nanny help banner`)
- The party pane asks for the game's new party package, 'Party', and fills its gauges from hit and spell points; leaving a party empties it. Before, it stayed empty since the game stopped sending the old one.
- Strigoi: the soultick and GP/hr read the game's new figures, your stats show as the words the game now sends ('crippled', 'enhanced'), and the wasp's health as a percent. The game no longer sends your stack, cooldowns, harvest or penalty, so those stay empty, and the rotation can no longer see what is on your stack.
- Alt+Enter on the main input line sends what you typed there to the chat tab you have selected, through its command ('tell bob', 'party say'), so you need not click into the chat box; the box's hint says so. (`nanny help chat tell`)
- After 'nanny update' from 0.10 the chat goes on showing messages; before, it stopped at the update until Mudlet was restarted. (`nanny help chat`)
- Strigoi: a rotation can open with several commands in order ('nanny rot open wither, bane, enrage'): a Strigoi power among them is skipped if your stack already holds it or it is on cooldown, anything else always goes out, and the list follows. Near a fight's end the rotation keeps such an opening power for the next foe: under 80% it goes out only if, at the fight's pace so far, the foe should live through half its length; and a curse still on the foe is not sent again. (`nanny help rot`)
- Haste shows as a blue chip counting down while it lasts, in a row of such chips at the foot of the vitals strip's foe column, from 'moving faster' to 'slowing down'; the first one teaches its length. The Strigoi's wither and blood bane show there too, and the Simyarin's spirit link, gone with the foe, and their circle, by its colour ('black circle'), shown while it is up; an action can break a circle at any time, so it has no countdown. Along the foot of the foe gauge one thin bar holds them all, the enrage's too, each in its colour and as long as its seconds left, the one ending soonest in front. (`nanny help vitals`)
- The Ones: a line in the vitals strip's middle column, under your guild's, with your faction and whether you are in a link, and with whom. While an enrage you jeered lasts, a red chip under the foe counts it down and a red bar drains along the foot of the foe gauge; the first one teaches its length.
- 'nanny gmcp' turns on every GMCP package the game offers you, in one go: it reads 'toggle' and sends a toggle for each one that is off, Discord's left as they are.
- Dark: a guild pane with your level and guild points, the five skills (one below 100 in amber) and how far your chant has come.
- In a room whose exits the game sends as a bare list, the banner, the rose and Tab show the real exits; before, they showed numbers (1, 2, 3) in their place. (`nanny help banner`)
- The score card and the strip leave out what the game does not send for a character (guild, race) instead of showing '?', and take the guild from the guild's own package when they can. (`nanny help vitals`)
- Alchemy: the vitals strip lists the concoctions you hold, by name and count, with how many of your slots they fill. (`nanny help vitals`)
- Simyarin: your confidence shows at the right end of the vitals strip's session row, under the foe; for Cthulhu your mythos level and sanity. (`nanny help vitals`)
- Vikings: a guild pane with your rank, skill points, each god's favour and the sacrifice it wants, Tox, respite while granted, and your viking points from 'score'; on the vitals strip your Tox as a gauge, red when sober, and your gods, gold while they hold you in the highest regard. The Vikings line talks with V. (`nanny help vitals`)
- Khorne: a guild pane with your rank and ratio, guild experience on a gauge, sacrifices in all and this session, bite, armour, hellblade and fear, and your daemon's name; on the vitals strip rank, ratio and sacrifices this session, the thin guild bar, and whether your bite is ready under the foe. The gauge fills within your rank once the client has seen the rank below end. (`nanny help vitals`)

## 0.11.3 (2026-12-07)

### NannyBasics

- The banner's pictures for the kind of place are gone, and 'nanny banner images', 'seen', 'wrong' and 'pictures' with them: the banner keeps its colour for the kind of place. The package is far smaller for it. (`nanny help banner`)

## 0.11.2 (2026-12-07)

### Mapper

- mapprofile sums the phases of each move: bare 'mapprofile' lists them, a number still prints each move that slow, and 'nanny profile' shows them beside NannyBasics' own. (`maphelp mapprofile`)
- The right-click menus of the panes stay open until you pick something or click elsewhere.

### NannyBasics

- On the vitals strip the foe's gauge is as tall as HP; under it, for every guild but the Strigoi, the session so far: experience gained, per hour, and the time. (`nanny help vitals`)
- Walking from room to room no longer lays out every pane again: the banner redraws by itself, which makes a fast speedwalk smoother. (`nanny help banner`)
- 'nanny profile on', walk, then 'nanny profile': the time NannyBasics and the mapper spend on each part, to find what makes a walk slow. (`nanny help profile`)
- The Tab hint above the input line waits for two letters before offering words. (`nanny help complete`)
- Strigoi: the count of vials of panaceum starts from none at each login instead of the last session's.
- The chat can hide what you do not want: right-click a message to hide it and every one like it in All, in its own tab or both, or every notice on its channel ('Experience points divided.'); right-click a channel to leave it out of All. A click on a message copies it. (`nanny help chat filter`)
- In the html view, press and drag to mark text down to a letter, and the release copies it; a click clears the mark. (`nanny help chat html`)
- The right-click menus of the panes and the chat stay open until you pick something or click elsewhere; before, they closed as soon as the pointer slipped off them. (`nanny help mouse`)
- A tell that comes while All is selected counts on its conversation's tab until you open it; a channel's messages under All are still in sight. (`nanny help chat`)
- A chat tab in a pane of its own has the same message box under its messages as the chat pane. (`nanny help chat`)
- The chat's messages are drawn as html, in the system's font with a little space between them; links in them open, and the wheel steps back through older ones. 'nanny chat html off' gives the plain console. (`nanny help chat html`)

## 0.11.1 (2026-12-06)

### NannyBasics

- After 'nanny update' from 0.10.0 the chat pane builds its channel list, headings and message box at once; before, they came only with a restart, and a tell found no row to show in. (`nanny help chat`)

## 0.11.0 (2026-12-06)

### Mapper

- mapshow <id> shows a room on the map without walking there, ringed until you move, and says how far it is or that no known path leads there. (`maphelp mapshow`)
- mapmobs seen off holds after a restart, and maphelp mapnotes tells of it. (`maphelp mapmobs`)
- In the game's xml mode a spell gate and a dark room are known again, so 'enter gate' records no exit. (`maphelp auto`)
- The layout watchdog no longer stays armed after a relayout that ran at once, was cancelled or failed; a minute later it used to stop another package's script. (`maphelp mapwd`)

### NannyBasics

- A banner at the top of the main window for the room you are in: area, room and number in a colour for the kind of place, the compass exits as a rose with the names of areas they lead into, gold for a room your map lacks, and icons for healing, holy and shop rooms and, with the mapper, for the room's notes and monsters seen. Pictures for the kind of place are an experiment, off from the start ('nanny banner images on'). (`nanny help banner`)
- The vitals can be shown as a strip of three columns ('nanny vitals strip'): your name, HP and SP with thin bars for level and guild progress; what your guild is doing (for the Strigoi a card per stat and the harvest with its time left); and the foe, with the Strigoi rotation and guild points per combat beat under it; exits the room does not list but your map knows show in purple, on the banner too; with the rose on the strip the banner thins to one line, its icons spelled out; each hit leaves a draining ghost on the HP or foe gauge and its number by the figures; the room's exits as a compass rose at its end ('nanny vitals rose off' takes it away). A yellow tick on the HP gauge marks your wimpy, learned from 'wimpy', 'score' or 'toggle'. The foe's health is now the game's exact figure, in both styles. (`nanny help vitals`)
- The chat pane has a new look, the only one now: channels down the left with unread counts, messages grouped under a coloured name with the time, your own lines under your name, and lines naming you marked in gold. (`nanny help chat`)
- A conversation tab per player you tell or who tells you, tells through a club's line included, listed under DIRECT MESSAGES; a box under the selected tab sends to it alone ('tell bob', 'Ex' on the explorers line, 'party say'), so a reply cannot go to the wrong player, and what you were typing stays with its tab. A line's command comes from a list, or is learned when you talk on it. The channels fold away under their heading, nothing is counted unread that is in sight, and the discord look reads in Cascadia Mono on darker greys ('nanny chat font'). (`nanny help chat tell`)
- Tab on the command line offers the room's own words first: its special exits whole, with the mapper also those it does not list ('climb mountain'), the monsters seen there, its description, and what exa, search and read answered there, kept for your next visit; the ones that fit what you are typing show just above the input line, and after 'exa ' the room's things. (`nanny help complete`)
- The ways on the exits line can be clicked to walk there, and in xml mode a monster's name, with a menu you choose ('nanny menu'). (`nanny help click`)
- In xml mode, a chat line the game wraps onto a second line loses its tag the first time too, not only from the second time on. (`nanny help xml`)
- In xml mode, game text that happens to hold a colour's name in angle brackets ('<player>') no longer colours everything after it; the next prompt ends it. (`nanny help xml`)
- In xml mode, a line with å, ä or ö (or any letter beyond plain ASCII) has its tags cut and its colours put in the right place; a closing tag after such a letter used to stay on screen, also when 'nanny encoding' had repaired the letter. (`nanny help xml`)
- In xml mode, a club whose name has a space in it ('Body Builders') has its tags cut, in the chat tabs too, and takes its own colour. (`nanny help xml`)
- Strigoi: a count of your vials of panaceum by the penalty, on the strip and the guild pane; one more for each made, one less for each quaffed, and the true count whenever you list your inventory.
- The strip is the vitals' style from the start; 'nanny vitals classic' still gives the old one. (`nanny help vitals`)
- A bar for the turkish delight on the Cooldowns card: it learns the cooldown and, from the bites you have had, how much a bite would heal now. (`nanny help delight`)
- A Strigoi power's bar can be taken off the Cooldowns card: 'nanny cd hide <name>'. (`nanny help cd`)

## 0.10.0 (2026-11-20)

### Mapper

- mapmanual (experimental) maps an area the game sends no map for, from what its rooms show, taking it to be a grid except where an exit has no way back (a dive, a fall), and joins it to the game's map where you walk in and out while learning, so speedwalks go through; mapmanual same joins two rooms a warp makes look apart. (`maphelp mapmanual`)
- mapmobs notes the monsters each room shows in the game's xml mode, and tells wanderers from rare spawns; players' pets are left out by themselves, 'mapmobs ignore' takes a '*' for any text and 'mapmobs ignore here' a whole room where players gather. (`maphelp mapmobs`)
- mapmobs seen off keeps a clicked room's monsters out of its notes line, for when you want only your own notes there. (`maphelp mapmobs`)
- mapnotes looks in one area with 'in <area>', and at monsters or your own notes alone with 'mobs' or 'notes'. (`maphelp mapnotes`)
- Clicking a room names the areas its exits lead to; mapflags puts that name at each blue arrow. (`maphelp mapflags`)
- A room's letter turns light blue while it has an unwalked up, down or named exit. (`maphelp mapglyphs`)
- maplevels and mapstitch now hold between logins. (`maphelp maplevels`)

### NannyBasics

- The game's xml mode in your own colours: 'nanny xml on' switches it, your 'colour list' is read by itself. (`nanny help xml`)
- Hits can be coloured by their damage tier, yours and those on you on two scales ('nanny xml hits on'), with the tier in front if you like ('nanny xml numbers on'); it turns the game's sound support on, since the tier comes from the sounds. (`nanny help xml`)
- In xml mode your own triggers still match and their highlights win, chat lines lose their tags, and [dangerous] is red as the game paints it. (`nanny help xml`)
- The tome bar no longer counts from a chant hours ago. (`nanny help tome`)
- nanny update says what it is doing, or why it waits. (`nanny help update`)

## 0.9.1 (2026-11-12)

### Mapper

- A room on another level no longer gets the yellow mark of a room sitting on an edge. (`maplegend`)

## 0.9.0 (2026-11-12)

### Mapper

- maphelp is one lookup: an exact command shows it in full, any other word searches. (`maphelp`)
- mapvert stack puts each floor on its own level for Mudlet's 3D map. (`maphelp mapvert`)
- Stitching and the rings of other levels are off by default. (`maphelp maplevels`)
- A spell gate is no longer recorded as an exit. (`maphelp auto`)
- mapcoins (experimental) tells a maze's identical rooms apart by dropped coins. (`maphelp mapcoins`)

### NannyBasics

- nanny help is one lookup: an exact command shows it in full, any other word searches. (`nanny help`)
- The Cooldowns card has icons for every tome spell, 'nanny tome probe' and 'nanny tome hide/show'. (`nanny help tome`)
- Strigoi power rotation. (`nanny help rot`)
- The chat re-wraps when resized, and a tab can be dragged out into its own pane and back. (`nanny help chat`)

## 0.8.5 (2026-10-30)

### Mapper

- Room notes: mapnote, mapnotes, found by mapsearch, shown for a clicked room. (`maphelp mapnote`)
- mapimport joins another profile's map into this one, with mapimport undo. (`maphelp mapimport`)

### NannyBasics

- An X on each pane's strip closes it; right-clicking a strip or bar shows closed panes again. (`nanny help mouse`)
- Mudlet's starter interface steps aside for ours.

## 0.8.4 (2026-10-27)

### Mapper

- A room can hold several marks. (`maphelp mapmark`)

### NannyBasics

- A border width set in Mudlet's preferences is kept as a margin outside the panels.
- The score card bar fills with NP within the level and turns gold past the target.
- Guild points per hour for the Strigoi.

## 0.8.3 (2026-10-16)

### Mapper

- Two layout guards no longer let a move through that crosses a loop or bends edges.

### NannyBasics

- Other players' letters are repaired whatever encoding their client sends. (`nanny help encoding`)

## 0.8.2 (2026-10-16)

### Mapper

- A named mark saves the map at once. (`maphelp mapmark`)

## 0.8.1 (2026-10-10)

### NannyBasics

- The Strigoi stack shows as chips in each power's colour. (`nanny help stack`)

## 0.8.0 (2026-10-09)

### Mapper

- maprecordroute and maprecordundo record a way through ground that cannot be mapped. (`maphelp maprecordroute`)

### NannyBasics

- Strigoi: a bar per cooldown with lengths learned in play, and icons for the powers. (`nanny help icons`)
- Druid: a barkskin bar, an Owl chat tab, the wand's stored spells and the Elder fields.
- Vampire: a guild pane, and blood in the vitals bar.

## 0.7.1 (2026-10-06)

### Mapper

- The docked map follows you again when two characters map in the same Mudlet. (`maphelp mapwin`)

### NannyBasics

- Guild panes for Druids and Alchemists.
- nanny update <file> installs a local build. (`nanny help update`)

## 0.7.0 (2026-10-05)

### Mapper

- The mapper and NannyBasics share one repository, one version and one update command. (`maphelp mapupdate`)

### NannyBasics

- NannyBasics ships as a package with one update command, shared with the mapper. (`nanny help update`)
- Score card, party and guild panes, in a layout you arrange by dragging. (`nanny help mouse`)

## 0.6.0 (2026-10-05)

### Mapper

- The map docks in a panel on the right, shared with NannyBasics' panes. (`maphelp mapwin`)

## 0.5.0 (2026-10-04)

### Mapper

- The map is drawn from the game's GMCP room data, with exits the game declares. (`maphelp setup`)
- A speedwalk shows one prompt, not one per step. (`maphelp mapprompts`)
