"""Melt scallops for the ice cave: tiling cups with sharp ridges between them, the shape moving air and water leave on a glacier wall.
R, G: slope along and across the flow, B: height, 0 in the bottom of a cup and 1 on the highest ridge.   usage: python3 tools/make_ice.py [preview.png]"""
import sys
import numpy as np
from PIL import Image
N = 1024; rng = np.random.default_rng(7)

def soft(n, beta, seed):   # tiling smooth noise, about -1..1
    f = np.fft.fftfreq(n)*n; k = np.sqrt(f[:, None]**2+f[None]**2); k[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(n, n)))*k**(-beta/2)*(k > .5)).real
    return a/a.std()/2.2

def cups(nx, ny, wx, wy, skew, seed):
    """each cup is a paraboloid around its own centre; the surface is the lowest of them, so where two meet there is a crisp ridge"""
    r = np.random.default_rng(seed); y, x = np.mgrid[0:N, 0:N]/N; x = (x+wx) % 1*nx; y = (y+wy) % 1*ny
    jx = r.uniform(.08, .92, (ny, nx)); jy = r.uniform(.08, .92, (ny, nx)); size = r.uniform(.75, 1.45, (ny, nx)); sink = r.uniform(0, .22, (ny, nx))
    ix = np.floor(x).astype(int); iy = np.floor(y).astype(int); best = np.full((N, N), 9.)
    for oy in range(-2, 3):
        for ox in range(-2, 3):
            cx = (ix+ox) % nx; cy = (iy+oy) % ny
            dx = x-(ix+ox+jx[cy, cx]); dy = y-(iy+oy+jy[cy, cx])
            dx = np.where(dx > 0, dx*(1+skew), dx*(1-skew*.55))                    # steep on the lee side, long on the other: they read as overlapping shells
            best = np.minimum(best, (dx*dx+dy*dy)/size[cy, cx]+sink[cy, cx])
    return best

wx = soft(N, 5.6, 1)*.022; wy = soft(N, 5.6, 2)*.022
a = cups(9, 15, wx, wy, .42, 3); b = cups(23, 37, wx*1.2, wy*1.2, .35, 4)
where = np.clip(soft(N, 5.0, 5)*1.5+.35, 0, 1)                                           # small ones only in places
h = a/np.percentile(a, 99.7)+b/np.percentile(b, 99.7)*(.03+.13*where)+soft(N, 5.5, 6)*.10
f = np.fft.fftfreq(N); h = np.fft.ifft2(np.fft.fft2(h)*np.exp(-(f[:, None]**2+f[None]**2)*2*(np.pi*1.0)**2)).real   # ridges melt a little round
h = (h-h.min())/(np.percentile(h, 99.9)-h.min())
gx = (np.roll(h, -1, 1)-np.roll(h, 1, 1))*N/2/9; gy = (np.roll(h, -1, 0)-np.roll(h, 1, 0))*N/2/9     # slope per cup length
S = .24
im = np.dstack([.5+gx*S*.5, .5+gy*S*.5, h]); print('clipped %.4f' % np.mean((im < 0) | (im > 1)), 'slope rms', gx.std(), gy.std())
Image.fromarray((im.clip(0, 1)*255+.5).astype('uint8')).save('assets/tex/scallop.jpg', quality=90, subsampling=0)
if len(sys.argv) > 1:
    n = np.dstack([-gx*.5, -gy*.5, np.ones_like(gx)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    l = np.array([.6, -.5, .5]); l /= np.linalg.norm(l); d = (n@l).clip(0, 1); s = (n@np.array([.35, -.3, .88])).clip(0, 1)**60
    Image.fromarray(((d*.7+s*.5).clip(0, 1)*255).astype('uint8')).save(sys.argv[1])
