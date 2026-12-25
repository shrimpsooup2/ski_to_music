"""Synthesises the soundtrack (126 BPM, F# minor, 54 bars) and the two looping ambiences.
The arrangement is written around the level: the big silences are where the player is in the air.
usage: python3 tools/make_music.py"""
import numpy as np, subprocess, os, wave
SR = 44100; BPM = 126; B = 60/BPM; BARS = 54; rng = np.random.default_rng(7)
T = int((BARS*4*B+2)*SR); OUT = 'assets/audio/'
def mtof(m): return 440*2**((m-69)/12)
def tt(d): return np.arange(int(d*SR))/SR
def filt(x, fc, kind='lp', q=1):
    """FFT filter; fc constant."""
    n = len(x); X = np.fft.rfft(x, n+2048); f = np.fft.rfftfreq(n+2048, 1/SR)
    h = 1/np.sqrt(1+(f/fc)**(4*q)) if kind == 'lp' else 1/np.sqrt(1+(fc/np.maximum(f, 1))**(4*q))
    return np.fft.irfft(X*h, n+2048)[:n]
class Track:
    def __init__(s): s.l = np.zeros(T); s.r = np.zeros(T)
    def add(s, x, beat, g=1, pan=0):
        i = int(beat*B*SR); x = x[:max(0, T-i)]
        s.l[i:i+len(x)] += x*g*np.cos((pan+1)*np.pi/4)*1.414; s.r[i:i+len(x)] += x*g*np.sin((pan+1)*np.pi/4)*1.414
drums, bass, mus, lead, fx = (Track() for _ in range(5))

# ---------- instruments
def saw(f, d, ph=0., bright=1.):
    t = tt(d); k = min(40, int(15000*bright/f)); y = np.zeros(len(t))
    for h in range(1, k+1): y += np.sin(2*np.pi*f*h*t+ph*h)/h*(1-.5*h/k)
    return y*.6
_c = {}
def sup(m, d, bright=1.):
    key = (m, round(d, 4), bright)
    if key not in _c:
        l = r = 0
        for i, c in enumerate((-.16, -.09, -.03, .04, .10, .17)):
            w = saw(mtof(m+c), d, rng.random()*6, bright)
            if i % 2: l = l+w
            else: r = r+w
        _c[key] = (l/3, r/3)
    return _c[key]
def env(n, a, d, s=0., rel=.02):
    t = np.arange(n)/SR; e = np.minimum(1, t/max(a, 1e-4))*(s+(1-s)*np.exp(-t/d)); k = min(n, int(rel*SR)); e[-k:] *= np.linspace(1, 0, k); return e
t = tt(.42); kick = np.sin(2*np.pi*(47*t+ (150/28)*(1-np.exp(-28*t)) + (900/300)*(1-np.exp(-300*t))))*np.exp(-t*7.5); kick = np.tanh(kick*2.0)*.9
n = rng.normal(size=int(.32*SR)); t = tt(.32)
snare = np.tanh((filt(n, 1400, 'hp')*np.exp(-t*17)*.75+np.sin(2*np.pi*(190*t+4*(1-np.exp(-40*t))))*np.exp(-t*22)*.8)*1.3)
clap = filt(filt(n, 900, 'hp'), 6500)*sum(np.where(t > o, np.exp(-(t-o)*(90 if o < .03 else 16)), 0) for o in (0, .012, .024, .032))*.7
def hat(d): t = tt(d*3); return filt(rng.normal(size=len(t)), 8200, 'hp')*np.exp(-t/d)*.55
ch, oh = hat(.028), hat(.11)
def crash(d=2.6): t = tt(d); return filt(rng.normal(size=len(t)), 4200, 'hp')*np.exp(-t*1.9)*.55
def boom(): t = tt(2.2); return np.tanh(np.sin(2*np.pi*(34*t+9*(1-np.exp(-6*t))))*np.exp(-t*1.9)*1.8)
def tom(m): t = tt(.35); f = mtof(m); return np.sin(2*np.pi*(f*t+3*(1-np.exp(-30*t))))*np.exp(-t*9)
def riser(beats):
    t = tt(beats*B); u = t/t[-1]; x = rng.normal(size=len(t)); y = np.zeros(len(t))
    for i, fc in enumerate((700, 1500, 3000, 6000, 11000)): y += filt(filt(x, fc*.7, 'hp'), fc)*np.exp(-((u*4-i)**2)*1.2)
    return y*u**1.6*.9 + np.sin(2*np.pi*np.cumsum(180*2**(u*2.6))/SR)*u**2*.10
