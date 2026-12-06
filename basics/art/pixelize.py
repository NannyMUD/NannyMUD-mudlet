"""Turn a generated picture into a banner picture: the scene cut out, shrunk to the banner's height,
its sides faded to transparent, and its own colour (centre-weighted, a little richer) stored in the
PNG as "nanny-tint" for the gradient the banner draws behind it. Also writes <name>_preview.png,
the picture in a 1200 pixel banner, and says whether it is dark enough and has a light in it.

  python basics/art/pixelize.py picture.png --name forest --box 8,8,2040,248
  options: --box x1,y1,x2,y2 (the part of the picture with the scene) --h 72 (banner height)
           --fade 0 (share of the width faded on each side; 0 keeps the edges hard)
           --wide (a panorama as wide as the banner or more: no fade) --out basics/art/tiles
Needs Pillow: python -m pip install pillow
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw
from PIL.PngImagePlugin import PngInfo

FADE = 0.0
PREVIEW_W = 1200
# the banner's gradient: dim under the title, brightest where the picture is, half way at the end
TINT_LEFT, TINT_MID, TINT_RIGHT = 0.3, 1.15, 0.6


def luma(c):
    return (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255


def pixels(img):
    get = getattr(img, "get_flattened_data", None) or img.getdata
    return list(get())


def tint(img):
    """The picture's strongest colour: of its eight main colours, the one with the most area
    times saturation, leaving out the black lead and the near-white glass."""
    q = img.quantize(colors=8, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()
    best, best_score = (40, 48, 56), 0
    for n, i in q.getcolors():
        c = tuple(pal[3 * i:3 * i + 3])
        hi, lo = max(c), min(c)
        sat = (hi - lo) / hi if hi else 0
        if hi < 40 or sat < 0.15:
            continue
        score = n * sat * (0.4 + hi / 255)
        if score > best_score:
            best, best_score = c, score
    return best


def faded(img, share):
    alpha = Image.new("L", img.size, 255)
    d = ImageDraw.Draw(alpha)
    f = int(img.width * share)
    for x in range(f):
        v = int(255 * (x / f) ** 1.5)
        d.line([(x, 0), (x, img.height)], fill=v)
        d.line([(img.width - 1 - x, 0), (img.width - 1 - x, img.height)], fill=v)
    out = img.convert("RGBA")
    out.putalpha(alpha)
    return out


def preview(pic, c, path):
    """As the banner draws it: the tint gradient, the picture right of the middle."""
    h = 72
    x0 = max(0, min(PREVIEW_W - pic.width, round(PREVIEW_W * 0.56 - pic.width / 2)))
    if pic.width > PREVIEW_W:
        pic = pic.crop(((pic.width - PREVIEW_W) // 2, 0, (pic.width + PREVIEW_W) // 2, pic.height))
        x0 = 0
    cx = (x0 + pic.width / 2) / PREVIEW_W
    strip = Image.new("RGBA", (PREVIEW_W, h))
    d = ImageDraw.Draw(strip)
    for x in range(PREVIEW_W):
        t = x / (PREVIEW_W - 1)
        if t <= cx:
            k = TINT_LEFT + (TINT_MID - TINT_LEFT) * t / cx
        else:
            k = TINT_MID + (TINT_RIGHT - TINT_MID) * (t - cx) / (1 - cx)
        d.line([(x, 0), (x, h)], fill=tuple(min(255, int(v * k)) for v in c) + (255,))
    strip.alpha_composite(pic, (x0, max(0, (h - pic.height) // 2)))
    strip.convert("RGB").save(path)


def record_source(out, name, src, box):
    """sources.txt beside the pictures: name, the generated picture it came from, and the box,
    so a picture can be made again or relit for another time of day."""
    path = os.path.join(out, "sources.txt")
    rows = {}
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            parts = line.rstrip("\n").split("\t")
            if parts and parts[0]:
                rows[parts[0]] = parts[1:]
    rows[name] = [os.path.basename(src), box or ""]
    with open(path, "w", encoding="utf-8") as f:
        for k in sorted(rows):
            f.write("\t".join([k] + rows[k]) + "\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("--name", required=True)
    ap.add_argument("--box", help="x1,y1,x2,y2: the part of the picture with the scene")
    ap.add_argument("--h", type=int, default=72)
    ap.add_argument("--fade", type=float, default=FADE, help="share of the width faded on each side")
    ap.add_argument("--wide", action="store_true", help="a panorama: keep its sides, no fade")
    ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "tiles"))
    a = ap.parse_args()

    img = Image.open(a.src).convert("RGB")
    if a.box:
        img = img.crop(tuple(int(v) for v in a.box.split(",")))
    img = img.resize((round(img.width * a.h / img.height), a.h), Image.Resampling.LANCZOS)
    c = tint(img)
    pic = img.convert("RGBA") if a.wide else faded(img, a.fade)

    os.makedirs(a.out, exist_ok=True)
    path = os.path.join(a.out, a.name + ".png")
    info = PngInfo()
    info.add_text("nanny-tint", "#%02x%02x%02x" % c)
    pic.save(path, pnginfo=info, optimize=True)
    preview(pic, c, os.path.join(a.out, a.name + "_preview.png"))
    record_source(a.out, a.name, a.src, a.box)

    px = pixels(img)
    mean = sum(luma(v) for v in px) / len(px)
    top = max(luma(v) for v in px)
    print("%s: %dx%d, tint #%02x%02x%02x" % ((path, pic.width, pic.height) + c))
    print("  brightness %.2f, brightest %.2f" % (mean, top))
    if mean > 0.30:
        print("  too bright for white text: ask for darker, night or deep dusk")
    if top < 0.55:
        print("  no light in it: ask for a lamp, moon, ember or glow, or it reads as mush")


if __name__ == "__main__":
    sys.exit(main())
