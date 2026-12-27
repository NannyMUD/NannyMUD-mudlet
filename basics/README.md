# NannyBasics

A small Mudlet package for [NannyMUD](https://nannymud.lysator.liu.se/) that draws the
game's GMCP data: health and spell-point gauges, your current foe, a score card, your party,
your guild, and channel messages in a tabbed window. Separate from the map; install both if
you want both, and they share one layout.

## What you get

- **Vitals bar** under the main text: HP and SP gauges that update as you fight and heal.
  The HP bar pulses, faster and brighter the lower it gets, once you drop below 40%. Above
  them, a **foe gauge**: who you are fighting and the shape they are in.
- **Score card**: your name, level and guild, a bar that fills with your NP within your level
  (at level 19 it shows your paragon level and the free experience toward the next, counting
  the million you keep after advancing). Past the target the rest of the bar turns gold, with
  the surplus beside it. The game stops sending a target once you reach it, so NannyBasics
  remembers each one for your character in the profile: a level it never saw short shows
  plain XP. Then gauges for
  toxicity, fullness, soak and carried weight, and gold, quest points, XP per hour and stats.
- **Party pane**: one row per member with HP and SP gauges, marked when they lead, follow,
  never follow, or are elsewhere.
- **Guild pane**, for the Strigoi, druids, alchemists and vampires. For the Strigoi: guild
  level and points, guild points per hour since your last `soultick reset`, penalty, wasp, your stack,
  and your stats with the guild's changes and harvest gains shown beside each. Cooldowns have
  a card of their own, where a bar per power fills as it recharges. The game does not say how
  long a cooldown lasts, so NannyBasics times each one as you use it; until it has, the bar
  counts up instead. Each power has an icon on its bar: dark tinted symbols by default, or emoji with 'nanny icons
  emoji' ('nanny icons dark' switches back). Your stack shows each power by a short name on
  a tinted ground; 'nanny stack icons' shows it as icons instead ('nanny stack chips' back). For a druid, barkskin
  gets a bar too, timed the same way, that empties as it wears off; the spells stored in
  your wand are listed with it, an Elder sees guild experience and place in the header,
  and what your owl reports gets a chat tab of its own. A vampire is sent no HP
  or SP, so its blood takes the whole vitals bar, and the pane shows generation, potency,
  age, veil, celerity and your vampire toggles. The vampire pane is built from the game's
  help and has not met a live vampire yet: if something looks wrong, send the
  `Guild.Vampire` line from `nanny log`.
- **Strigoi power rotation**: on the guild pane, a strip that sends the powers you listed, one
  at a time, only while you have a foe. See [Rotation](#rotation).
- **Cooldowns card**: a bar per cooldown, for the Strigoi's powers and for spells from the tome
  of spells, with the spell you have stored. See [Cooldowns](#cooldowns).
- **Chat pane**: one tab per channel, plus an "All" tab. A tab that gets a message while you
  are reading another one lights up.
- **GMCP log**, hidden by default (`nanny log`), for seeing the raw data.

## Install

Download `NannyBasics.mpackage` from the newest
[release](https://github.com/NannyMUD/NannyMUD-mudlet/releases/latest) and drag it onto the
Mudlet window. The same release has the map, `ElrohirMapper.mpackage`; drag both in together if
you want both.

**Updating.** When a newer release is out, you are told so shortly after Mudlet starts. Type
`nanny update`: it downloads the new package and swaps it in, and the map too if you have it.
If the download fails nothing is changed. Your layout is kept.

Then, in the game, switch on what you want: [In the game](#in-the-game) lists the toggles, and
each one is remembered when you log in again.

## Layout

The panes sit in a panel beside the text, by default in two columns under the map if you use
[the mapper](../mapper), with the vitals bar along the bottom.

[Dragging and clicking](#dragging-and-clicking) says how to move, resize and close them.

Newer Mudlet puts a starter interface of its own into new profiles, with a second map, chat and
bars. NannyBasics asks it to step aside the first time it loads; `baseui show` brings it back if
you prefer it.

<!-- help:begin (written by help_md.lua from nannybasics.lua: edit there) -->
## Commands

In Mudlet, `nanny help` lists these, `nanny help <command>` shows one in full and `nanny help <word>` finds every entry that mentions the word.

### Panes and layout

- **`nanny place <pane> <cell>`** Move a pane to a cell, the same as dragging it by its title strip. Bare 'nanny place' lists the cells; 'nanny layout' says where each pane is now.
- **`nanny hide <pane>`** Close a pane, the same as the X on its title strip. The panes: vitals, chat, score, cooldowns, party, guild and log.
- **`nanny show <pane>`** Bring a closed pane back, the same as its entry in the right-click menu of any strip or bar.
- **`nanny layout`** Where each pane is, and whether the GMCP log is shown.
- **`nanny gmcp`** Reads the game's 'toggle' list and turns on each GMCP package that is off: gmcp itself, vitals, foe, status, group, room, channels, and the gmcp of any guild or club listed there (prophets). Discord's two are left as they are. A guild whose toggle the list does not show is tried as 'toggle <guild> gmcp', but only while no guild package has come yet, since a toggle that is already on would turn off.
- **`nanny lag [on|off]`** 'on' prints, after each move, the time from your command leaving to the new room arriving, in milliseconds: '[north: 85 ms]'. A speedwalk's moves are timed one by one. This is mostly the game's side and the network: a room the game has to build the first time you enter it shows here, and NannyBasics' own share is under 'nanny profile'. Bare, the number of moves, the average and the slowest; 'off' stops. Lasts until you restart.
- **`nanny profile [on|off]`** 'on' starts timing what NannyBasics does: the banner, the strip, the Tab words, the chat, the xml mode and the layout of the panes. Walk or speedwalk, then bare 'nanny profile' lists each with its calls, total, average and longest time in milliseconds, the most costly first; a row includes what it calls. 'off' stops. With the mapper, its phases of each move are listed too, as map.*, map.total being a move's whole.
- **`nanny chat`** The chat pane lists the channels down the left, each with a count of the messages you have not seen (none for what is in sight: everything under All, your own lines), and groups messages under who said them: a coloured name with the verb, the channel under All, and the time, then each line under it, until someone else speaks or five minutes pass. What you say, tell, whisper and shout shows under your name, and a line that names you is marked in gold. See 'nanny chat tell', 'nanny chat cmd', 'nanny chat font' and 'nanny chat split'.
- **`nanny chat tell <name>`** Each player you tell or who tells you gets a tab of their own, '@Bob', instead of one tab for every tell, listed under DIRECT MESSAGES. Selected, the tab has a box under its messages ('Message @Bob'): what you type there is told to that player and nobody else, and what you were typing stays with its tab when you switch, so a reply cannot go to the wrong one. Alt+Enter on the main input line sends what you typed there to the selected tab the same way, without leaving the main line. A tell you send brings its conversation to the front; one to you opens it with a count but leaves you where you are. A tell through a club's line ('[AS] Bob tells you: ..') goes to the conversation too. Once you have told the client the line's command ('nanny chat cmd <line tab> AS'), the conversation answers the same way ('ASto bob ..') until a plain tell comes; until then it answers with a plain tell. The game sends nothing back for a tell through a line, so what you typed shows from the client. Click CHANNELS to fold the channels away: All and the conversations stay, and a channel shows again while it has messages you have not seen. 'nanny chat tell <name>' opens one before anyone has spoken; right-click a conversation, or 'nanny chat close <name>', to close it until the next tell. Every other tab but All has the box too, see 'nanny chat cmd'; a tab in a pane of its own has an input line of its own.
- **`nanny chat cmd <tab> <command>|off`** What you type in a chat tab's own input line goes out with the tab's command in front: 'say' in the say tab, 'shout' in the shout tab, for the clubs' lines their own commands ('Ex' for the explorers, 'TC' for treasure), and for a line it does not know the word in its tag, so the [AS] tab sends 'AS <text>'. It also learns from use: talk on a line once from the main input ('combat hi') and when your words come back on the line, that command is kept, also for answering tells that came through the line. Where it is still wrong, 'nanny chat cmd <tab> <command>' sets it; 'off' takes the line away. Bare 'nanny chat cmd <tab>' says what it sends now, and bare 'nanny chat cmd' lists every command learned or set, to pass on for the package's list. Remembered across restarts.
- **`nanny chat font <name>|default`** The chat sets its messages in a clean monospace font, the first you have of Cascadia Mono, JetBrains Mono and Consolas, and its channel list and box in the system's own (Segoe UI on Windows). 'nanny chat font <name>' picks another for the messages, any case, and names close ones when it finds none; 'default' goes back. Mudlet sets console text in cells of one width, so a font that is not monospace looks broken up there. Remembered across restarts.
- **`nanny chat html [on|off]`** The messages are drawn as html, in the system's font with a little space between messages; links in them open. The mouse wheel steps back through older ones and forward again; there is no scrollbar. Press and drag to mark text, down to a letter; the release copies it, and across several messages each comes as a line with the time and who said it. A click clears the mark. A right-click copies what is shown or all the tab keeps, or shows the console, where Mudlet's own right-click menu copies what you select there, until a click on a tab. 'off' shows the plain console instead, which keeps every message all the while; 'on' goes back. On from the start; remembered across restarts.
- **`nanny chat filter [del <n>]`** Right-click a message for a menu: copy it, or hide it and every one like it (the same words from the same speaker, any numbers in them) in All, in its own tab, or in both; a click on a message copies it. A notice, a line on a channel nobody says ('Experience points divided.'), also offers to hide every notice on that channel. Right-click a channel in the list to leave it out of All ('nanny chat all <channel> off|on' does the same) or hide its notices. Hidden messages leave the tabs at once and are not counted unread. Bare, 'nanny chat filter' lists what is hidden, numbered; 'del <n>' takes one away, and what comes after shows again. In the html view a right-click offers the newest messages shown to pick from. Remembered across restarts.
- **`nanny chat split|join <tab>`** 'split' gives a chat tab a pane of its own, which you place like any other pane; 'join' puts it back among the tabs. The same by mouse: drag a tab out of the tab bar, or right-click it for 'Own pane'; drag the pane's strip onto the chat pane, or right-click the strip for 'Back into Chat'. Its messages still show under All. Remembered across restarts.
- **`nanny reset`** Put every pane back in its default place and size, closed ones too. The score and guild panes go back to closed, as they start for a new player; a pane's right-click menu opens them.
- **`nanny off`** Hide the whole panel, map and panes, so the text has the whole window: for a second session in MultiView. It stays off across restarts of this profile until 'nanny on'.
- **`nanny on`** Bring the panel back after 'nanny off'.

### Screen

- **`nanny rows [on|off]`** The game shows long texts a page at a time, as many rows as its 'stty rows' says. This sets that from the height of the main window, at login and when the height changes, while an ordinary prompt waits. On from the start; 'nanny rows off' leaves the rows as they are, for you to set with 'stty rows <number>'. The columns are never touched. Bare, the rows now. The settings window has the same choice.
- **`nanny backdrops [on|off]`** A painted picture behind the chat's messages (a hall with a fireplace and a writing desk) and one behind the party (a campfire under a ruined arch), dark enough that the text stays easy to read. On from the start; 'nanny backdrops off' goes back to plain backgrounds.
- **`nanny glow [off|on|<0 to 2>]`** On a Mudlet that can make labels glow, the panel's small labels (the chat tabs, the pane headers, the banner, the timers) glow softly in their own colours, to match a main window drawn with bloom. 'nanny glow 1' is stronger, 'nanny glow off' turns it off; it starts at 0.7. On any other Mudlet the command only says it cannot.
- **`nanny banner [on|off|time|ping|chips|marks|notes|fullnotes|mobs|buttons on|off|clock [off]]`** A strip at the top of the main window for the room you are in: the area, the room's name and number in a colour for the kind of place, an icon for a healing, holy, unholy or shop room, and the exits. The compass exits form a rose, with a caption beside it naming the area for each one that leaves it; up, down and the rest are buttons beside it. A gold exit leads to a room your map does not have yet, a blue one into another area. With the mapper, an exit the room does not list but your map has learned ('enter tent', 'climb mountain') shows in purple; a click sends its command, or each of them, and a right-click offers to delete it from the map, when the map learned it wrong. With the mapper, an icon also shows the room's notes and one the monsters seen there (hover to read them). While the vitals strip shows the compass rose ('nanny vitals rose on') the banner is a single thin line without exits, and each icon also says what it stands for: the first note, the first monster seen. At the right end, a cog that opens the settings ('nanny settings'), and the game's clock with a picture of the sun at dawn, by day and at dusk, and of the moon in its phase at night. 'nanny banner clock' runs the clock through the day and the moon's phases to show the pictures; 'nanny banner clock night half moon, waning' holds one, 'nanny banner clock off' goes back to the game's time. 'nanny banner ping on' adds the network latency beside the clock, Mudlet's own measure from a command to the game's reply, for when Mudlet's corner display is hidden; 'ping off' takes it away. 'time', 'chips', 'marks', 'notes' and 'mobs' with on or off show or leave out the clock, the terrain chips, the room's marks (from mapmark), the notes and the monsters, on from the start; 'fullnotes on' writes the notes themselves on the banner's line, as much as fits beside the room's name, off from the start; 'buttons on' puts every exit as a button on the banner's line, also while the compass rose is in the strip, off from the start. The compass rose is in one place, chosen with 'nanny rose strip|banner|off' or in the settings window: in the strip from the start, and while it is not in the banner, the banner is one line. The banner is on from the start, the latency off.
- **`nanny rose [strip|banner|off]`** The room's exits as a compass you click, with up, down and the others beside it, in one place: the strip's right end (from the start), the banner, or nowhere. Bare, where it is now. The settings window has the same choice.
- **`nanny vitals [classic|strip|guild|foe|rose on|off]`** 'classic' is the foe's gauge over HP and SP side by side. 'strip' is three columns: you (name, level and guild with the body gauges beside them, and on hover your race, gold, quest points and stats; HP and SP, a thin bar for your progress to the next level and one for your guild's), your guild (what it is doing now: for the Strigoi the wasp and guild points per combat beat, a card per stat with the guild's change to it, and while a harvest is on, what it gave and a thin bar counting it down), and the foe's name and health on a gauge as tall as HP; under it for the Strigoi a row with the rotation (click it as on the guild pane) and experience per hour this session, for anyone else the session so far: experience gained and per hour, and on hover the time since it was first seen. Hover a thin bar for its figures. A hit leaves a pale ghost on the HP or foe gauge, from the new level to the old, which then drains away, and the change shows by the figures, summed while hits come close together. 'rose on' adds the room's exits to the strip's right end as a compass rose you click to walk, coloured as on the banner, with up, down and others beside it, a blue caption naming the area for each exit that leaves it and a purple one for each special exit ('enter', or with the mapper one the room does not list but your map knows, such as 'enter tent'), in a space of its own so the strip does not shift from room to room; on from the start, 'rose off' takes it away. 'guild off' and 'foe off' leave those cards out of the strip, and the others take their room; both on from the start, and the settings window has a check for each card. In both styles a yellow tick on the HP gauge marks where your wimpy makes you flee, learned whenever you type 'wimpy', 'score' or 'toggle'. Bare, the style in use. The strip from the start.
- **`nanny complete [on|off|forget [all]]`** Tab on the command line completes the word you are typing from the game's recent text; this puts the room's own words first. They are: exits the room has besides the compass ones, and with the mapper those it does not list but your map knows, whole ('cl' and Tab gives 'climb mountain'); the monsters your map has seen there; the words of the room's description; and what your exa, look at, search and read answered there, which the room keeps for your next visit, with the thing you looked at. The room's words that fit what you are typing show in a small box at the bottom right of the text, just above the input line, exits first; after exa, look at, search, get and the like with nothing typed yet, it lists the room's things, what looking found first. Mudlet's own Tab goes through them in an order of its own. Common words such as 'there' and 'obvious' are never offered. Bare, whether it is on and the words for this room. 'forget' clears what looking found here, 'forget all' everywhere. On from the start.
- **`nanny click [on|off]`** Each way on the exits line is a link that walks there. In the game's xml mode a monster is one too: a left click runs the first command of its menu, a right click shows the whole menu ('nanny menu'). On from the start.
- **`nanny menu [monster <command>, ... | default]`** Bare, the menus. 'nanny menu monster look at $, kill $, consider $' sets the monster menu: the first command is the left click, $ is the monster, and a command without $ gets it at the end. 'default' goes back to look and kill.

### Settings and alerts

- **`nanny import [<profile> [all] [confirm] | undo]`** Bare, the profiles that have NannyBasics settings. With a profile, what it would take, changing nothing: your own colours and colour switches, the chat tabs, filters and font, the banner, the strip, the panes, the clicks and menus and the sounds. The game's colour list stays this character's own. 'confirm' takes them and reloads the profile, so the choices show at once. 'all' also takes one character's state: the rotation, the tome, cooldowns, levels and foe notes. 'nanny import undo' puts back what was there before the last import. Copying the files by hand works only while the profile is closed: a running one writes its own back.
- **`nanny settings [party]`** A window of its own for the sounds, the party alerts and the strip's cards, each choice a click: [✓] turns one on or off, ‹ and › step through the sounds, ▶ plays one, [−] and [+] change a number. The cog at the banner's right end opens it, and so does 'Settings…' in the right-click menu of any pane's strip; close it when done. Each change is kept at once. 'party' puts the party alerts first, as 'Party alerts…' in the party pane's menu does. The party alerts: a member under a share of their health (30% from the start) warns once, and again only after they climb well above it; a member who is no longer in your room after a few seconds (3 from the start, as a follower arrives a beat after the leader) is left behind, unless they never follow. Each can sound, colour the member's name in the party pane while it lasts (red for low, amber for behind) and put a line in the main window. 'Show damage on their HP bars', on from the start, leaves what a hit took pale on the member's bar for a moment before it drains away. The strip's cards: the guild card, the foe card and the compass rose can each be left out, as 'nanny vitals' does.
- **`nanny sound [on|off|test <name>]`** Off from the start. Once on, tells sound; a channel sounds only once you pick a sound for it, in the settings or from its tab's right-click menu ('Sound: ▸', which also turns sounds on). The sounds: ping, chime, bell, knock, alarm and drop, which come with the package; 'speak it', which has Mudlet read the alert aloud ('Tell from Bob'); and your own .wav, .mp3 and .ogg files, put in the folder nanny_sounds in your profile's folder. The same alert sounds at most once every two seconds, and nothing sounds for your own messages or for ones the chat hides. Bare, the settings window.

### The game's data

- **`nanny`** Which kinds of data the game has sent so far, and how often. A pane that stays empty usually needs its toggle in the game: 'nanny help game' lists them.
- **`nanny log`** Show or hide the GMCP log, the raw data as it arrives. Hidden by default.
- **`nanny hello`** Ask the game again for every kind of data NannyBasics reads; useful after a toggle in the game.
- **`nanny encoding [on|off]`** Players' text reaches you in whatever encoding their own client uses, so some players' letters come out wrong. With this on, the game is read as Latin-1, which keeps every byte, and UTF-8 and Windows text is turned back into the right letters; what you type goes out as Latin-1. On from the start; 'off' puts back the encoding your profile had before.

### Guilds

- **`nanny rot [set|use|del|off|key|auto|go|bind|open|trace]`** For the Strigoi: repeating a power costs you, so you mix several. Bare, your lists, the mode and the commands. 'set <name> <power>, <power>, ...' saves a list, written exactly as you would type the powers, and picks it; 'use <name>' picks one, 'del <name>' deletes one. 'off', 'key' and 'auto' set the mode: stopped, one power each time you press, or on its own. 'go' sends the next power in key mode, and 'bind <key>' puts that on a key such as F5 ('bind off' removes it). 'open <power>' starts each new fight with that power ('open off' stops). 'trace' prints every send, landing and refusal, or stops. It needs the foe gauge and the guild pane, and nothing goes out without a foe.
- **`nanny news [all|version]`** Bare, what is not released yet and what the latest release brought, each with the help that tells more. 'all' lists every release, a version number one of them.
- **`nanny xml [on|off [ansi|plain]|hits on|mine|off|numbers on|off|defaults on|off|colour <class> <colour> [on <colour>]|colours]`** 'on' and 'off' switch the game's xml mode; off goes back to the game's colours, or with 'off plain' to plain text without any, which is remembered ('off ansi' undoes it). The mode marks what each piece of text is; the client cuts the marks and colours the text in your own colours, read from the game's 'colour list' each time the mode comes on. If you set none you get a built-in set of colours, with the hits coloured too; 'defaults off' leaves the text plain, and 'defaults on' also uses that set where your own list says nothing. A new player gets the mode and these colours by themselves. 'hits on' colours each hit by its damage tier, yours on a warm scale and those on you on a cool one, 'hits mine' only yours; off if you have colours of your own, since it paints over your attack colour. 'numbers on' also puts the tier in front of the hit. 'colour say gold' gives a class a colour of your own over the game's: any Mudlet colour name (showColors() lists them) or #rrggbb, 'on <colour>' for a background, 'reset' to undo; 'colours' lists yours. Bare, where it all stands. 'nanny help xml' explains more.
- **`nanny tome [probe|hide|show|relearn|forget] [spell]`** Bare, the spell you have stored and what the Cooldowns card has learned about each spell's cooldown. 'probe <spell>' learns a cooldown for you: after each release the spell is chanted every few seconds until a chant works, never while a spell is stored, and the game's refusals are hidden; it stops by itself once the cooldown is known, 'probe off' stops it at once. 'hide <spell>' hides a bar and keeps what was learned, 'show <spell>' brings it back. 'relearn' (or 'relearn <spell>') after something shortened your cooldowns: the bar says maybe from the release, and a few early tries find the new length. 'forget <spell>' wipes what was learned about a spell.
- **`nanny cd [hide|show|forget] [name]`** 'hide <name>' takes a Strigoi power or buff off the Cooldowns card, named as its bar shows it ('nanny cd hide prescience'); its timing is still learned. 'show <name>' brings it back. 'forget <name>' drops the length learned for it, so the next one teaches it afresh ('nanny cd forget harvest'). Bare, the bars hidden. Tome spells and the turkish delight have their own: 'nanny tome hide', 'nanny delight hide'.
- **`nanny foe [forget [name|all]]`** The game sends only the foe's shape, which is its health to a tenth: undamaged from 90%, superior from 80%, down to deplorable under 10%. Each hit's experience is a fixed share of the foe's health, one rate while the foe has more than half its experience and another after, so the experience since the shape last changed, at the rate learned from the shapes before, places it within the shape's band, and the gauge moves with each hit. In the strip, the share of its health each round took shows by the foe's name ('-3.4%'), the round's hits, spells and helpers summed, once a rate is known. It never leaves the shape's band, so it is at most a tenth wrong, and each new shape sets it right. The rates are kept by the foe's name, so the next fight with the same foe is smooth from the first hit. Bare, the foe's figure and rates; 'forget' drops the foe's (or one named), 'forget all' every one. If the game sends the foe's health, that is shown instead.
- **`nanny fx [kill on|off|trace on|off|test [xp]]`** When your foe leaves the fight and your experience rises at that moment, it was a kill. Each hit gives experience too, so the kill's is only what came as the foe left and in the second and a half after: the foe's gauge flashes white to gold, shards fly off it, SLAIN swells over it with the foe's name, and the experience gained pops up by it; in the strip style it bursts into stars that fly to your XP bar, which glows as they land; the more experience, the bigger the stars. A fight that ends any other way, such as fleeing, gets nothing. At the right end of the foe's gauge, in the strip, the experience the fight has given so far counts up, the kill's included; once it is over it stays, grey, as the last fight's until the next one gives some. 'kill off' and 'kill on' turn it off and on. 'trace on' prints each experience gain, the foe leaving, and what was counted as the kill beside the whole fight's, until 'trace off' or the next start. 'test' plays it once, 'test 50000' as for that much experience. Bare, whether it is on. On from the start.
- **`nanny delight [hide|show|forget]`** The Cooldowns card shows a bar for the turkish delight once you have eaten it: its cooldown, learned from when the game refuses a bite and when one works, and how much a bite would heal now. Each bite's heal is read off your HP and SP, which it raises alike; when both end up full it is only a floor. A bite heals more the longer you waited, so the guess comes from the bites you have had. Nothing is ever eaten for you. Bare, what has been learned and the last bites. 'hide' and 'show' the bar, 'forget' wipes it all.
- **`nanny icons [art|dark|emoji]`** The icons on the cooldown bars, the Strigoi's powers and the tome's spells alike: painted pictures (art, the default), dark symbols, or emoji. A spell with no picture of its own keeps its emoji.

### The package

- **`nanny help [command or word]`** Bare, this list. 'nanny help <command>' gives that command in full ('nanny help rot'); any other word lists every command and page that mentions it. The pages: 'nanny help mouse' (what dragging and clicking do), 'nanny help game' (the toggles in the game) and 'nanny help xml' (the game's xml mode and your colours).
- **`nanny update [file]`** Download the newest release and swap it in, the map too if you have it, and NannySounds after it once you have installed that by hand. If the download fails nothing is changed; your layout is kept. With a file, install that package file instead. Shortly after Mudlet starts you are told when a release is out.
- **`nanny src [path|off]`** For development: load nannybasics.lua from this path instead of the package's own copy, so 'nanny reload' picks up edits; 'off' goes back to the built-in copy from the next start.
- **`nanny reload`** Load the file set with 'nanny src' again.

## Dragging and clicking

- **Moving a pane.** Drag a pane by its title strip: onto another pane to stack with it, near a pane's edge to split that space, or to an empty edge of the window to open a panel there.
- **Resizing.** Drag the thin bars between panes, and at a panel's inner edge.
- **Closing.** The X at the right end of a title strip closes that pane. Right-click any strip or bar for a menu that shows closed panes again or resets the layout.
- **Chat tabs.** Drag a tab out of the chat's tab bar to give it a pane of its own, placed where you drop it; right-clicking the tab does the same. Drag that pane's strip back onto the chat pane, or right-click the strip, to put it back among the tabs.
- **The rotation strip.** On the Strigoi guild pane, left click steps the mode, right click picks the next list.

Sizes, places and closed panes are remembered across restarts.

## In the game

The game sends each kind of data only to players who ask. Each toggle is typed in the game and remembered when you log in again.

- `toggle gmcp`: GMCP itself; Mudlet has it on by default.
- `toggle gmcp vitals`: The HP and SP gauges and the body gauges.
- `toggle gmcp foe`: The foe gauge.
- `toggle gmcp channels`: The chat pane.
- `toggle gmcp status`: The score card.
- `toggle gmcp group`: The party pane.
- `toggle gmcp discord`: Discord status from your client.
- `toggle strigoi gmcp`: The guild pane, for the Strigoi.
- `toggle druids gmcp`: The guild pane, for druids.
- `toggle vampires gmcp`: The guild pane and your blood, for vampires.

<!-- help:end -->

## Rotation

For the Strigoi: repeating a power costs you, so you mix several. Write the commands yourself,
exactly as you would type them, and save as many lists as you like:

```
nanny rot                                     your lists, the mode, and this help
nanny rot set burn umbra, embrace, wildbound ghostveil
nanny rot use burn                            pick a list
nanny rot del burn                            delete one
nanny rot off | key | auto                    stopped, one power per press, or on its own
nanny rot go                                  send the next power, in key mode
nanny rot bind F5                             the same on a key ('nanny rot bind off' removes it)
nanny rot open wither, bane, enrage           start each fight with these ('nanny rot open off' stops)
nanny rot trace                               print every send, landing and refusal, or stop
```

The strip on the guild pane shows the mode, the list and the next power. Left click steps the
mode, right click the list. It needs the foe gauge and the guild pane on (`toggle gmcp foe`,
`toggle strigoi gmcp`), and nothing goes out without a foe.

A power counts as used when it shows up in your stack, and the next one goes out then. The game
updates the stack about one round late, so a power is only given up on after three updates. If
the game refuses a power, because it is on cooldown or you are out of spell points, the line
is hidden and the next power is tried at once. Refused for being too soon, the same power is
tried again a few times. The game says the same thing in a room without magic, so if every
power in the list is refused that way, the strip says "blocked", the line is shown again, and
only one try goes out every ten seconds until a power works or your foe changes.

Openers belong to the rotation that is picked when you set them. They go out in their order when
you get a new foe, before the list, and do not move your place in it. A Strigoi power among them
is skipped if your stack already holds it or its cooldown is running; anything else (enrage) always goes out, and the next
follows at the next update. A Strigoi power that is also an opener (wither, bane) is kept for the
next foe when this one is under 80% and, at the pace the fight has gone so far, will not live
through half of it; in a slow fight it still goes out. Until the client has learned how long it
lasts, it is kept under 80% alone. A power whose chip still runs on the foe is not sent again. A new foe
is one with another name: the next of several guards with the same name does not count unless
the fight stopped in between.

You can still type powers yourself during a fight. Whichever reaches the game first goes off,
and the rotation carries on a round later.

## Cooldowns

A card with a bar for each cooldown: the Strigoi's powers, and spells chanted from the tome of
spells. For the Strigoi, harvest's bonus to your stats gets a bar while it lasts, its length
learned the same way as a cooldown's, from the game's line when a harvest works to its line
when the power fades. A second harvest starts the bar again. For the
tome it also shows the spell you have stored. Not every tome spell has a
cooldown, so a spell gets a bar the first time the game refuses it as too soon, named by the word
you chant. The cooldown starts when you release the spell, not when you chant it.

The game does not say how long a cooldown lasts or when it ends, so the card learns from what you
do. A chant refused as too soon shows the cooldown is longer than the time since you released the
spell; a chant that works shows it is no longer than that. A refusal is free, so to learn a spell
quickly, release it and try again every few seconds, or let `nanny tome probe <spell>` do that
for you: after each release it chants the spell every three seconds until a chant works, hides
the refusals, never chants while a spell is stored, and stops once the cooldown is known.
Until the two limits are within five
seconds of each other the bar says "maybe"; after that it is a plain countdown. If a spell is refused after its limit, something changed its length, and it is learned
again.

A cooldown that got shorter cannot show itself that way, since you have no reason to try early.
After learning something that shortens cooldowns, `nanny tome relearn` (or `nanny tome relearn
<spell>`) makes the bar say "maybe" from the release, and a few tries find the new length.

`nanny tome` lists what has been learned. `nanny tome hide <spell>` hides a bar you do not want
and keeps what was learned, `nanny tome show <spell>` brings it back, and `nanny tome forget
<spell>` wipes what was learned. The word
has to reach Mudlet as `chant <word>`, typed or from a Mudlet alias: a spell chanted through an
in-game alias is stored without a name and gets no bar.

## Development

The package is built from `nannybasics.lua` and `border.lua` by `build.py`:

```
python build.py        # -> NannyBasics.mpackage
```

`border.lua` is the layout coordinator. The mapper carries an identical copy, and whichever
copy has the higher `REV` runs, whatever order the packages load in. Raise `REV` whenever the
file changes, and only ever add to what it offers: older packages keep calling it.

While developing, `nanny src <path to your checkout's basics/nannybasics.lua>` makes the
package load that file instead of its built-in copy, so `nanny reload` picks up edits without
reinstalling; `nanny src off` goes back to the built-in copy. Tests:
`luajit basics/tests/test_<name>.lua` for each file in `tests/`.

The command reference above is written from the help tables in `nannybasics.lua` by
`luajit basics/help_md.lua`; run it after changing them, and `tests/test_help.lua` fails until
you do.

## License

MIT — see [LICENSE](LICENSE).

The banner clock's sun and moon pictures in `art/clock/` are drawn from
[Weather Icons](https://github.com/erikflowers/weather-icons) by Erik Flowers and Lukas Bischoff,
under the SIL Open Font License 1.1 — see [art/clock/OFL.txt](art/clock/OFL.txt).
