"""What a season does to a ski: assets/tex/ski.jpg, a tile of 25 cm across the ski (x) and 50 cm along it (y).
R: scuffs and hairline scratches, G: where dry snow settles, B: fibres of the core and the grind of the base.   usage: python3 tools/make_ski.py [preview.png]"""
import sys
import numpy as np
from PIL import Image, ImageDraw
N = 512; r = np.random.default_rng(23)

def noise(beta, sx, sy, seed):   # tiling smooth noise 0..1. sx, sy: how much it is squeezed on each axis
    f = np.fft.fftfreq(N)*N; k = np.hypot(f[None]/sx, f[:, None]/sy); k[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N)))*k**(-beta/2)*(k > .5)).real
    lo, hi = np.percentile(a, [1, 99]); return ((a-lo)/(hi-lo)).clip(0, 1)

def scratches(n, long, tilt, bright):   # drawn at 4x on a 3 x 3 sheet so that they tile and stay hair thin
    S = 4; im = Image.new('L', (N*S, N*S)); d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = r.uniform(0, N*S, 2); l = long*S*r.uniform(.25, 1); a = r.normal(0, tilt); b = r.normal(0, .06); v = int(255*bright*r.uniform(.25, 1)); w = 1+int(r.random()**4*5)
        p = [(x+np.sin(a+b*t)*l*t, y+np.cos(a+b*t)*l*t) for t in np.linspace(0, 1, 8)]
        for ox in (-N*S, 0, N*S):
            for oy in (-N*S, 0, N*S): d.line([(q[0]+ox, q[1]+oy) for q in p], fill=v, width=w)
    return np.asarray(im.resize((N, N), Image.BOX))/255.

wear = noise(3.2, 1, 1, 1)
scuff = scratches(150, 190, .10, .9)*(.35+.65*wear)+scratches(260, 30, .5, .8)*(wear > .55)*wear+.16*noise(1.2, 1, .12, 2)*wear
big = noise(3.4, 1, .7, 3); fine = noise(1.1, 1, 1, 4); snow = (big*.72+fine*.28)
grain = noise(1.5, 1, .03, 5)*.7+noise(2.4, 1, .10, 6)*.3
im = np.dstack([scuff.clip(0, 1), ((snow-snow.min())/(snow.max()-snow.min())), grain])
Image.fromarray((im.clip(0, 1)*255+.5).astype('uint8')).save('assets/tex/ski.jpg', quality=84, subsampling=0)
if len(sys.argv) > 1: Image.fromarray((np.hstack([im[..., i] for i in range(3)]).clip(0, 1)*255).astype('uint8')).save(sys.argv[1])
