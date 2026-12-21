"""Draws the glow behind a landmark room as media/landmark_glow.png: python tools/make_landmark_glow.py"""
import math
import os
import struct
import zlib

SIZE = 128
GOLD = (255, 196, 64)
CORE = 0.26     # half the room's side, in units of the picture's half size
CORNER = 0.12   # between a round and a square room, so it suits both
REACH = 0.74    # how far the glow fades out past the room


def png(path, pixels):
    raw = b"".join(b"\x00" + bytes(row) for row in pixels)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)))
        f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        f.write(chunk(b"IEND", b""))


def rounded_square(x, y):
    qx, qy = abs(x) - (CORE - CORNER), abs(y) - (CORE - CORNER)
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - CORNER


rows = []
for py in range(SIZE):
    row = []
    for px in range(SIZE):
        x = (px + 0.5) / SIZE * 2 - 1
        y = (py + 0.5) / SIZE * 2 - 1
        t = max(rounded_square(x, y), 0) / REACH
        a = 0 if t >= 1 else (1 - t) ** 2.4 * (3 - 2 * (1 - t) ** 0.5) / 2
        row += list(GOLD) + [round(255 * min(a, 1))]
    rows.append(row)

here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "media")
os.makedirs(here, exist_ok=True)
png(os.path.join(here, "landmark_glow.png"), rows)
print("wrote landmark_glow.png")