def pluck(m, d=.4, b=1.): 
    t = tt(d); f = mtof(m); y = np.zeros(len(t))
    for h in range(1, 14): y += np.sin(2*np.pi*f*h*t)*np.exp(-t*(5+h*2.6/b))/h**.9
    return y*env(len(t), .002, 9, 1)*.5
def bell(m, d=1.6):
    t = tt(d); f = mtof(m); return (np.sin(2*np.pi*f*t+2.2*np.sin(2*np.pi*f*3.5*t)*np.exp(-t*5))*np.exp(-t*3.2)+.4*np.sin(4*np.pi*f*t)*np.exp(-t*4))*.45
def lead_note(m, d):
    t = tt(d); vib = 1+.004*np.sin(2*np.pi*5.5*t)*np.clip(t*4-.6, 0, 1); ph = 2*np.pi*np.cumsum(mtof(m)*vib)/SR; y = 0
    for h in range(1, 16): y = y + np.sin(ph*h)/h*(1 if h % 2 else .55) + .5*np.sin(ph*h*1.006+h)/h
    return y*env(len(t), .006, .5, .55, .03)*.32
def bassn(m, d, grit=1.):
    t = tt(d); f = mtof(m); y = np.sin(2*np.pi*f*t)*1.0
    for h in range(2, 16): y += np.sin(2*np.pi*f*h*t)/h*.9*np.exp(-t*(1.5+h*1.1)/grit)
    return np.tanh(y*1.3)*env(len(t), .004, .5, .6, .015)*.62

# ---------- harmony   F#m  D  A  E   (vi IV I V of A)
CH = [([54, 61, 64, 69, 73], 30), ([54, 57, 62, 66, 74], 26), ([57, 61, 64, 69, 73], 33), ([56, 59, 64, 68, 71], 28)]
ARP = [0, 2, 3, 4, 3, 2, 4, 1]
HOOK = [(0, 73, .75), (.75, 73, .25), (1, 76, .5), (1.5, 73, .5), (2, 71, .75), (2.75, 69, .75), (3.5, 71, .5),
        (4, 69, .75), (4.75, 69, .25), (5, 73, .5), (5.5, 69, .5), (6, 66, 1.), (7, 69, .5), (7.5, 71, .5),
        (8, 73, .75), (8.75, 73, .25), (9, 76, .5), (9.5, 78, .5), (10, 81, .75), (10.75, 78, .75), (11.5, 76, .5),
        (12, 76, .75), (12.75, 75, .25), (13, 76, .5), (13.5, 71, .5), (14, 68, 1.), (15, 71, 1.)]
def chords(bar, stab=False, g=1., bright=1.):
    notes, _ = CH[bar % 4]
    pat = [(0, .7), (.75, .7), (1.5, .45), (2.25, .7), (3, .45), (3.5, .45)] if stab else [(0, 4)]
    for o, d in pat:
        for m in notes:
            l, r = sup(m, d*B, bright); e = env(len(l), .004 if stab else .25, .35 if stab else 9, .5 if stab else 1, .04 if stab else .25)
            mus.add(l*e, bar*4+o, g*.17, -.8); mus.add(r*e, bar*4+o, g*.17, .8)
def arp(bar, g=1., oct=12, b=1.):
    notes, _ = CH[bar % 4]
    for i in range(16):
        m = notes[ARP[i % 8]]+oct; mus.add(pluck(m, .35, b), bar*4+i*.25, g*(.30 if i % 4 else .4), .55*np.sin(i*1.9))
        mus.add(pluck(m, .3, b*.6), bar*4+i*.25+.75, g*.11, -.7*np.sin(i*1.9))
def bassline(bar, pat, g=1., grit=1.):
    _, r = CH[bar % 4]
    for o, d, k in pat: bass.add(bassn(r+k, d*B, grit), bar*4+o, g)
def hook(bar0, g=1., oct=0, bars=4):
    for o, m, d in HOOK:
        if o < bars*4:
            x = lead_note(m+oct, d*B*.95); lead.add(x, bar0*4+o, g*.62, .08)
            lead.add(x, bar0*4+o+.75, g*.16, -.7); lead.add(x, bar0*4+o+1.5, g*.08, .7)
