"""Bakes the backdrop from real terrain: the view from Gornergrat above Zermatt, Matterhorn ahead, with the Bernese Alps standing behind it.
Elevation: Terrain Tiles on AWS (Mapzen; EU-DEM, SRTM and others).
usage: python3 tools/make_mountains.py [preview.png]"""
import math, sys, io, urllib.request, concurrent.futures as cf
import numpy as np
from PIL import Image
Z, LIFT = 12, 1.35; _g = np.random.default_rng(7)
def frac(lat, lon): n = 2**Z; return (lon+180)/360*n, (1-math.asinh(math.tan(math.radians(lat)))/math.pi)/2*n
def get(a):
    q = urllib.request.Request('https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png' % (Z, *a), headers={'User-Agent': 'asset-fetch/1.0'})
    d = np.asarray(Image.open(io.BytesIO(urllib.request.urlopen(q, timeout=20).read())).convert('RGB')).astype(float); return a, d[..., 0]*256+d[..., 1]+d[..., 2]/256-32768
def soft(a, r): f, g = np.fft.fftfreq(a.shape[0]), np.fft.rfftfreq(a.shape[1]); return np.fft.irfft2(np.fft.rfft2(a)*np.exp(-2*(np.pi*r)**2*(f[:, None]**2+g[None]**2)), a.shape)
def bil(a, x, y): i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x-i, y-j; return (a[j, i]*(1-u)+a[j, i+1]*u)*(1-v)+(a[j+1, i]*(1-u)+a[j+1, i+1]*u)*v
class View:   # what you see from one place, looking along one compass bearing
    def __init__(s, lat, lon, bearing, up, tiles):
        fx, fy = frac(lat, lon); cx, cy = int(fx), int(fy); n = 2*tiles+1; H = np.zeros((n*256, n*256)); T = tiles
        with cf.ThreadPoolExecutor(12) as ex:
            for (x, y), d in ex.map(get, [(cx+i, cy+j) for i in range(-T, T+1) for j in range(-T, T+1)]): H[(y-cy+T)*256:(y-cy+T+1)*256, (x-cx+T)*256:(x-cx+T+1)*256] = d
        s.m = 156543.03*math.cos(math.radians(lat))/2**Z; s.px, s.py, s.b = (fx-cx+T)*256, (fy-cy+T)*256, math.radians(bearing)
        gy, gx = np.gradient(H, s.m); steep = np.clip((np.hypot(gx, gy)-.45)/.6, 0, 1); band = lambda r: (lambda a: a/a.std())(soft(_g.normal(size=H.shape), r))
        H = H+steep*((.5-np.abs(band(4.0)))*46+(.5-np.abs(band(2.0)))*26+band(1.0)*8)          # survey data is a little soft, so roughen the steep faces the way rock breaks up
        s.H = H; s.gy, s.gx = np.gradient(H, s.m); s.ao = np.clip(.62+(H-soft(H, 9))/170+(H-soft(H, 30))/700, .25, 1); s.eye = H[int(s.py), int(s.px)]+up
    def at(s, a, r, az): t = s.b+az; return bil(a, s.px+np.sin(t)*r/s.m, s.py-np.cos(t)*r/s.m)
    def lean(s, r, az): gx, gy = s.at(s.gx, r, az), s.at(s.gy, r, az); c, d = math.cos(s.b), math.sin(s.b); return gx*c+gy*d, gx*d-gy*c        # rise per metre: to the right, straight ahead (at the bearing)
near = View(45.9833, 7.7853, 281.0, 120, 3); far = View(46.6130, 7.9410, 175.0, 60, 3)     # Gornergrat; Mannlichen, facing Eiger, Monch and Jungfrau
R0, R1 = 2300., 19500.; ss = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
def scene(A, N, crisp):
    rg, az = np.meshgrid(950+np.arange(N)/(N-1)*2350, np.arange(A)/A*2*np.pi, indexing='ij'); v = (rg-950)/2350; r = R0*(R1/R0)**v; deg = np.degrees((az+np.pi) % (2*np.pi)-np.pi)
    step = (R1/R0)**(1/(N-1))
    def high(V, r, k): return np.maximum.reduce([V.at(V.H, np.clip(r*k**q, R0, R1), az) for q in (-.45, -.2, 0, .2, .45)])*.6+V.at(V.H, r, az)*.4 if crisp else V.at(V.H, r, az)     # keep ridge lines crisp
    y1 = (high(near, r, step)-near.eye)*rg/r; side = ss(24, 58, np.abs(deg))*(1-.35*ss(120, 165, np.abs(deg))); y1 = y1+np.maximum(0, y1+150)*side*.40             # taller walls left and right, the way ahead stays open
    v2 = np.clip((rg-2560)/740, 0, 1); r2 = 3300.*(15500/3300.)**v2; k2 = (15500/3300.)**(1/(N-1)*2350/740); g2 = .50-.36*np.exp(-((deg+12)/26)**2)
    y2 = (high(far, r2, k2)-far.eye)*rg/r2*g2+14; y2 = y2-900*(1-ss(2560, 2760, rg))                                                                         # the second range rises behind the first
    return rg, az, r, r2, y1, y2, side, g2
