-- What changed, release by release: 'nanny news' shows it, and tools/changelog.lua writes
-- CHANGELOG.md from it. An item is { what changed, the help that tells more }. The top entry
-- is "next" until a release gives it a number and a date.

NannyBasics = NannyBasics or {}
NannyBasics.CHANGES = {
  { version = "next", items = {
    { "A settings window: the cog at the banner's right end opens it, as does 'Settings…' in any pane's right-click menu or 'nanny settings'. Every choice is a click, and it is kept at once.", "nanny help settings" },
    { "Sounds, off until you turn them on: for tells, and for each channel you pick one for (also from the tab's right-click menu). Six come with the package; 'speak it' reads the alert aloud, and your own files go in nanny_sounds.", "nanny help sound" },
    { "Party alerts: a member low on health, or left behind for a few seconds, can sound, colour their name in the party pane and put a line in the main window.", "nanny help settings" },
  } },
  { version = "0.11.8", date = "2026-12-07", items = {
    { "Strigoi: the guild bars take the game's 'next' again, now that it sends it, for where the next guild level starts; the costs 'foresee' prints still mark where your level began.", nil },
    { "The strip's session row under the foe is shorter: the experience gained and per hour, with the time since it began on hover, so a guild's figure on its right (the Simyarin's confidence) fits.", "nanny help vitals" },
  } },
  { version = "0.11.7", date = "2026-12-07", items = {
    { "The kill burst's experience text has a dark shadow, and the fight's experience at the right end of the foe's gauge is pale cyan instead of gold, so both read on the gold gauge of a healthy foe.", "nanny help fx" },
    { "The kill burst stays in front of the timer bars along the foot of the foe's gauge; before, a bar that redrew during the burst covered SLAIN.", "nanny help fx" },
    { "Strigoi: the strip shows experience per hour again, in the row under the foe; guild points per beat move to the guild's column beside the wasp. Hover your name in the strip for your race, gold, quest points and stats, which only the score card showed.", "nanny help vitals" },
    { "The strip's guild column is as wide as its lines need, no longer a fixed share; the foe's column gets the rest.", "nanny help vitals" },
    { "Strigoi: the guild pane drops what the game no longer sends: the penalty gauge and the stack row ('nanny stack' is gone with it). Its GP bar fills toward the next guild level again, at the costs 'foresee' prints, as the strip's does.", nil },
    { "With the mapper, right-click a purple exit (one your map learned that the room does not list) on the banner or the rose to delete it from the map, as 'mapdeledge' does.", "nanny help banner" },
    { "The banner's clock shows a small picture in place of the emoji: the sun rising in the morning, the sun by day, the sun setting in the evening, and at night the moon in its true phase. 'nanny banner clock' runs it through the day and the moon's phases to show them.", "nanny help banner" },
    { "The kill burst no longer shows a gold bar far to the right of the strip as its stars land: the XP bar's glow, which starts just left of the bar, was taken as placed from the right edge.", "nanny help fx" },
    { "The weight gauge is gone from the strip and the score card: the game no longer sends what you carry.", nil },
    { "Strigoi: the strip's thin guild bar fills toward the next guild level again. The game no longer sends what the next level costs, so the client works it out the way 'foresee' shows it, and takes the costs 'foresee' prints whenever you type it.", nil },
  } },
  { version = "0.11.6", date = "2026-12-07", items = {
    { "A kill plays a short burst on the foe's gauge: a flash, shards, SLAIN with the foe's name, and the experience gained, which in the strip bursts into stars that fly to your XP bar. Fleeing gets nothing. The experience shown is the kill's own, not the hits' before it; 'nanny fx trace on' prints how it was counted. 'nanny fx kill off' turns it off, 'nanny fx test' shows it.", "nanny help fx" },
    { "The strip shows again how much of the foe's health each round took ('-3.4%' by its name), now worked out from the experience the round gave, once a rate is learned for that foe.", "nanny help foe" },
    { "The foe's gauge moves with each hit again: the shape gives it to a tenth, and the experience each hit brings places it within that, at a rate learned per foe from its changes of shape.", "nanny help foe" },
    { "The foe's gauge counts, at its right end, the experience the fight has given so far, every hit's and the kill's, and keeps the last fight's, grey, until the next.", "nanny help fx" },
    { "Tab completes an exit of several commands whole, joined by your command separator ('move rocks;squeeze through gap'), where before it offered each command alone.", "nanny help complete" },
  } },
  { version = "0.11.5", date = "2026-12-07", items = {
    { "Strigoi: the Cooldowns card's bars are back. The game no longer says what is on cooldown, so a bar starts when you send a power and your SP drops, and runs for the length learned before; the rotation's openers skip a power on it again.", "nanny help cd" },
    { "The banner shows the game's clock: a card with the time, the part of the day and the weekday, tinted for the hour, under a sun or at night the moon in its phase; hover for the date, the season and the real time.", "nanny help banner" },
    { "Dark: the guild pane shows the runes on you and on your blade, solid balance, your blessing, the points you have to spend and those the next level needs, and when your powers are suspended.", nil },
    { "The guild panes follow the game's new packages: Vampire shows potence, its blood age and potency as the game words them, and BP in the header; Druid, Vikings and Vampire leave out the level, points or generation the game no longer sends, instead of showing '?'.", nil },
    { "Strigoi: the rotation sees a power land by the SP it spends and sends the next at the next beat; since the game stopped sending the stack it waited three beats on each and noted 'no reply'. 'You are busy.' is taken as 'too soon': the same command goes again at the next beat, so an opener such as enrage is no longer lost to it.", "nanny help rot" },
    { "Strigoi: the harvest bar runs from the game's lines alone, from a harvest that worked to 'The essence of the dead fades'; since the game stopped sending the harvest's bonus, the bar ended moments after it started. The harvest line names the stats it raised, read from the same lines. A harvest renewed while it is on (the fade, then a gain at once) starts the bar again without teaching its cut-short length, and the lengths learned since the game changed are forgotten once, so the next harvest teaches it afresh; 'nanny cd forget <name>' does the same for any bar. One whose end you missed (logged out meanwhile) goes a minute past its length.", "nanny help cd" },
    { "Strigoi: each stat card shows its step on the game's scale, from -5 for 'crippled' through 0 for 'normal' to +5 for 'exceptional', green up and red down, and a card never wraps.", nil },
  } },
  { version = "0.11.4", date = "2026-12-07", items = {
    { "The game no longer sends a room's area: the banner takes it from the mapper's map instead.", "nanny help banner" },
    { "The party pane asks for the game's new party package, 'Party', and fills its gauges from hit and spell points; leaving a party empties it. Before, it stayed empty since the game stopped sending the old one.", nil },
    { "Strigoi: the soultick and GP/hr read the game's new figures, your stats show as the words the game now sends ('crippled', 'enhanced'), and the wasp's health as a percent. The game no longer sends your stack, cooldowns, harvest or penalty, so those stay empty, and the rotation can no longer see what is on your stack.", nil },
    { "Alt+Enter on the main input line sends what you typed there to the chat tab you have selected, through its command ('tell bob', 'party say'), so you need not click into the chat box; the box's hint says so.", "nanny help chat tell" },
    { "After 'nanny update' from 0.10 the chat goes on showing messages; before, it stopped at the update until Mudlet was restarted.", "nanny help chat" },
    { "Strigoi: a rotation can open with several commands in order ('nanny rot open wither, bane, enrage'): a Strigoi power among them is skipped if your stack already holds it or it is on cooldown, anything else always goes out, and the list follows. Near a fight's end the rotation keeps such an opening power for the next foe: under 80% it goes out only if, at the fight's pace so far, the foe should live through half its length; and a curse still on the foe is not sent again.", "nanny help rot" },
    { "Haste shows as a blue chip counting down while it lasts, in a row of such chips at the foot of the vitals strip's foe column, from 'moving faster' to 'slowing down'; the first one teaches its length. The Strigoi's wither and blood bane show there too, and the Simyarin's spirit link, gone with the foe, and their circle, by its colour ('black circle'), shown while it is up; an action can break a circle at any time, so it has no countdown. Along the foot of the foe gauge one thin bar holds them all, the enrage's too, each in its colour and as long as its seconds left, the one ending soonest in front.", "nanny help vitals" },
    { "The Ones: a line in the vitals strip's middle column, under your guild's, with your faction and whether you are in a link, and with whom. While an enrage you jeered lasts, a red chip under the foe counts it down and a red bar drains along the foot of the foe gauge; the first one teaches its length.", nil },
    { "'nanny gmcp' turns on every GMCP package the game offers you, in one go: it reads 'toggle' and sends a toggle for each one that is off, Discord's left as they are.", "nanny help gmcp" },
    { "Dark: a guild pane with your level and guild points, the five skills (one below 100 in amber) and how far your chant has come.", nil },
    { "In a room whose exits the game sends as a bare list, the banner, the rose and Tab show the real exits; before, they showed numbers (1, 2, 3) in their place.", "nanny help banner" },
    { "The score card and the strip leave out what the game does not send for a character (guild, race) instead of showing '?', and take the guild from the guild's own package when they can.", "nanny help vitals" },
    { "Alchemy: the vitals strip lists the concoctions you hold, by name and count, with how many of your slots they fill.", "nanny help vitals" },
    { "Simyarin: your confidence shows at the right end of the vitals strip's session row, under the foe; for Cthulhu your mythos level and sanity.", "nanny help vitals" },
    { "Vikings: a guild pane with your rank, skill points, each god's favour and the sacrifice it wants, Tox, respite while granted, and your viking points from 'score'; on the vitals strip your Tox as a gauge, red when sober, and your gods, gold while they hold you in the highest regard. The Vikings line talks with V.", "nanny help vitals" },
    { "Khorne: a guild pane with your rank and ratio, guild experience on a gauge, sacrifices in all and this session, bite, armour, hellblade and fear, and your daemon's name; on the vitals strip rank, ratio and sacrifices this session, the thin guild bar, and whether your bite is ready under the foe. The gauge fills within your rank once the client has seen the rank below end.", "nanny help vitals" },
  } },
  { version = "0.11.3", date = "2026-12-07", items = {
    { "The banner's pictures for the kind of place are gone, and 'nanny banner images', 'seen', 'wrong' and 'pictures' with them: the banner keeps its colour for the kind of place. The package is far smaller for it.", "nanny help banner" },
  } },
  { version = "0.11.2", date = "2026-12-07", items = {
    { "On the vitals strip the foe's gauge is as tall as HP; under it, for every guild but the Strigoi, the session so far: experience gained, per hour, and the time.", "nanny help vitals" },
    { "Walking from room to room no longer lays out every pane again: the banner redraws by itself, which makes a fast speedwalk smoother.", "nanny help banner" },
    { "'nanny profile on', walk, then 'nanny profile': the time NannyBasics and the mapper spend on each part, to find what makes a walk slow.", "nanny help profile" },
    { "The Tab hint above the input line waits for two letters before offering words.", "nanny help complete" },
    { "Strigoi: the count of vials of panaceum starts from none at each login instead of the last session's.", nil },
    { "The chat can hide what you do not want: right-click a message to hide it and every one like it in All, in its own tab or both, or every notice on its channel ('Experience points divided.'); right-click a channel to leave it out of All. A click on a message copies it.", "nanny help chat filter" },
    { "In the html view, press and drag to mark text down to a letter, and the release copies it; a click clears the mark.", "nanny help chat html" },
    { "The right-click menus of the panes and the chat stay open until you pick something or click elsewhere; before, they closed as soon as the pointer slipped off them.", "nanny help mouse" },
    { "A tell that comes while All is selected counts on its conversation's tab until you open it; a channel's messages under All are still in sight.", "nanny help chat" },
    { "A chat tab in a pane of its own has the same message box under its messages as the chat pane.", "nanny help chat" },
    { "The chat's messages are drawn as html, in the system's font with a little space between them; links in them open, and the wheel steps back through older ones. 'nanny chat html off' gives the plain console.", "nanny help chat html" },
  } },
  { version = "0.11.1", date = "2026-12-06", items = {
    { "After 'nanny update' from 0.10.0 the chat pane builds its channel list, headings and message box at once; before, they came only with a restart, and a tell found no row to show in.", "nanny help chat" },
  } },
  { version = "0.11.0", date = "2026-12-06", items = {
    { "A banner at the top of the main window for the room you are in: area, room and number in a colour for the kind of place, the compass exits as a rose with the names of areas they lead into, gold for a room your map lacks, and icons for healing, holy and shop rooms and, with the mapper, for the room's notes and monsters seen. Pictures for the kind of place are an experiment, off from the start ('nanny banner images on').", "nanny help banner" },
    { "The vitals can be shown as a strip of three columns ('nanny vitals strip'): your name, HP and SP with thin bars for level and guild progress; what your guild is doing (for the Strigoi a card per stat and the harvest with its time left); and the foe, with the Strigoi rotation and guild points per combat beat under it; exits the room does not list but your map knows show in purple, on the banner too; with the rose on the strip the banner thins to one line, its icons spelled out; each hit leaves a draining ghost on the HP or foe gauge and its number by the figures; the room's exits as a compass rose at its end ('nanny vitals rose off' takes it away). A yellow tick on the HP gauge marks your wimpy, learned from 'wimpy', 'score' or 'toggle'. The foe's health is now the game's exact figure, in both styles.", "nanny help vitals" },
    { "The chat pane has a new look, the only one now: channels down the left with unread counts, messages grouped under a coloured name with the time, your own lines under your name, and lines naming you marked in gold.", "nanny help chat" },
    { "A conversation tab per player you tell or who tells you, tells through a club's line included, listed under DIRECT MESSAGES; a box under the selected tab sends to it alone ('tell bob', 'Ex' on the explorers line, 'party say'), so a reply cannot go to the wrong player, and what you were typing stays with its tab. A line's command comes from a list, or is learned when you talk on it. The channels fold away under their heading, nothing is counted unread that is in sight, and the discord look reads in Cascadia Mono on darker greys ('nanny chat font').", "nanny help chat tell" },
    { "Tab on the command line offers the room's own words first: its special exits whole, with the mapper also those it does not list ('climb mountain'), the monsters seen there, its description, and what exa, search and read answered there, kept for your next visit; the ones that fit what you are typing show just above the input line, and after 'exa ' the room's things.", "nanny help complete" },
    { "The ways on the exits line can be clicked to walk there, and in xml mode a monster's name, with a menu you choose ('nanny menu').", "nanny help click" },
    { "In xml mode, a chat line the game wraps onto a second line loses its tag the first time too, not only from the second time on.", "nanny help xml" },
    { "In xml mode, game text that happens to hold a colour's name in angle brackets ('<player>') no longer colours everything after it; the next prompt ends it.", "nanny help xml" },
    { "In xml mode, a line with å, ä or ö (or any letter beyond plain ASCII) has its tags cut and its colours put in the right place; a closing tag after such a letter used to stay on screen, also when 'nanny encoding' had repaired the letter.", "nanny help xml" },
    { "In xml mode, a club whose name has a space in it ('Body Builders') has its tags cut, in the chat tabs too, and takes its own colour.", "nanny help xml" },
    { "Strigoi: a count of your vials of panaceum by the penalty, on the strip and the guild pane; one more for each made, one less for each quaffed, and the true count whenever you list your inventory.", nil },
    { "The strip is the vitals' style from the start; 'nanny vitals classic' still gives the old one.", "nanny help vitals" },
    { "A bar for the turkish delight on the Cooldowns card: it learns the cooldown and, from the bites you have had, how much a bite would heal now.", "nanny help delight" },
    { "A Strigoi power's bar can be taken off the Cooldowns card: 'nanny cd hide <name>'.", "nanny help cd" },
  } },
  { version = "0.10.0", date = "2026-11-20", items = {
    { "The game's xml mode in your own colours: 'nanny xml on' switches it, your 'colour list' is read by itself.", "nanny help xml" },
    { "Hits can be coloured by their damage tier, yours and those on you on two scales ('nanny xml hits on'), with the tier in front if you like ('nanny xml numbers on'); it turns the game's sound support on, since the tier comes from the sounds.", "nanny help xml" },
    { "In xml mode your own triggers still match and their highlights win, chat lines lose their tags, and [dangerous] is red as the game paints it.", "nanny help xml" },
    { "The tome bar no longer counts from a chant hours ago.", "nanny help tome" },
    { "nanny update says what it is doing, or why it waits.", "nanny help update" },
  } },
  { version = "0.9.0", date = "2026-11-12", items = {
    { "nanny help is one lookup: an exact command shows it in full, any other word searches.", "nanny help" },
    { "The Cooldowns card has icons for every tome spell, 'nanny tome probe' and 'nanny tome hide/show'.", "nanny help tome" },
    { "Strigoi power rotation.", "nanny help rot" },
    { "The chat re-wraps when resized, and a tab can be dragged out into its own pane and back.", "nanny help chat" },
  } },
  { version = "0.8.5", date = "2026-10-30", items = {
    { "An X on each pane's strip closes it; right-clicking a strip or bar shows closed panes again.", "nanny help mouse" },
    { "Mudlet's starter interface steps aside for ours.", nil },
  } },
  { version = "0.8.4", date = "2026-10-27", items = {
    { "A border width set in Mudlet's preferences is kept as a margin outside the panels.", nil },
    { "The score card bar fills with NP within the level and turns gold past the target.", nil },
    { "Guild points per hour for the Strigoi.", nil },
  } },
  { version = "0.8.3", date = "2026-10-16", items = {
    { "Other players' letters are repaired whatever encoding their client sends.", "nanny help encoding" },
  } },
  { version = "0.8.1", date = "2026-10-10", items = {
    { "The Strigoi stack shows as chips in each power's colour.", "nanny help stack" },
  } },
  { version = "0.8.0", date = "2026-10-09", items = {
    { "Strigoi: a bar per cooldown with lengths learned in play, and icons for the powers.", "nanny help icons" },
    { "Druid: a barkskin bar, an Owl chat tab, the wand's stored spells and the Elder fields.", nil },
    { "Vampire: a guild pane, and blood in the vitals bar.", nil },
  } },
  { version = "0.7.1", date = "2026-10-06", items = {
    { "Guild panes for Druids and Alchemists.", nil },
    { "nanny update <file> installs a local build.", "nanny help update" },
  } },
  { version = "0.7.0", date = "2026-10-05", items = {
    { "NannyBasics ships as a package with one update command, shared with the mapper.", "nanny help update" },
    { "Score card, party and guild panes, in a layout you arrange by dragging.", "nanny help mouse" },
  } },
}
return NannyBasics.CHANGES
