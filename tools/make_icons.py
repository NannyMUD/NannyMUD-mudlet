"""Draw the packages' icons, as Mudlet's package list shows them: python tools/make_icons.py

Writes icon.png in mapper/, basics/ and launcher/. Shown at 44 to 48 pixels, so few and large shapes.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SIZE, SCALE = 256, 4
GROUND, LINE, ROOM = '#171a24', '#8d93a8', '#3f6fb5'
GOLD, RED, BLUE, PANE = '#f0c14b', '#c8433d', '#3f74d1', '#2a2f40'

def canvas():
    im = Image.new('RGBA', (SIZE * SCALE,) * 2, (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    box(d, 0, 0, 256, 256, GROUND, 44)
    return im, d

def box(d, x, y, w, h, fill, r=10):
    d.rounded_rectangle([v * SCALE for v in (x, y, x + w, y + h)], r * SCALE, fill)

def line(d, *pts):
    d.line([(x * SCALE, y * SCALE) for x, y in pts], LINE, 11 * SCALE)

def rooms(d, x, y, s):
    """Six rooms joined up, the one you stand in golden; s is the room's side."""
    step = s * 1.75
    at = lambda c, r: (x + c * step + s / 2, y + r * step + s / 2)
    line(d, at(0, 0), at(1, 0), at(1, 1), at(2, 1))
    line(d, at(1, 1), at(1, 2))
    line(d, at(0, 2), at(1, 2))
    for c, r in ((0, 0), (1, 0), (1, 1), (2, 1), (1, 2), (0, 2)):
        px, py = at(c, r)
        box(d, px - s / 2, py - s / 2, s, s, GOLD if (c, r) == (1, 1) else ROOM, s * 0.18)

def bars(d, x, y, w, h, gap):
    for i, (colour, part) in enumerate(((RED, 0.85), (BLUE, 0.6), (GOLD, 0.35))):
        top = y + i * (h + gap)
        box(d, x, top, w, h, PANE, h * 0.3)
        box(d, x, top, w * part, h, colour, h * 0.3)

def save(im, folder):
    im.resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(ROOT, folder, 'icon.png'), optimize=True)

im, d = canvas()
rooms(d, 33, 33, 42)
save(im, 'mapper')

im, d = canvas()
bars(d, 36, 47, 184, 42, 18)
save(im, 'basics')

im, d = canvas()
rooms(d, 71, 26, 25)
bars(d, 36, 154, 184, 18, 9)
save(im, 'launcher')
