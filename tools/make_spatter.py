#!/usr/bin/env python3
"""Bakes assets/tex/spatter.png: four puffs of thrown snow (2 x 2). R flying grains, G powder density, B light from above, all fading out before the cell ends."""
import numpy as np
from PIL import Image
N = 256; rng = np.random.default_rng(11)
def fbm(n, start, octaves, gain=0.55):
    out = np.zeros((n, n)); amp = 1.0; tot = 0.0; f = start
    for _ in range(octaves):
        g = rng.random((f + 3, f + 3)); x = np.linspace(0, f, n, endpoint=False); i = x.astype(int); t = x - i; t = t * t * (3 - 2 * t)
        a = g[np.ix_(i, i)]; b = g[np.ix_(i, i + 1)]; c = g[np.ix_(i + 1, i)]; d = g[np.ix_(i + 1, i + 1)]; ty = t[:, None]; tx = t[None, :]
        out += amp * ((a * (1 - tx) + b * tx) * (1 - ty) + (c * (1 - tx) + d * tx) * ty); tot += amp; amp *= gain; f *= 2
    return out / tot
yy, xx = np.mgrid[0:N, 0:N]; u = (xx + .5) / N * 2 - 1; v = (yy + .5) / N * 2 - 1
sheet = np.zeros((2 * N, 2 * N, 3))
for k in range(4):
    wx = (fbm(N, 3, 4) - .5) * .9; wy = (fbm(N, 3, 4) - .5) * .9; r = np.hypot(u + wx, v + wy); rim = np.clip((1 - np.hypot(u, v)) / .22, 0, 1)
    billow = 1 - np.abs(fbm(N, 5, 5) * 2 - 1); dens = np.clip(1.15 - r * 1.25 + (billow - .72) * 1.5 + (fbm(N, 24, 3) - .5) * .5, 0, 1) * rim
    light = np.zeros((N, N)); acc = np.zeros(N)
    for y in range(N): acc = acc * .955 + dens[y] * .045; light[y] = np.exp(-acc * 3.6)       # snow above shades the snow below
    gy, gx = np.gradient(dens); light = np.clip(light * .85 + gy * 5.0 + .12, 0, 1)
    grains = np.zeros((N, N))
    for _ in range(520):
        a = rng.random() * 2 * np.pi; q = rng.random() ** .62 * .93; cx = (np.cos(a) * q + 1) * N / 2; cy = (np.sin(a) * q + 1) * N / 2; s = .55 + rng.random() ** 5 * 3.4 * (1.1 - q); R = int(s * 3 + 2)
        x0, x1, y0, y1 = max(0, int(cx) - R), min(N, int(cx) + R + 1), max(0, int(cy) - R), min(N, int(cy) + R + 1)
        w = .75 + .5 * rng.random(); d = np.hypot((xx[y0:y1, x0:x1] - cx) * w, (yy[y0:y1, x0:x1] - cy) / w); grains[y0:y1, x0:x1] = np.maximum(grains[y0:y1, x0:x1], np.clip(s - d + .5, 0, 1) * (.35 + .65 * rng.random()))
    oy, ox = (k // 2) * N, (k % 2) * N; sheet[oy:oy + N, ox:ox + N] = np.stack([grains, dens, light], -1)
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save("assets/tex/spatter.png", optimize=True)