def beat(bar, k=(0, 1, 2, 3), s=(1, 3), h=True, o=True, g=1.):
    for b in k: drums.add(kick, bar*4+b, .95*g)
    for b in s: drums.add(snare, bar*4+b, .55*g); drums.add(clap, bar*4+b, .5*g, .1)
    if h:
        for i in range(16): drums.add(ch, bar*4+i*.25, (.34 if i % 2 == 0 else .19)*g, .3)
    if o:
        for b in range(4): drums.add(oh, bar*4+b+.5, .38*g, -.2)
def hit(b, g=1.): fx.add(crash(), b, .5*g); fx.add(boom(), b, .75*g)
OFF8 = [(.5, .45, 0), (1.5, .45, 0), (2.5, .45, 0), (3.5, .45, 0)]
ROLL = [(i*.5+.25*j, .24, 12 if (i % 4 == 3 and j) else 0) for i in range(8) for j in (0, 1) if not (i % 2 == 0 and j == 0)]
DROP = [(0, .7, 0), (.75, .7, 0), (1.5, .45, 12), (2, .2, 0), (2.25, .7, 0), (3, .45, 0), (3.5, .45, 7)]

# ---------- arrangement
for b in range(0, 4):                                   # intro
    arp(b, .55+.12*b, 12, .5+.2*b); chords(b, g=.28, bright=.35)
    if b >= 2: beat(b, s=(), h=b == 3, o=False, g=.8)
for i in range(4): drums.add(tom(50-i*3), 15+i*.25, .5)
hit(16, .6)
for b in range(4, 12):                                  # verse
    beat(b); bassline(b, OFF8, .85); arp(b, .8, 12, .9); chords(b, g=.25, bright=.4)
    if b >= 8: hook(8, .55) if b == 8 else None
fx.add(riser(4), 44, .5)
for b in range(12, 15):                                 # build: rollers under the skis
    chords(b, True, .6+.15*(b-12), .7); arp(b, .8, 24, 1.1)
    for i in range({12: 4, 13: 4, 14: 8}[b]): 
        s = 4/{12: 4, 13: 4, 14: 8}[b]; drums.add(snare, b*4+i*s, .4+.03*i); drums.add(kick, b*4+i*s, .7) if s == 1 else None
fx.add(riser(12), 48, .8)
fx.add(boom(), 60, .6); fx.add(crash(3.5), 60, .35)     # beat 60: big air. nearly silent
for i, m in enumerate((81, 78, 76, 73)): mus.add(bell(m), 60+i, .5, (-.5, .5)[i % 2]); mus.add(bell(m-12), 60+i+.5, .25)
fx.add(riser(1.5)[::-1]*.0+riser(1.5), 62.5, .7)
for b in range(16, 24):                                 # drop 1
    if b in (16, 20): hit(b*4)
    beat(b); bassline(b, DROP, 1., 1.6); chords(b, True, .95); arp(b, .45, 24)
hook(16, 1.); hook(20, 1.)
for i in range(8): drums.add(snare, 94+i*.25, .25+.05*i)
hit(96, .7)
for b in range(24, 32):                                 # ice cave
    chords(b, g=.42, bright=.3); notes, r = CH[b % 4]; bass.add(bassn(r, 3.8*B, .4), b*4, .5)
    for i, k in enumerate((4, 2, 3, 1)): mus.add(bell(notes[k]+12), b*4+i, .42, .6*(-1)**i); mus.add(bell(notes[k]+12, 1.), b*4+i+.75, .16, -.6*(-1)**i); mus.add(bell(notes[k]+24, .8), b*4+i+1.5, .07)
    if b >= 28: beat(b, k=(0, 2), s=(), h=True, o=False, g=.65); arp(b, .45, 12, .5)
    else: drums.add(tom(38), b*4, .6); drums.add(tom(38), b*4+2.5, .35)
fx.add(riser(8), 120, .45); hit(128, .5)
for b in range(32, 35):                                 # build 2
    chords(b, True, .6+.15*(b-32), .8); bassline(b, OFF8, .6)
    for i in range(4 if b < 34 else 8): 
        s = 1 if b < 34 else .5; drums.add(snare, b*4+i*s, .4+.03*i); drums.add(kick, b*4+i, .75) if i < 4 else None
