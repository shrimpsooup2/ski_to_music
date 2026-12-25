#!/usr/bin/env python3
"""Bakes assets/tex/spatter.png, 4 x 2 cells of thrown snow, all fading out before the cell ends.
Top row: pieces of a sheet of spray, drawn out along x (the way it flies). Bottom row: soft hanging mist. R flying grains, G density, B fine light and dark."""
import numpy as np
from PIL import Image
N = 256; rng = np.random.default_rng(11)
def fbm(n, fx, fy, octaves, gain=0.55):
    out = np.zeros((n, n)); amp = 1.0; tot = 0.0
    for _ in range(octaves):
        g = rng.random((fy + 3, fx + 3))
        def ax(f): x = np.linspace(0, f, n, endpoint=False); i = x.astype(int); t = x - i; return i, t * t * (3 - 2 * t)
        ix, tx = ax(fx); iy, ty = ax(fy); ty = ty[:, None]; tx = tx[None, :]
        out += amp * ((g[np.ix_(iy, ix)] * (1 - tx) + g[np.ix_(iy, ix + 1)] * tx) * (1 - ty) + (g[np.ix_(iy + 1, ix)] * (1 - tx) + g[np.ix_(iy + 1, ix + 1)] * tx) * ty)
        tot += amp; amp *= gain; fx *= 2; fy *= 2
    return out / tot
def norm(a): lo, hi = np.percentile(a, [2, 98]); return np.clip((a - lo) / (hi - lo), 0, 1)
yy, xx = np.mgrid[0:N, 0:N]; u = (xx + .5) / N * 2 - 1; v = (yy + .5) / N * 2 - 1
sheet = np.zeros((2 * N, 4 * N, 3))
def grains(count, small, big, long):
    g = np.zeros((N, N))
    for _ in range(count):
        cx, cy = np.clip(rng.normal(0, .40, 2), -.93, .93); cx = (cx + 1) * N / 2; cy = (cy + 1) * N / 2; s = small + rng.random() ** 6 * big; R = int(s * 2 * long + 2)
        x0, x1, y0, y1 = max(0, int(cx) - R), min(N, int(cx) + R + 1), max(0, int(cy) - R), min(N, int(cy) + R + 1)
        d = np.hypot((xx[y0:y1, x0:x1] - cx) / long, yy[y0:y1, x0:x1] - cy); g[y0:y1, x0:x1] = np.maximum(g[y0:y1, x0:x1], np.clip(s - d + .5, 0, 1) * (.3 + .7 * rng.random()))
    return g
for k in range(4):
    fil = norm(fbm(N, 2, 14, 4, .62)); fine = norm(fbm(N, 10, 40, 3, .6)); w = (fbm(N, 3, 3, 3) - .5) * .7
    body = np.exp(-((u / .50) ** 2 + ((v + w) / .42) ** 2)); rim = np.clip((1 - np.maximum(np.abs(u), np.abs(v))) / .25, 0, 1)
    dens = np.clip(body * (.30 + .85 * fil) * (.70 + .5 * fine), 0, 1) * rim
    sheet[:N, k * N:(k + 1) * N] = np.stack([grains(700, .55, 2.0, 1.5) * rim, dens, np.clip(.25 + .5 * fil + .3 * fine, 0, 1)], -1)
    cloud = norm(fbm(N, 3, 3, 5, .5)); wx = (fbm(N, 3, 3, 3) - .5) * .8; wy = (fbm(N, 3, 3, 3) - .5) * .8; rim = np.clip((1 - np.hypot(u, v)) / .35, 0, 1); rim = rim * rim * (3 - 2 * rim)
    dens = np.exp(-(((u + wx) / .55) ** 2 + ((v + wy) / .55) ** 2)) * (.45 + .6 * cloud) * rim
    sheet[N:, k * N:(k + 1) * N] = np.stack([grains(260, .5, .8, 1.0) * rim, np.clip(dens, 0, 1), np.clip(.35 + .5 * cloud, 0, 1)], -1)
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save("assets/tex/spatter.png", optimize=True)
