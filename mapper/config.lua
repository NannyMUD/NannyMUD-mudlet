mpackage = "ElrohirMapper"
title = "A map of NannyMUD that lays itself out as you walk"
description = [[# ElrohirMapper

A map of [NannyMUD](https://nannymud.lysator.liu.se/) that draws itself while you walk, and works
out where everything goes. Install it and take a step; there is nothing to set up.

## The layout engine

NannyMUD sends rooms and exits but no positions. A mapper that puts each new room one step from the
last soon has rooms on top of each other, so ElrohirMapper solves each area as a whole:

- It finds the loops in an area and stretches corridors until they close.
- Where the exits cannot be true on a flat grid, it looks for the one that does least harm to bend,
  and keeps the rest straight.
- Towers and cellars are laid out as floors of their own, beside the stairs that lead to them.
- Every new room can change the picture, so the area is solved again as you explore. That happens in
  the background, in small slices, while you go on playing. It is tested on a map of over 900 rooms.

## Getting about

- **Double-click a room to walk there**, through typed exits like `enter gate` too. Closed doors on
  the way are opened.
- **Walk by name:** mark a room with `mapmark bank`, then type `bank`. `mapgoto` finds the nearest
  room of an area.
- **Stay out of trouble:** `mapavoid` keeps walks out of a room for good.
- **Play two characters:** one can follow the other through exits where the game leaves it behind.

## What the map keeps

- Areas in their own colours with their names, rooms coloured by terrain, and the floors above and
  below shown faintly under your own.
- Notes on rooms, the monsters seen in each, and a search through all of it.
- `mapexport` writes an area as a clean picture to print or put on a wiki. `mapoverview` does the
  same for the whole world.
- `mapimport` joins what another of your characters has explored into this map.
- Experimental: mazes of identical rooms, told apart by the coins you drop.

## New to the game?

The map starts with the first places you need, and a guided tour takes you to a newbie area, one
room at a time.

---

`maphelp` lists every command and `mapupdate` gets the newest version. Add **NannyBasics** for
gauges, chat and party panes in the same layout. Mudlet's own mapper is switched off while this one
is installed, and comes back if you remove it.

[Source and manual](https://github.com/NannyMUD/NannyMUD-mudlet/tree/main/mapper), MIT licence.]]
icon = "ElrohirMapper.png"
version = "0.14.0"
author = "Elrohir"
