"""Turns raw CC0 Poly Haven downloads into the game's textures and rock meshes.
usage: python3 tools/make_textures.py <raw_dir>"""
import sys, json, math, random
import numpy as np
from PIL import Image, ImageFilter
raw = sys.argv[1]; out = 'assets/tex/'
random.seed(4); rng = np.random.default_rng(4)

def fbm(n, beta, seed):
    r = np.random.default_rng(seed); f = np.fft.fftfreq(n)*n
    k = np.sqrt(f[:, None]**2+f[None]**2); k[0, 0] = 1
    a = np.fft.ifft2(np.fft.fft2(r.normal(size=(n, n)))*k**(-beta/2)*(k > 1.5)).real
    a = (a-a.mean())/a.std(); return np.clip(.5+a*.19, 0, 1)

# tiling noise: R soft, G medium, B fine, A white-ish sparkle
N = 512
Image.fromarray((np.dstack([fbm(N, 3.6, 1), fbm(N, 2.8, 2), fbm(N, 1.8, 3), rng.random((N, N))])*255).astype('uint8'), 'RGBA').save(out+'noise.png')

Image.open(f'{raw}/snow_02_nor_gl.jpg').save(out+'snow_n.jpg', quality=90)
Image.open(f'{raw}/snow_field_aerial_nor_gl.jpg').save(out+'snow_far_n.jpg', quality=88)
for name, src in (('rock', 'marble_cliff_05'), ('crag', 'rock_face_03')):
    im = np.asarray(Image.open(f'{raw}/{src}_Diffuse.jpg').convert('RGB')).astype(float)/255
    g = im.mean(2, keepdims=True); g = np.clip((g-g.mean())*1.5+.36, .03, 1)
    im = g*np.array([.93, .97, 1.05])*.85 + im*.15
    Image.fromarray((np.clip(im, 0, 1)*255).astype('uint8')).save(out+name+'.jpg', quality=88)
    Image.open(f'{raw}/{src}_nor_gl.jpg').save(out+name+'_n.jpg', quality=88)
Image.open(f'{raw}/bark_diff.jpg').resize((512, 512)).save(out+'bark.jpg', quality=85)

# skies: keep the top half plus a sliver under the horizon
for name, src in (('sky_day', 'kloofendal_48d_partly_cloudy_puresky'), ('sky_dusk', 'qwantani_dusk_2_puresky'), ('sky_dawn', 'qwantani_sunset_puresky')):
    im = Image.open(f'{raw}/{src}.jpg').convert('RGB').resize((4096, 2048), Image.LANCZOS).crop((0, 0, 4096, 1088))
    im.save(out+name+'.jpg', quality=90)
    a = np.asarray(im.resize((512, 136))).astype(float).sum(2); v, u = np.unravel_index(a[:126].argmax(), a[:126].shape)
    print(name, 'sun u=%.3f v=%.3f' % (u/512, v/256))

# conifer branch card, assembled from scanned twigs; stem runs left -> right
d = Image.open(f'{raw}/twig_diff.png').convert('RGB'); a = Image.open(f'{raw}/twig_alpha.png').convert('L').resize(d.size)
d.putalpha(a); S = d.size[0]/700
boxes = [(130, 25, 302, 220), (455, 22, 660, 262), (212, 278, 452, 546), (440, 312, 672, 582)]
twigs = [d.crop(tuple(int(v*S) for v in b)) for b in boxes]
W, H = 1024, 640; card = Image.new('RGBA', (W, H), (52, 66, 30, 0))
def put(t, x, y, ang, size):
    k = size/t.size[1]; t = t.resize((max(1, int(t.size[0]*k)), int(size)), Image.LANCZOS)
    big = Image.new('RGBA', (int(size*2.2),)*2, (52, 66, 30, 0)); c = big.size[0]//2
    big.paste(t, (c-t.size[0]//2, c-t.size[1])); big = big.rotate(ang, Image.BICUBIC)
    lay = Image.new('RGBA', (W, H), (52, 66, 30, 0)); lay.paste(big, (int(x-c), int(y-c)))
    card.alpha_composite(lay)
stem = Image.new('RGBA', (W, H)); 
from PIL import ImageDraw
ImageDraw.Draw(stem).polygon([(0, H/2-9), (W*.93, H/2-2), (W*.93, H/2+2), (0, H/2+9)], fill=(70, 52, 36, 255)); card.alpha_composite(stem)
for i in range(34):
    t = i/33; x = 30+t*830; L = (300-170*t)*(0.55+.45*min(1, t*5))*random.uniform(.8, 1.1)
    for s in (1, -1): put(random.choice(twigs), x, H/2, -90+s*random.uniform(38, 62), L)
for i in range(12): put(random.choice(twigs), 60+i*68, H/2, -90+random.uniform(-14, 14), 170)
put(twigs[1], 850, H/2, -90, 175)
arr = np.asarray(card).astype(float); al = arr[..., 3]/255
snow = np.asarray(Image.fromarray((fbm(N, 2.6, 9)*255).astype('uint8')).resize((W, W), Image.BICUBIC)).astype(float)[:H]/255
fine = np.asarray(Image.fromarray((fbm(N, 1.4, 10)*255).astype('uint8')).resize((W, W))).astype(float)[:H]/255
dens = np.asarray(Image.fromarray((al*255).astype('uint8')).filter(ImageFilter.GaussianBlur(9))).astype(float)/255
m = np.clip((snow*.75+fine*.35+dens*.45-.80)*7, 0, 1)
shade = (.80+.2*fine)[..., None]*np.array([236, 243, 255])
rgb = arr[..., :3]*.80*(1-m[..., None]) + shade*m[..., None]
al = np.maximum(al, np.clip((m*dens-.18)*4, 0, 1))
Image.fromarray(np.dstack([rgb, al*255]).clip(0, 255).astype('uint8'), 'RGBA').save(out+'branch.png')

# rocks: gltf -> tiny normalised obj
CT = {5126: ('<f4', 4), 5123: ('<u2', 2), 5125: ('<u4', 4)}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def acc(g, b, i):
    q = g['accessors'][i]; v = g['bufferViews'][q['bufferView']]; t, s = CT[q['componentType']]; n = NC[q['type']]
    o = v.get('byteOffset', 0)+q.get('byteOffset', 0); st = v.get('byteStride', s*n)
    return np.ndarray((q['count'], n), t, b, o, (st, s)).copy()
for r in ('moon_rock_02', 'moon_rock_03', 'moon_rock_05', 'rock_09'):
    g = json.load(open(f'{raw}/{r}/{r}.gltf')); b = open(f'{raw}/{r}/{r}.bin', 'rb').read(); pr = g['meshes'][0]['primitives'][0]
    p = acc(g, b, pr['attributes']['POSITION']); n = acc(g, b, pr['attributes']['NORMAL']); ix = acc(g, b, pr['indices']).ravel()
    c = (p.max(0)+p.min(0))/2; p = (p-c)/((p.max(0)-p.min(0))[[0, 2]].max()/2)
    with open(f'assets/models/{r}.obj', 'w') as f:
        f.writelines('v %.4f %.4f %.4f\n' % tuple(v) for v in p); f.writelines('vn %.3f %.3f %.3f\n' % tuple(v) for v in n)
        f.writelines('f %d//%d %d//%d %d//%d\n' % (a, a, b_, b_, c_, c_) for a, b_, c_ in ix.reshape(-1, 3)+1)
    print(r, len(p), 'verts', len(ix)//3, 'tris', p.min(0), p.max(0))