fx.add(riser(12), 128, .85)
fx.add(boom(), 140, .6); fx.add(crash(3.5), 140, .35)
for i, m in enumerate((85, 81, 78, 76)): mus.add(bell(m), 140+i, .5, (-.5, .5)[i % 2]); mus.add(bell(m-12), 140+i+.5, .25)
fx.add(riser(1.5), 142.5, .7)
for b in range(36, 48):                                 # drop 2: everything
    if b in (36, 40, 44): hit(b*4)
    beat(b); bassline(b, DROP if b % 4 != 3 else ROLL, 1., 1.9); chords(b, True, 1.); arp(b, .6, 24, 1.2)
    drums.add(kick, b*4+2.5, .7) if b >= 40 else None
    if b % 4 == 3:
        for i in range(4): drums.add(tom(52-i*3), b*4+3+i*.25, .55, .4-.25*i)
hook(36, 1.); hook(40, 1.); hook(44, 1.); hook(44, .4, 12); hook(40, .25, 12)
hit(192, .9)
for b in range(48, 52): arp(b, .8-.12*(b-48), 12, .8); chords(b, g=.4, bright=.45); beat(b, s=(), o=False, g=.7) if b < 50 else None
hook(48, .5, 0, 4)
chords(52, g=.4, bright=.4)
for i, m in enumerate((69, 73, 76, 81)): mus.add(bell(m, 2.6), 208+i*.25, .4, .3*(-1)**i)

# ---------- mix: sidechain, room, limiter
sc = np.ones(T); d = np.arange(int(.30*SR))/(.30*SR); duck = 1-.78*(1-d)**1.6
for b in range(216):
    bar = b//4
    if 4 <= bar < 12 or 16 <= bar < 24 or 36 <= bar < 50 or bar in (12, 13, 14, 32, 33, 34) or (28 <= bar < 32 and b % 2 == 0):
        i = int(b*B*SR); n = min(len(duck), T-i); sc[i:i+n] = np.minimum(sc[i:i+n], duck[:n])
def room(x, seed, d=1.7):
    r = np.random.default_rng(seed); t = tt(d); ir = filt(filt(r.normal(size=len(t))*np.exp(-t*3.6), 6000), 250, 'hp'); ir /= np.sqrt((ir**2).sum())
    n = 1 << int(np.ceil(np.log2(len(x)+len(ir)))); return np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(ir, n), n)[:len(x)]
def mix(ch, seed):
    g = lambda tr: getattr(tr, ch); m = filt(g(mus), 130, 'hp')*sc; ld = g(lead)*(sc*.5+.5); f = g(fx)
    wet = room(m*.7+ld*.8+f*.35+filt(g(drums), 500, 'hp')*.16, seed)
    return g(drums)*.92+g(bass)*sc*.72+m*.95+ld*.85+f*.75+wet*.30
L, R = mix('l', 1), mix('r', 2); L = filt(L, 28, 'hp'); R = filt(R, 28, 'hp')
k = 1.55/np.percentile(np.abs(np.r_[L, R]), 99.7); L, R = np.tanh(L*k*.8)*.93, np.tanh(R*k*.8)*.93
f = np.ones(T); q = int(2.*SR); f[-q:] = np.linspace(1, 0, q)
def save(name, x, r=None, q=5):
    r = x if r is None else r; a = (np.clip(np.stack([x, r], 1), -1, 1)*32767).astype('<i2')
    with wave.open('/tmp/_s.wav', 'wb') as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(a.tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/_s.wav', '-c:a', 'libvorbis', '-q:a', str(q), OUT+name+'.ogg'], check=True)
save('first_tracks', L*f, R*f); print('music %.1fs' % (T/SR), os.path.getsize(OUT+'first_tracks.ogg')//1024, 'KB')

# ---------- wind and carving loops (other effects: make_sfx.py)
def norm(x, g=.9): return x/np.abs(x).max()*g
def loop(x, k=8000): u = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k]*np.sqrt(u)+x[-k:]*np.sqrt(1-u); return y
x = rng.normal(size=int(2.2*SR)); save('carve', norm(loop(filt(filt(x, 900, 'hp'), 5200)*(1+.35*filt(rng.normal(size=len(x)), 25)*20)), .8))
save('wind', norm(loop(filt(filt(rng.normal(size=int(4.2*SR)), 180, 'hp'), 700)*(1+.5*np.sin(2*np.pi*np.arange(int(4.2*SR))/SR*.5))), .7))
