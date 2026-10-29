#!/usr/bin/env python3
# This file is part of FDTM (File & Directory Tool for macOS).
# SPDX-FileCopyrightText: 2026 yasoteien
# SPDX-License-Identifier: AGPL-3.0-or-later
"""FDTM's icon (docs/FDTP_MACOS.md): gen_icns.py --iconset DIR [--art PNG] [--preview FILE] [--tools DIR].

FDTP's icon (tools/gen_icon.py) in the Mac's shape: the navy square with
rounded corners, the cyan frame and yellow 5 x 7 dot letters. Since Big Sur
a Mac icon is a rounded square of 824 in 1024 with a margin around it; every
size keeps those proportions. A white Pomeranian keeps it company (the user:
"a Pomeranian picture made and not used for the icon?"), drawn so that no
dot is ever enlarged past what looks right (the user: enlarged dots are not
cute):

  16, 32         the letters only: "FD" at 16 (a margin of 1 pixel, two
                 rows do not fit), "FD" over "TM" at 32
  64, 128        "FD" and the dot Pomeranian of the browser download page
                 (tools/gen_web_art.py), its dots once at 64, twice at 128
  256, 512, 1024 "FD" over "TM" and an anime Pomeranian (--art: drawn by
                 nanobanana on FD's navy, art/PROMPT.md), shrunk to the size

DIR (FDTM.iconset) gets icon_16x16.png ... icon_512x512@2x.png for iconutil
-c icns. --preview: every size side by side on grey. Only the standard
library is used (the PNG reading too).
"""
import argparse
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
# FDTP's tools/ (gen_icon.py, gen_web_art.py): --tools DIR, else the private
# tree's fdtp/tools.
_tools = sys.argv[sys.argv.index('--tools') + 1] if '--tools' in sys.argv else str(HERE.parents[1] / 'tools')
sys.path.insert(0, _tools)
from gen_icon import CLEAR, CYAN, GLYPHS, NAVY, YELLOW, inside_rounded, png  # noqa: E402
from gen_web_art import COLOURS, POMERANIAN  # noqa: E402

GLYPHS = dict(GLYPHS, M=['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#', '#...#'])
PIXELS = (16, 32, 64, 128, 256, 512, 1024)
# iconutil's names for every pixel size it takes.
NAMES = {16: ['icon_16x16'], 32: ['icon_16x16@2x', 'icon_32x32'], 64: ['icon_32x32@2x'],
         128: ['icon_128x128'], 256: ['icon_128x128@2x', 'icon_256x256'],
         512: ['icon_256x256@2x', 'icon_512x512'], 1024: ['icon_512x512@2x']}
NAVY_RGB = (0x00, 0x00, 0x55)


class Icon:
    """The rounded square of one size: px (ARGB rows) and its inner area."""
    def __init__(self, size):
        self.size = size
        body = size - 2 if size < 32 else round(size * 824 / 1024)
        body -= (size - body) % 2           # an even margin on both sides
        self.m, self.body = (size - body) // 2, body
        self.radius, self.frame = body * 0.225, max(1, round(body / 40))
        self.px = [[CLEAR] * size for _ in range(size)]
        for y in range(size):
            for x in range(size):
                if inside_rounded(x, y, self.m, self.m, self.m + body, self.m + body, self.radius):
                    self.px[y][x] = NAVY if self.inner(x, y) else CYAN

    def inner(self, x, y):
        f, m, b = self.frame, self.m, self.body
        return inside_rounded(x, y, m + f, m + f, m + b - f, m + b - f, self.radius - f)

    def put(self, x, y, colour):
        assert self.inner(x, y), (self.size, x, y)
        self.px[y][x] = colour

    def letters(self, rows, scale, left, top, gap=None, row_gap=None):
        gap = scale if gap is None else gap
        row_gap = max(1, round(scale * 1.5)) if row_gap is None else row_gap
        for i, text in enumerate(rows):
            y0 = top + i * (7 * scale + row_gap)
            for j, ch in enumerate(text):
                x0 = left + j * (5 * scale + gap)
                for gy, line in enumerate(GLYPHS[ch]):
                    for gx, dot in enumerate(line):
                        if dot == '#':
                            for dy in range(scale):
                                for dx in range(scale):
                                    self.put(x0 + gx * scale + dx, y0 + gy * scale + dy, YELLOW)


def letters_size(rows, scale):
    return 10 * scale + scale, len(rows) * 7 * scale + (len(rows) - 1) * max(1, round(scale * 1.5))


