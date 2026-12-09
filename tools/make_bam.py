#!/usr/bin/env python3
"""Writes bg5etb/bam/BG5ERNG.bam: the ground markers of the mod (our own art).

Frame 0: white ring (movement range). Frames 1-8: filled ellipses in the
colours of the eight spell schools (shading comes from the menu's opacity).
BAM V1, uncompressed frames, palette index 0 transparent.
"""
import math, struct, sys

W, H = 256, 192
SCHOOLS = [  # index = engine school id (1..8)
    ("abjuration",    (70, 130, 255)),
    ("conjuration",   (255, 215, 60)),
    ("divination",    (225, 235, 245)),
    ("enchantment",   (255, 120, 200)),
    ("illusion",      (170, 90, 255)),
    ("evocation",     (255, 70, 50)),
    ("necromancy",    (90, 220, 110)),
    ("transmutation", (255, 150, 40)),
]

def ellipse_value(x, y):
    dx = (x + 0.5 - W / 2) / (W / 2 - 1)
    dy = (y + 0.5 - H / 2) / (H / 2 - 1)
    return math.hypot(dx, dy)

def frame(fill_index, edge_index, ring_only):
    rows = bytearray()
    for y in range(H):
        for x in range(W):
            r = ellipse_value(x, y)
            if r > 1.0:
                rows.append(0)
            elif r > 0.965:
                rows.append(edge_index)
            else:
                rows.append(0 if ring_only else fill_index)
    return bytes(rows)

palette = [(0, 255, 0)] + [(255, 255, 255)]          # 0 transparent, 1 white
for _, (r, g, b) in SCHOOLS:
    palette.append((r, g, b))                         # fill
    palette.append((min(255, r + 60), min(255, g + 60), min(255, b + 60)))  # edge
while len(palette) < 256:
    palette.append((0, 0, 0))

frames = [frame(1, 1, True)]
for i in range(len(SCHOOLS)):
    frames.append(frame(2 + 2 * i, 3 + 2 * i, False))

n = len(frames)
header_size = 24
frame_entries_off = header_size
cycle_entries_off = frame_entries_off + 12 * n
palette_off = cycle_entries_off + 4 * 1
lookup_off = palette_off + 256 * 4
data_off = lookup_off + 2 * n

out = bytearray()
out += b"BAM V1  "
out += struct.pack("<HBBIII", n, 1, 0, frame_entries_off, palette_off, lookup_off)
offset = data_off
for data in frames:
    out += struct.pack("<HHhhI", W, H, 0, 0, offset | 0x80000000)  # bit 31: not RLE-compressed
    offset += len(data)
out += struct.pack("<HH", n, 0)                       # one cycle with every frame
for r, g, b in palette:
    out += struct.pack("<BBBB", b, g, r, 0)
for i in range(n):
    out += struct.pack("<H", i)
for data in frames:
    out += data

path = sys.argv[1] if len(sys.argv) > 1 else "bg5etb/bam/BG5ERNG.bam"
open(path, "wb").write(out)
print(path, len(out), "bytes,", n, "frames")
