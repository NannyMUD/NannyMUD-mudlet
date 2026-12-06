# Prompts for the banner pictures (FLUX.1 schnell in ComfyUI)

Pictures for the banner across the top of the game window: 72 pixels high, as wide as the
window. The style follows the stained-glass guild pictures on the NannyMUD web site, as one
long glass panel. Keep the good ones of a batch: forest.png, forest_2.png, forest_3.png...
are variants, and each room shows one of them, so the rooms of a forest do not all look alike.

## Settings

- Template: Flux.1 Schnell FP8. Steps 4, CFG 1 (the template's own values).
- Size (Empty Latent Image): **2048 x 256**.
- Batch size 4 to 8 (a batch of 4 takes about a minute). Keep every good one: they become forest.png, forest_2.png and so on. Note
  their seeds: the same prompt and seed make the same picture again.
- Keep the style start and the ending word for word across the whole set, so the pictures
  match. Only the scene and the colours change.
- Flux has no negative prompt, and naming a thing ("no people") tends to bring it in: say what
  you want. "Plain glass panes" at the end keeps letters out. If writing still appears, try
  another seed.
- Simple scenes work best: one main thing and the sky.

## A prompt is three parts

Style start, always the same:

> Flat vector illustration of a long horizontal stained glass panel filling the entire picture edge to edge, thick black lead lines, mottled cloudy glass texture, bold outlined simple shapes, soft light shining through the glass. The scene fills the whole panel from end to end, seen up close. Every area, the sky too, is cut into large separate pieces of coloured glass joined by lead, each piece one flat shade with nothing painted on it. Clouds are a few simple rounded pieces of white glass, water is wavy bands of blue glass.

The last two sentences came with the beach set. Without them Flux paints the sky as one smooth
wash with lines over it; asking for "many" pieces instead brings painted clouds and foam. Leave
gulls, foam and such small things out of the scene. Every set with sky or water made before
this (all but the interiors and the cave) is to be redone with it.

A dry scene drops ", water is wavy bands of blue glass": Flux adds a stream wherever water is
named. Say "a clear deep blue sky" too, or the sky comes out cream and yellow.

Interiors leave those two sentences out: indoors they turn the walls into big blocks that fill
the picture. Put the things that make the place what it is in the foreground, filling the
panel ("in the foreground a long counter running the whole length crowded with..."), and give
each kind of room colours of its own, away from the amber and brown of plain indoors.

Subject, one sentence per picture from the list below:

> The scene shows &lt;scene&gt;.

Colours and ending, the colours from the list:

> &lt;colours&gt; glass. An empty quiet place, clean simple shapes, a pure picture, plain glass panes.

Example, the full prompt for forest.png:

> Flat vector illustration of a long horizontal stained glass panel filling the entire picture edge to edge, thick black lead lines, mottled cloudy glass texture, bold outlined simple shapes, soft light shining through the glass. The scene fills the whole panel from end to end, seen up close. Every area, the sky too, is cut into large separate pieces of coloured glass joined by lead, each piece one flat shade with nothing painted on it. Clouds are a few simple rounded pieces of white glass, water is wavy bands of blue glass. The scene shows a forest on a sunny day, tall pines and old oaks in a row, sunlight falling between the trunks, a bright sun and a few white clouds in a blue sky. Leaf green, sky blue, warm brown and sunlit gold glass. An empty quiet place, clean simple shapes, a pure picture, plain glass panes.

The first sets (forest to cave, town, garden, river, lake) were made with an older second
sentence, "In the middle of the panel a scene, and toward both ends only plain dark leaded
glass panes in deep muted colours", and the ending "An empty quiet landscape". It shrank the
scene between plain panes; the sentence above fills the panel. Redo a set with it when it is
weak.

## The list

The day set comes first: in the game it is day most of the time. Night pictures wait for the
game time to reach the client (art/night holds the first night forests).

| file name | the scene shows | colours |
|----|----|----|
| forest.png | a forest on a sunny day, tall pines and old oaks in a row, sunlight falling between the trunks, a bright sun and a few white clouds in a blue sky | Leaf green, sky blue, warm brown and sunlit gold |
| forest+snow.png | snow-covered pines around a frozen lake on a clear winter day, a pale sun low in a blue sky | White, ice blue, dark green and pale gold |
| water.png | (water of no telling kind) a stream widening into a pond among green meadows and a few willows, low hills behind, a blue sky with a few white clouds | Water blue, meadow green, willow green and sky blue |
| sea.png | open sea with rolling waves under a bright sky, white clouds and a far sail on the horizon | Deep blue, turquoise, white and sky blue |
| road.png | a winding dirt track of packed brown earth with two cart ruts and a strip of grass in the middle, a rough wooden fence beside it, rolling hills (track and path fall back to it) | Earth brown, grass green, ochre and sky blue |
| river.png | a winding river between grassy banks with reeds and a few trees, a bright sky | River blue, grass green, white and warm brown |
| lake.png | a calm lake with a wooded shore, the sky and clouds reflected in the still water | Lake blue, leaf green, white and soft grey |
| desert.png | rolling sand dunes under a hot sun, one dead tree, a clear sky | Sand yellow, amber, burnt orange and sky blue |
| mountain.png | jagged mountain ridges one behind the other, snow on the peaks, clouds around them | Slate grey, sky blue, white and pine green |
| fields.png | open fields of tall grass and wheat with a low wooden fence and a small farmhouse, a summer sky | Grass green, wheat gold, brown and sky blue |
| swamp.png | crooked trees with hanging moss over still green water, reeds, a hazy sky | Murky green, olive, brown and pale yellow |
| cave.png | the inside of a cave, a jagged rock ceiling, glowing blue crystals and one torch on the wall | Dark purple, stone grey, crystal blue and torch orange |
| town.png | a street of timber-framed houses with flower boxes, cobblestones and a well, a bright sky | Brown, cream, brick red and sky blue |
| square.png | a town square, a row of houses and market stalls with striped awnings running the whole length, a stone fountain in the middle, a bright sky | Cream, brick red, sky blue and awning green |
| garden.png | a walled garden with flower beds, a hedge arch and a small fountain in sunshine | Leaf green, rose pink, violet and sunlit gold |
| indoors.png | a stone hall with wooden beams, a fireplace with a low fire, shelves and candles | Warm brown, stone grey, amber and fire red |
| indoors+shop.png | the inside of a shop, a long wooden counter with brass scales, shelves full of jars, barrels and bundles behind it | Warm brown, amber, deep green and brass gold |
| indoors+holy.png | the inside of a temple, an altar with candles, tall arched windows letting in beams of light | White, gold, sky blue and soft violet |
| indoors+unholy.png | the inside of a dark shrine, a black altar with red candles, skulls in niches, a faint red glow | Black purple, blood red, bone white and ember orange |
| default.png | quiet green rolling hills under a blue sky with white clouds | Grass green, sky blue, white and soft gold |
| jungle.png | dense jungle with broad leaves, hanging vines and bright flowers, sunlight through the canopy | Emerald green, lime, teal and flower red |
| beach.png | a sandy shore with waves rolling in, a few rocks and a palm tree, a bright sky | Sand gold, sea blue, white and turquoise |
| forest+water.png | a forest along the bank of a calm river, the trees and the sky reflected in the water | Leaf green, river blue, brown and white |
| mountain+snow.png | high snowy peaks and a mountain pass, snow blowing off the ridges in bright sunlight | White, ice blue, slate grey and sky blue |
| desert+water.png | an oasis among dunes, palm trees around a small blue pool under a hot sun | Sand yellow, palm green, turquoise and sky blue |
| cave+water.png | an underground lake, glowing crystals on the walls reflected in black still water | Dark purple, black blue, crystal cyan and violet |
| town+water.png | a harbour town, houses along a stone quay, small boats with sails on blue water | Deep blue, cream, brick red and turquoise |
| forest+mountain.png | pine forest climbing the foot of tall mountains with snowy tops, a blue sky | Dark green, slate grey, sky blue and white |
| town+snow.png | a snowy village, snow on the roofs, smoke rising from chimneys, a pale winter sky | White, ice blue, warm brown and brick red |

## Turning a picture into a banner picture

```
python basics/art/pixelize.py <picture> --name forest --box 8,8,2040,248
python basics/art/pixelize.py <picture> --name forest_2 --box 8,8,2040,248
```

The name is the file name without `.png`, with `_2`, `_3`... for the second and later of a
kind. The box leaves out the thin dark edge Flux draws around the picture. Look at
`tiles/<name>_preview.png`: the picture as the banner shows it, on a gradient in its own
colour (in the game the gradient is the room's environment colour where it has one).
