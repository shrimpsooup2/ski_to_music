"""Bakes the tiling height field, normals and hollows for the sea of clouds (scripts/cloud_sea.gd).
Cloud tops are heaps of puffs sitting on bigger puffs, so that is how the field is built: caps stamped on caps, three sizes deep.
usage: python3 tools/make_clouds.py [preview.png]"""
import sys
import numpy as np
from PIL import Image
N = 1024; out = 'assets/tex/'; rng = np.random.default_rng(23)
F = np.fft.fftfreq(N)[:, None], np.fft.fftfreq(N)[None]

def blur(a, s): return np.fft.ifft2(np.fft.fft2(a)*np.exp(-2*(np.pi*s)**2*(F[0]**2+F[1]**2))).real
def fbm(beta, lo, hi, seed):   # tiling noise, mean 0, deviation 1, waves per tile between lo and hi
    k = np.hypot(F[0], F[1])*N; k[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).normal(size=(N, N)))*k**(-beta/2)*np.exp(-(k/hi)**4)*(1-np.exp(-(k/lo)**4))).real
    return (a-a.mean())/a.std()
def sample(a, y, x):
    y0 = np.floor(y).astype(int); x0 = np.floor(x).astype(int); fy = y-y0; fx = x-x0; g = lambda j, i: a[(y0+j) % N, (x0+i) % N]
    return (g(0, 0)*(1-fx)+g(0, 1)*fx)*(1-fy)+(g(1, 0)*(1-fx)+g(1, 1)*fx)*fy
def puffs(n, r0, r1, wide, melt):
    """a heap of n round domes, radius r0..r1 px, a little wider than deep; where two meet they melt into a soft crease. Height in px."""
    acc = np.zeros((N, N)); k = 1/(melt*np.sqrt(r0*r1))
    for _ in range(n):
        R = r0*(r1/r0)**rng.random(); w = wide*rng.uniform(.75, 1.3); cy, cx = rng.random(2)*N; m = int(R*w)+2; a = rng.normal()*.4
        yy = np.arange(int(cy)-m, int(cy)+m+1); xx = np.arange(int(cx)-m, int(cx)+m+1); dy = (yy-cy)[:, None]; dx = (xx-cx)[None]
        u = (dx*np.cos(a)+dy*np.sin(a))/(R*w); v = (-dx*np.sin(a)+dy*np.cos(a))/R; z = R*.62*np.maximum(1-u*u-v*v, 0)**.75
        acc[np.ix_(yy % N, xx % N)] += np.exp(k*z)-1
    return np.log(acc+1)/k
def bend(a, amt, waves, seed): y, x = np.mgrid[:N, :N].astype(float); return sample(a, y+fbm(3.4, 3, waves, seed)*amt, x+fbm(3.4, 3, waves, seed+1)*amt*1.4)
def s01(a, lo, hi): t = np.clip((a-lo)/(hi-lo), 0, 1); return t*t*(3-2*t)

big = bend(puffs(150, 60, 130, 1.5, .10), 14, 9, 2)*.55 + fbm(3.2, 1.5, 6, 1)*5
mid = bend(puffs(1100, 20, 48, 1.3, .08), 7, 22, 4)
small = bend(puffs(6500, 8, 19, 1.15, .08), 3, 50, 6)
crest = s01(big-blur(big, 45), -9, 9)                       # crests boil, hollows lie still
h = big + mid*(.35+.45*crest) + small*(.22+.42*crest)*s01(mid-blur(mid, 16), -6, 5); h = blur(h, 1.0)
soft = blur(h, 14); lump = 1/(1+np.exp(-(h-soft+1.5)/3.0))      # hollows fill with mist, tops keep their detail
h = blur(h, 5)*(1-lump)+h*lump
lo, hi = np.percentile(h, [.05, 99.95]); H = np.clip((h-lo)/(hi-lo), 0, 1); print('relief %.1f px of %d = %.4f' % (hi-lo, N, (hi-lo)/N))
g = blur(h, 1.6); nx = (np.roll(g, -1, 1)-np.roll(g, 1, 1))/2; nz = (np.roll(g, -1, 0)-np.roll(g, 1, 0))/2
ao = sum(w*np.clip((h-blur(h, s))/(s*k), -1, 1) for s, k, w in ((9, .34, .28), (20, .30, .36), (48, .24, .36)))*.5+.5; ao = blur(ao, 2.5)
print('slope p99 %.2f, ao %.2f +- %.2f' % (np.percentile(np.hypot(nx, nz), 99), ao.mean(), ao.std()))
S = 1.2                                                    # stored slope range: +-S
Image.fromarray((H*255+.5).astype('uint8')).save(out+'cloud_h.png', optimize=True)
e = lambda a: np.clip(a/S*.5+.5, 0, 1)
Image.fromarray((np.dstack([e(nx), e(nz), np.clip(ao, 0, 1)])*255+.5).astype('uint8')).save(out+'cloud_n.jpg', quality=92, subsampling=0)
if len(sys.argv) > 1:
    n = 1/np.sqrt(1+nx**2+nz**2); L = np.array([-.55, .45, -.70]); L /= np.linalg.norm(L); d = np.clip(((-nx*L[0]+L[1]-nz*L[2])*n+.4)/1.4, 0, 1)
    Image.fromarray((np.clip(np.hstack([H, d*(.4+.6*ao)*1.2, ao]), 0, 1)*255).astype('uint8')).resize((1536*5//4, 512*5//4)).save(sys.argv[1])
