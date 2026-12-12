# NannySounds

Sound effects for NannyMUD. The game already sends a cue for every hit, miss, death, wield and
wear, and for some souls; this package plays them. It is separate from NannyBasics so that
players who do not want sound do not download it.

## Using it

    nanny sfx on              turn sounds on (also sends 'toggle msp on' to the game)
    nanny sfx off
    nanny sfx volume 15       overall volume, 0 to 100
    nanny sfx others 45       other people's fights, as a share of that
    nanny sfx combat off      likewise 'events' (death, wield, wear, login, eating, drinking,
                              magic healing) and 'souls'
    nanny sfx reverb off      no echo in caves and indoors
    nanny sfx voices off      no grunts and cries
    nanny sfx voice female    your own voice: male, female, off, or auto (learned)
    nanny sfx ambience 40     the sound of the place, as a share of the volume; or on|off
    nanny sfx test [cue] [open|forest|street|heights|hall|cave|dry]
                              play a cue, e.g. 'nanny sfx test combat/fire/hit_6 cave'
    nanny sfx seen [clear]    every cue heard so far, how often, and the line it came after
    nanny sfx                 the current settings

Without NannyBasics the command is `sfx` on its own. The game's `!!SOUND(...)` lines are hidden
either way; in xml mode (`toggle xml`) the cues come as tags, and those are read too when
NannyBasics or the mapper is installed.

## How a cue becomes a sound

A hit's cue names its damage type and one of eight grades: `combat/slash/hit_6`. The type picks
a family (blades for slash, chop, pierce and claw; blunt for crush, hand-to-hand, lash and the
default; bite, fire, cold, electricity, acid, drain and magic have their own), and the grade
picks light (1 to 3), middling (4 to 6) or heavy (7 and 8) and the volume. The cue does not say
whose hit it is; the line before it does: yours, one on you, or someone else's.

All of one combatant's cues in a combat heartbeat arrive together, so they are gathered for a
moment and sound once: a single blow, or a flurry of two or three when they hit more than once,
at the weight of the hardest hit. Misses alone swing. Yours and the ones on you play at full
volume, everyone else's at the `others` share. At most six sounds start in half a second, and
other people's fights get only three of those. Each combat set has twelve variants (others eight), played in a
shuffled order so none comes straight back, each a little louder or softer.

## Voices

Your own fight has voices: you grunt now and then as you swing, more often on a heavy blow; a
hard hit on you draws a pain grunt, and a cry at the top grades; your foe cries out when you hit
it hard and grunts as it strikes at you; and a foe you kill goes as in a game for children: a
short "oof" in its voice, a soft fall and a magic puff as it vanishes, no screams. Each speaker
rests three seconds between two sounds. Other people's fights have no voices.

The foe's voice comes from its name in GMCP Char.Foe: orcs, trolls, ogres and the like sound
guttural, wolves and bears and other animals bestial, ghosts and the undead ghostly, women
female, slimes and golems not at all, everyone else male. Your own voice is learned from your
own emotes, since the game names your pronoun in their cue; until then you are silent, or set
it with `nanny sfx voice male|female`.

## Eating, drinking and healing

The game sends no cue for these, so they come from GMCP Char.Vitals: when you are fuller you
hear yourself eat, when you are wetter a soft drink, and when you are also drunker something
strong, with the mug set down and now and then a burp. A rise in health saturation is magic
healing and chimes; other healing makes no sound.

## Several profiles

With more than one profile open, only the one in front makes sounds; the others go quiet and
pick up the sound of where they are when you switch back to them. Alerts from other packages
are not touched.

## Ambience

Outdoors, the place has a sound of its own: birds and leaves in a forest, wind and birdsong on
open ground, insects and bubbling in a swamp, the river, waves on the shore, wind in the hills,
on snow and in the desert, a low drone and dripping water in caves, and something worse in
unholy places. The room's terrain from GMCP Room.Info picks it; a forest road is still the
forest. A room with two kinds of outdoors plays both, the second at half: a river through a
forest is the river with the forest under it. Off the map there is open wind with something
dark far beneath it. At night (GMCP Nanny.Time) the forest, the open ground and the swamp have night versions
with crickets and frogs. The forest, the open ground and the town also have a morning, with a
dawn chorus, and an evening, when the birds thin out and the crickets start. A town is busy but calm: people talking a few streets away, footsteps
and the smithy, and now and then a cart or a horse going by, a dog or a distant bell. Indoors depends on the place: a single room has its still air, a
fire and the odd creak; a shop has a ticking clock, a small fire and the street through the
wall; deeper inside (three rooms in, or a room with four ways out) it is a large hall, with
steps and doors far off in a long echo; a holy room is a church with chant, an unholy one a
dark chapel. Buying or selling in a shop makes coins change hands, two handfuls for a sum of a
thousand or more. A place that heals, an inn, a temple or a spring, keeps its own sound and
has a warm hum over it, with a soft chime now and then.

Each place is a ninety-second loop with no audible seam, and short sounds over it now and then
(a bird call, a drip, a wave, a gust) so the loop does not sound the same each time round. When
you move to another kind of place the two cross over: the old sound fades away and the new one
rises over about four seconds.

## Echo

Every sound comes as heard in six kinds of place, and the room's terrain, which the game sends
in GMCP Room.Info, picks one: a cave or underground echoes long and dark, indoors short; a town
street slaps back off the house walls, mountains and cliffs answer from a far rock face, a
forest or swamp gives a short, soft tail, and any other open ground just the bounce off the
ground. A sound plays dry only when the game sends no terrain at all. The echo is made in advance (Mudlet has no effects of its own): a
made-up impulse for each kind of room, convolved with every sound by ffmpeg.

## The sounds

From free packs on OpenGameArt (CC0, CC-BY, OGA-BY, and CC-BY-SA for some of the voices),
credited in `game/CREDITS.txt`, and the ambience in `game/amb/CREDITS.txt`.
`make_pack.py` puts each sound together from them with ffmpeg and Python: a swing, the blow
landing at the swing's peak (on flesh, or on armour: single strikes cut from long recordings of
weapons meeting), now and then a wet layer on the heaviest, a slight random pitch, two or three
blows for a flurry. `build.py` makes `NannySounds.mpackage`.

    python nannysounds/make_pack.py <folder with the unpacked packs> [path to ffmpeg]
    python nannysounds/make_ambience.py <folder with the ambience downloads> [path to ffmpeg]
    python nannysounds/build.py
    luajit nannysounds/tests/test_nannysounds.lua
