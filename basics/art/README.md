# Banner art

The banner is 72 pixels high and as wide as the main window. A picture is named by the terrain
words it shows, joined by `+` in alphabetical order: `forest+snow.png`. A room gets the picture
whose words best fit its own: all of the picture's words must be in the room, the room's own
words count before their groups (jungle falls back to forest), more words before fewer. Heal,
shop, holy, unholy, road, track and outdoors never decide the picture.

## Making pictures

1. Make the pictures with FLUX.1 schnell in ComfyUI, from the prompts and settings in
   [PROMPTS.md](PROMPTS.md).
2. Turn each into the banner's picture:

   ```
   python basics/art/pixelize.py <picture> --name forest+snow --box 8,8,2040,248
   ```

   The script shrinks it to 72 pixels high, fades its sides to transparent and stores its
   own colour in the PNG. The banner shows it once, right of the middle, over a gradient in
   that colour; one as wide as the banner or wider (`--wide`, no fade) is centred across it.
   `forest_2.png`, `forest_3.png`... are variants of `forest.png`: each room shows one,
   picked by its room number. It writes `tiles/<name>.png` and `tiles/<name>_preview.png`
   (the picture in a 1200 pixel banner), and warns if it is too bright or has no light in it.
3. To try it before it ships, copy the tile to `nanny_banner` in your profile folder and type
   `nanny banner pictures`.

## What to make next

In the game, `nanny banner seen` lists the kinds of place you have walked through that have no
picture of their own, most rooms first, and `nanny banner wrong` marks one that feels wrong.
Add the top of that list to PROMPTS.md.
