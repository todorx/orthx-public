#!/usr/bin/env python3
"""Turns a line drawing on paper into a mask the app can tint.

    python3 tool/make_line_art.py SOURCE OUTPUT.png [MAX_SIDE]

The drawing's dark lines become the alpha of black pixels; the paper becomes
transparent. The app draws the result with a colour (Image.asset's `color`
and BlendMode.srcIn), so the lines are ink on the light theme and light on
the dark one, with no paper-coloured box behind them. The empty margin is
cropped. macOS only: sips decodes the source; no other dependency.
"""
import os
import struct
import subprocess
import sys
import tempfile
import zlib


def read_bmp(path):
    """Width, height and rows of (r, g, b) bytes, top row first."""
    data = open(path, 'rb').read()
    offset = struct.unpack('<I', data[10:14])[0]
    width, height = struct.unpack('<ii', data[18:26])
    bpp = struct.unpack('<H', data[28:30])[0] // 8
    stride = ((width * bpp + 3) // 4) * 4
    rows = []
    for y in range(abs(height)):
        src = (abs(height) - 1 - y) if height > 0 else y
        start = offset + src * stride
        row = data[start:start + width * bpp]
        rows.append(bytes(
            b for i in range(width) for b in (row[i * bpp + 2],
                                              row[i * bpp + 1],
                                              row[i * bpp])))
    return width, abs(height), rows


def write_png(path, width, height, alpha_rows):
    """A black RGBA PNG whose alpha is the given rows."""
    raw = bytearray()
    for row in alpha_rows:
        raw.append(0)
        for a in row:
            raw += bytes((0, 0, 0, a))

    def chunk(kind, body):
        return (struct.pack('>I', len(body)) + kind + body
                + struct.pack('>I', zlib.crc32(kind + body) & 0xffffffff))

    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(bytes(raw), 9))
    png += chunk(b'IEND', b'')
    open(path, 'wb').write(png)


def main():
    source, output = sys.argv[1], sys.argv[2]
    max_side = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    work = tempfile.mkdtemp()
    bmp = os.path.join(work, 'source.bmp')
    subprocess.run(['sips', '-s', 'format', 'bmp', source, '--out', bmp],
                   check=True, capture_output=True)
    width, height, rows = read_bmp(bmp)

    def luma(r, g, b):
        return 0.299 * r + 0.587 * g + 0.114 * b

    # The paper is the lightest common tone, read from the corners; the ink is
    # anything a good deal darker. Between them alpha rises smoothly, so the
    # lines keep their anti-aliased edges; the paper's faint grain is cut.
    corners = [rows[y][x * 3:x * 3 + 3] for y in (2, height - 3)
               for x in (2, width - 3)]
    paper = sorted(luma(*c) for c in corners)[len(corners) // 2]
    ink = paper * 0.35
    alpha_rows = []
    for row in rows:
        out = bytearray(width)
        for x in range(width):
            value = (paper - luma(row[3 * x], row[3 * x + 1], row[3 * x + 2]))
            value /= (paper - ink)
            a = 0 if value < 0.06 else min(1.0, value)
            out[x] = int(round(a * 255))
        alpha_rows.append(out)

    # Crop to the drawing, with a small margin.
    ys = [y for y, r in enumerate(alpha_rows) if max(r) > 24]
    xs = [x for x in range(width) if any(r[x] > 24 for r in alpha_rows)]
    margin = 6
    top, bottom = max(0, ys[0] - margin), min(height, ys[-1] + margin + 1)
    left, right = max(0, xs[0] - margin), min(width, xs[-1] + margin + 1)
    alpha_rows = [r[left:right] for r in alpha_rows[top:bottom]]
    width, height = right - left, bottom - top
    write_png(output, width, height, alpha_rows)

    if max_side and max(width, height) > max_side:
        subprocess.run(['sips', '-Z', str(max_side), output, '--out', output],
                       check=True, capture_output=True)
    print(f'{output}: paper {paper:.0f}, cropped to {width}x{height}')


if __name__ == '__main__':
    main()