# ---- the mesh: heights, then which faces can ever be seen from the run, then the summits that fly a plume
A, N = 1200, 112; rg, az, r, r2, y1, y2, _, _ = scene(A, N, True); y = np.maximum(y1, y2)
seen = np.zeros(y.shape, bool)
for eye in (-12, 15, 55): e = (y*LIFT-eye)/rg; top = np.maximum.accumulate(e, 0); prev = np.vstack([np.full((1, A), -9.), top[:-1]]); seen |= e >= prev-.006
seen &= y*LIFT > -215; seen = seen | np.roll(seen, 1, 1) | np.roll(seen, -1, 1); seen[:-1] |= seen[1:].copy(); seen[1:] |= seen[:-1].copy(); quad = seen[:-1] | seen[1:]; quad = quad | np.roll(quad, -1, 1)
print('triangles %d of %d' % (quad.sum()*2, quad.size*2), 'y range', y.min().round(), y.max().round())
ang = np.where(y*LIFT > 60, y*LIFT/rg, 0); front = (az+np.pi) % (2*np.pi)-np.pi; order = np.argsort(-(ang*(1+2.5*np.exp(-(front/.75)**2))).ravel()); peaks = []       # mostly summits you look at
for k in order:
    i, j = divmod(int(k), A); a = az[i, j]
    if ang[i, j] <= 0 or len(peaks) >= 9: break
    if all(abs((a-b+np.pi) % (2*np.pi)-np.pi) > .20 for b, *_ in peaks): peaks.append((a, rg[i, j], y[i, j]))
print('plumes at', [round(math.degrees((a+np.pi) % (2*np.pi)-np.pi)) for a, *_ in peaks]); P = [len(peaks)]+[int(round(q)) for a, d, h in peaks for q in (math.sin(a)*d*8, h*LIFT*8, -math.cos(a)*d*8)]
with open('assets/mountains.bin', 'wb') as f: f.write(np.concatenate([[A, N], np.round(y*16).clip(-32000, 32000).ravel(), P]).astype('<i2').tobytes()); f.write(np.packbits(quad.ravel(), bitorder='little').tobytes())
# ---- the maps: which way the rock leans, where snow lies, how shut in it is
A2, N2 = 3072, 512; rg, az, r, r2, y1, y2, side, g2 = scene(A2, N2, False); back = y2 > y1
def pick(f): return np.where(back, f(far, r2), f(near, r))
l1, l2 = near.lean(r, az), far.lean(r2, az); right, ahead = [np.where(back, l2[k]*1.15, l1[k]*(1+side*.45)) for k in (0, 1)]; slope = np.hypot(right, ahead); AO = pick(lambda V, q: V.at(V.ao, q, az)); alt = pick(lambda V, q: V.at(V.H, q, az))
# gullies: noise smeared down the fall line
out, along = right*np.sin(az)+ahead*np.cos(az), right*np.cos(az)-ahead*np.sin(az)      # uphill away from us, uphill to the right
du, dv = along/(rg*2*np.pi/A2), out/(2350/N2); L = np.hypot(du, dv)+1e-6; du, dv = du/L, dv/L; W = _g.random((N2, A2)); W = (W+np.roll(W, 1, 1))/2; acc = W.copy(); cu, cv = np.meshgrid(np.arange(A2), np.arange(N2))
for sgn in (1, -1):
    x, q = cu.astype(float), cv.astype(float)
    for _ in range(11):
        i, j = np.round(x).astype(int) % A2, np.clip(np.round(q).astype(int), 0, N2-1); x += du[j, i]*sgn; q += dv[j, i]*sgn; acc += W[np.clip(np.round(q).astype(int), 0, N2-1), np.round(x).astype(int) % A2]
gully = (acc-acc.mean())/acc.std(); rough = np.clip((slope-.55)/.6, 0, 1)
gu = (np.roll(gully, -1, 1)-np.roll(gully, 1, 1))*.5; right2 = right+gu*np.cos(az)*rough*.42; ahead2 = ahead-gu*np.sin(az)*rough*.42
l = np.sqrt(1+right2**2+ahead2**2); nx, nz, ny = -right2/l, ahead2/l, 1/l            # game space: +x right, -z ahead
snow = .5+(1.02-slope)*.55+gully*.115*np.clip(slope*1.4-.3, 0, 1)+back*.07-(AO-.62)*.55+(alt-3000)/9000-np.clip(-nx*.5-nz*.3, -1, 1)*.05
print('rock share above the cloud %.2f' % (snow[np.maximum(y1, y2)*LIFT > -100] < .5).mean())
Image.fromarray((np.dstack([nx*.5+.5, nz*.5+.5, snow]).clip(0, 1)*255).astype('uint8')).save('assets/tex/mount_n.png')
Image.fromarray((AO*255).clip(0, 255).astype('uint8')).resize((1536, 256)).save('assets/tex/mount_ao.jpg', quality=88)
if len(sys.argv) > 1:     # quick panorama preview, 230 degrees
    W, Hh = 1840, 420; im = np.zeros((Hh, W)); el = np.degrees(np.arctan2(np.maximum(y1, y2)*LIFT, rg)); k = np.where(snow > .5, 1.0, .38)*np.clip(.35+nx*.5+ny*.35+nz*.3, .1, 1)*AO; k = k+(.75-k)*np.clip((rg-950)/2350, 0, 1)*.45
    for w in range(W):
        c = int((w/W-.5)*A2*.64) % A2; top = -8.
        for q in range(N2):
            if el[q, c] > top: y0, y1_ = [int(np.clip(Hh*.72-v*Hh/34, 0, Hh)) for v in (el[q, c], top)]; im[y0:y1_, w] = k[q, c]; top = el[q, c]
    Image.fromarray((im*255).clip(0, 255).astype('uint8')).save(sys.argv[1])