def small(size):
    icon = Icon(size)
    rows = ['FD'] if size < 32 else ['FD', 'TM']
    scale = 1
    w, h = letters_size(rows, scale)
    icon.letters(rows, scale, icon.m + (icon.body - w) // 2, icon.m + (icon.body - h) // 2)
    return icon.px


def argb(hex_colour):
    return 0xFF000000 | int(hex_colour[1:], 16)


def dotted(size):
    """64, 128: "FD" at the top left, the dot Pomeranian at the bottom right."""
    icon = Icon(size)
    k = size // 64                       # the dog's dots: 1 at 64, 2 at 128
    scale = 2 * k
    inside = icon.m + icon.frame
    pad = round(icon.radius * 0.45)
    icon.letters(['FD'], scale, inside + pad, inside + pad)
    dog_w, dog_h = len(POMERANIAN[0]) * k, len(POMERANIAN) * k
    right = icon.m + icon.body - icon.frame - pad // 2
    x0, y0 = right - dog_w, icon.m + icon.body - icon.frame - 1 - dog_h
    for gy, row in enumerate(POMERANIAN):
        for gx, c in enumerate(row):
            if c != '.':
                for dy in range(k):
                    for dx in range(k):
                        icon.put(x0 + gx * k + dx, y0 + gy * k + dy, argb(COLOURS[c]))
    return icon.px


def read_png(path):
    """8-bit RGB or RGBA, not interlaced: [[(r, g, b, a)]]."""
    data = Path(path).read_bytes()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', path
    pos, idat, w = 8, b'', 0
    while pos < len(data):
        n, kind = struct.unpack('>I4s', data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if kind == b'IHDR':
            w, h, depth, colour, _, _, interlace = struct.unpack('>IIBBBBB', body)
            assert depth == 8 and colour in (2, 6) and not interlace, (path, depth, colour, interlace)
            bpp = 4 if colour == 6 else 3
        elif kind == b'IDAT':
            idat += body
        pos += 12 + n
    raw, stride, rows, prev = zlib.decompress(idat), w * bpp, [], bytearray(w * bpp)
    for y in range(h):
        f, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b, c = prev[i], prev[i - bpp] if i >= bpp else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append([tuple(line[x * bpp:x * bpp + 3]) + ((line[x * bpp + 3],) if bpp == 4 else (255,))
                     for x in range(w)])
        prev = line
    return rows


def shrink(img, n):
    """img (square) to n x n, each pixel the mean of the area it covers."""
    src = len(img)
    out = []
    for y in range(n):
        y0, y1 = y * src // n, max(y * src // n + 1, (y + 1) * src // n)
        row = []
        for x in range(n):
            x0, x1 = x * src // n, max(x * src // n + 1, (x + 1) * src // n)
            t = [0, 0, 0]
            for yy in range(y0, y1):
                for p in img[yy][x0:x1]:
                    t[0] += p[0]; t[1] += p[1]; t[2] += p[2]
            c = (y1 - y0) * (x1 - x0)
            row.append((t[0] // c, t[1] // c, t[2] // c))
        out.append(row)
    return out


def square(img):
    """The centre square of the picture."""
    h, w = len(img), len(img[0])
    s = min(w, h)
    return [row[(w - s) // 2:(w - s) // 2 + s] for row in img[(h - s) // 2:(h - s) // 2 + s]]


def ground(img):
    """The picture's own ground colour: the median of its border."""
    n = len(img)
    border = img[0] + img[-1] + [row[0] for row in img] + [row[-1] for row in img]
    return tuple(sorted(p[i] for p in border)[len(border) // 2] for i in range(3)), n


def painted(size, art):
    """256 up: the picture over the bottom right, "FD" over "TM" on top at
    the top left. The picture's ground (nanobanana's navy is near #000055,
    not it) is moved to FD's navy, and the colours near it with it, less the
    farther they are, so that no seam shows."""
    icon = Icon(size)
    n = round(icon.body * 0.74)
    pic = shrink(art, n)
    bg, _ = ground(art)
    shift = [NAVY_RGB[i] - bg[i] for i in range(3)]
    x0 = y0 = icon.m + icon.body - icon.frame - n
    for y in range(n):
        for x in range(n):
            if not icon.inner(x0 + x, y0 + y):
                continue
            p = pic[y][x]
            w = max(0.0, 1 - sum(abs(p[i] - bg[i]) for i in range(3)) / 150)
            r, g, b = (min(255, max(0, round(p[i] + shift[i] * w))) for i in range(3))
            icon.px[y0 + y][x0 + x] = 0xFF000000 | r << 16 | g << 8 | b
    scale = max(1, round(icon.body / 64))
    pad = round(icon.radius * 0.5)
    icon.letters(['FD', 'TM'], scale, icon.m + icon.frame + pad, icon.m + icon.frame + pad)
    return icon.px


def preview(images, pad=8):
    width = sum(s + pad for s, _ in images) + pad
    height = max(s for s, _ in images) + 2 * pad
    sheet = [[0xFF808080] * width for _ in range(height)]
    x0 = pad
    for size, px in images:
        for y in range(size):
            for x in range(size):
                if px[y][x] >> 24:
                    sheet[pad + y][x0 + x] = px[y][x]
        x0 += size + pad
    return sheet


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--iconset', type=Path)
    ap.add_argument('--art', type=Path, default=HERE / 'art' / 'pomeranian.png')
    ap.add_argument('--preview', type=Path)
    ap.add_argument('--tools', help="FDTP's tools/ directory (read before the arguments are parsed)")
    args = ap.parse_args()
    art = square(read_png(args.art))
    images = [(s, small(s) if s < 64 else dotted(s) if s < 256 else painted(s, art)) for s in PIXELS]
    if args.iconset:
        args.iconset.mkdir(parents=True, exist_ok=True)
        for size, px in images:
            data = png(px)
            for name in NAMES[size]:
                (args.iconset / f'{name}.png').write_bytes(data)
    if args.preview:
        args.preview.parent.mkdir(parents=True, exist_ok=True)
        args.preview.write_bytes(png(preview(images)))


if __name__ == '__main__':
    main()
