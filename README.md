# NannyMUD-mudlet

[Mudlet](https://www.mudlet.org/) packages for [NannyMUD](https://nannymud.lysator.liu.se/).

| Folder | Package | What it does |
|---|---|---|
| [mapper](mapper) | `ElrohirMapper.mpackage` | Draws the map as you explore, from the game's map data. |
| [basics](basics) | `NannyBasics.mpackage` | Gauges, a score card, party and guild panes, and a tabbed chat window, from the game's GMCP data. |
| [launcher](launcher) | `NannyMUD-UI.mpackage` | Installs the two above where they are missing. |
| [nannysounds](nannysounds) | `NannySounds.mpackage` | A test version: sounds for the game's own cues, fight voices, and the sound of the place you are in. |

Install either or both of the first two. Together they share one layout: the map and the panes sit in a panel
beside the text, and can be dragged around and resized.

## Install

Download the packages from the newest
[release](https://github.com/NannyMUD/NannyMUD-mudlet/releases/latest) and drag them onto the
Mudlet window together. Each folder's README says what to switch on in the game.

Shortly after Mudlet starts, the packages look once for the newest version and tell you when yours
is older. `mapupdate` or `nanny update` then installs it: either one updates both
the map and NannyBasics. A package listed in Mudlet's package repository comes from there, one that is not listed yet
from the newest release here.

## Releases

The packages share one version number, and every release carries all of them, so the newest
release is always the one to get. NannySounds is the exception while it is being tested: it
has a version of its own, and is installed and updated by hand. NannyMUD-UI, the launcher, also has
a version of its own.

## Adding something

Put each new package or tool in a folder of its own, with a README, and add it to the table
above. A package that needs space on the screen can join the shared layout: see
[LAYOUT.md](LAYOUT.md).
