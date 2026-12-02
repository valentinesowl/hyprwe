#!/usr/bin/env python3
"""Fog density map for the live shell (LANGUAGE.md §6) — density/grid.py for one picture.

For every 24px cell where text lives (the top band rows 4-26; the right edge x >= W-280,
y >= 34) the smallest fog alpha (bg_dark over the 14px-blurred wallpaper, sRGB
compositing) at which >=99% of the cell's pixels give WCAG 4.5:1 — for fg_white ("txt")
and fg_dim ("dim"). Prints JSON.

Run (Density.qml does): python3 -I density.py WALL W H BG_DARK FG_WHITE FG_DIM
Needs NumPy (python-numpy) and ImageMagick's `magick` (both in pkg/core.lst), which
scales the picture to cover the screen and blurs it."""
import json
import subprocess
import sys

import numpy as np

CELL = 24
TOP_Y = (4, 26)
EDGE_W, EDGE_Y0 = 280, 34
TARGET, PASS = 4.5, 0.99
ALPHAS = np.linspace(0, 1, 101)


def hx(c):
    c = c.lstrip("#")[-6:]
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def lum(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    return lin[..., 0] * 0.2126 + lin[..., 1] * 0.7152 + lin[..., 2] * 0.0722


def pictures(wall, W, H):
    """The picture as the shell shows it (cover WxH, centred) and its 14px blur —
    one magick run, both frames stacked, raw 8-bit RGB."""
    out = subprocess.run(
        ["magick", wall + "[0]", "-colorspace", "sRGB", "-resize", f"{W}x{H}^",
         "-gravity", "center", "-extent", f"{W}x{H}",
         "(", "+clone", "-blur", "0x14", ")", "-append", "-depth", "8", "rgb:-"],
        capture_output=True, check=True).stdout
    both = np.frombuffer(out, np.uint8).reshape(2 * H, W, 3).astype(float) / 255
    return both[:H], both[H:]


def need(px, fog, lt):
    bg = (1 - ALPHAS[:, None, None]) * px[None] + ALPHAS[:, None, None] * fog
    lb = lum(bg)
    hi, lo = np.maximum(lt, lb), np.minimum(lt, lb)
    ok = np.mean((hi + 0.05) / (lo + 0.05) >= TARGET, axis=1) >= PASS
    return round(float(ALPHAS[np.argmax(ok)] if ok.any() else 1.0), 2)


def main():
    wall, W, H, bg, white, dim = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), *sys.argv[4:7]
    raw, blur = pictures(wall, W, H)
    fog = hx(bg)
    ex = W - EDGE_W
    out = {"cell": CELL, "w": W, "h": H, "edgeX": ex, "edgeY": EDGE_Y0, "top": {}, "edge": {}}
    # the band's blur is masked like the shell's (Field.qml bandMask): full to 35% of 34px,
    # then fading to none at 34px — the lower rows of a word see a sharper picture
    ys = np.arange(H, dtype=float)[:, None, None]
    m = np.clip((34 - ys) / (34 * 0.65), 0, 1)
    seen = m * blur + (1 - m) * raw
    for kind, col in (("txt", white), ("dim", dim)):
        lt = lum(hx(col))
        band = seen[TOP_Y[0]:TOP_Y[1]]
        out["top"][kind] = [need(band[:, x:x + CELL].reshape(-1, 3), fog, lt) for x in range(0, W, CELL)]
        out["edge"][kind] = [[need(blur[y:y + CELL, x:x + CELL].reshape(-1, 3), fog, lt)
                              for x in range(ex, W, CELL)] for y in range(EDGE_Y0, H, CELL)]
    print(json.dumps(out))


if __name__ == "__main__":
    main()
