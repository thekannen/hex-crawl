"""Draws hex-crawl/icon.png, the mod's 64x64 icon: a numbered hex among others.
Our own drawing, no Wonderdraft art. Python's standard library only.

    python tools/make_icon.py
"""
import math
import struct
import zlib
from pathlib import Path

SIZE = 64
SAMPLES = 6  # points per pixel, each way, for smooth edges
OUT = Path(__file__).resolve().parent.parent / "hex-crawl" / "icon.png"

EDGE = (92, 70, 48)
PAPER = (233, 218, 186)
LINE = (170, 146, 110)
HEX = (86, 128, 74)
DIGIT = (250, 244, 228)

HALF = 19  # half a hex, flat side to flat side
# Digits as strokes between points, inside a box 1 wide and 2 high.
ZERO = ((0, 0), (1, 0), (1, 2), (0, 2), (0, 0))
SEVEN = ((0, 0), (1, 0), (0.35, 2))


def in_sheet(x, y, inset):
    """Inside the rounded sheet, `inset` pixels in from its edge."""
    low, high, radius = 4 + inset, 60 - inset, max(6 - inset, 1)
    dx = max(low + radius - x, x - (high - radius), 0)
    dy = max(low + radius - y, y - (high - radius), 0)
    return math.hypot(dx, dy) <= radius


def hex_distance(x, y, cx, cy):
    """How far a point is from a hex's middle, measured to its flat sides."""
    dx, dy = abs(x - cx), abs(y - cy)
    return max(dy, dx * 0.8660254 + dy / 2)


def near_stroke(x, y, points, left, top, scale, reach):
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        ax, ay, bx, by = left + ax * scale, top + ay * scale, left + bx * scale, top + by * scale
        t = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)
        t = min(max(t, 0), 1)
        if math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)) <= reach:
            return True
    return False


def colour(x, y):
    """The colour at a point, or None outside the sheet."""
    if not in_sheet(x, y, 0):
        return None
    if not in_sheet(x, y, 3):
        return EDGE
    away = hex_distance(x, y, 32, 32)
    if away <= HALF - 1.5:
        for digit, left in ((ZERO, 20.5), (SEVEN, 34.5)):
            if near_stroke(x, y, digit, left, 23, 9, 2.1):
                return DIGIT
        return HEX
    if away <= HALF + 1.5:
        return EDGE
    # The lines that run out from the middle hex's corners to its neighbours.
    for i in range(6):
        nx = 32 + 2 * HALF * math.sin(math.radians(60 * i))
        ny = 32 - 2 * HALF * math.cos(math.radians(60 * i))
        if abs(hex_distance(x, y, nx, ny) - HALF) <= 1:
            return LINE
    return PAPER


def pixel(px, py):
    seen = []
    for i in range(SAMPLES * SAMPLES):
        x = px + (i % SAMPLES + 0.5) / SAMPLES
        y = py + (i // SAMPLES + 0.5) / SAMPLES
        c = colour(x, y)
        if c:
            seen.append(c)
    if not seen:
        return bytes(4)
    rgb = [round(sum(c[k] for c in seen) / len(seen)) for k in range(3)]
    return bytes(rgb + [round(255 * len(seen) / SAMPLES**2)])


def chunk(kind, data):
    body = kind + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))


def main():
    rows = b"".join(b"\0" + b"".join(pixel(x, y) for x in range(SIZE)) for y in range(SIZE))
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    OUT.write_bytes(
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(rows, 9))
        + chunk(b"IEND", b"")
    )
    print(f"wrote {OUT} ({OUT.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
