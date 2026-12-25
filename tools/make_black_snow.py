"""Writes levels/black_snow.json, the first level. The song: 160 bpm, 4/4, 77 bars, a kick on every beat and a clap on 1 and 3 of each bar (counting from 0).
0 calm | 32 the beat comes in | 96 the kick drops out | 128 drop | 192 it builds | 208 one bar of nothing | 212 second drop | 276 everything | 308 last hit.
Jumps leave on a kick, clear their obstacle on the clap and land on the next kick. Corners start on claps.
Only the plain obstacles: logs, rocks, trees, crevasses, ramps, rollers, banners. What makes each part of the song a different ride is the shape of the land:
a winding gully | banked corners and moguls | a halfpipe whose floor opens up | swinging through the glacier | knife edges over the clouds | cliff steps | riding the canyon walls | rollers and moguls | a high way and a low way | from ridge to ridge | and from 276 on all of it.
Run: python3 tools/make_black_snow.py && godot --headless -s tests/run_bot.gd -- level=black_snow
With the song as an argument it also writes the two sound files: python3 tools/make_black_snow.py song.mp3"""
import json, os, subprocess, sys
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
ev, ctr, do, tips = [], [[0, 0]], [], []
cx = 0.0
def E(b, t, **k): ev.append(dict(b=b, t=t, **k))
def cut(b, dx, n):                # the corridor swings sideways by dx metres, starting on beat b
    global cx
    ctr.append([b, cx]); cx = round(cx + dx, 2); ctr.append([round(b + n, 3), cx])
def log(b): E(b, 'log'); do.append([b - 1, 'jump'])
def gap(b, n=1.0): E(round(b - n / 2, 3), 'gap', len=n); do.append([b - 1, 'jump'])
def dbl(b, n=2.0): E(round(b + .4, 3), 'gap', len=n); do.append([b, 'jump']); do.append([b + 1.1, 'double'])      # jump on b, again on b+1, land on b+3
def fly(b, air): E(b, 'kicker', air=air)
def chasm(b): fly(b, 4); E(b + .5, 'gap', len=1.8)      # short enough to clear it even if you steer hard the whole way, which makes you drop faster
def slam(b): fly(b, 4); E(b + 2.75, 'arch', clear=4.0); do.append([b + 1.6, 'slam'])      # a long flight, then a banner you only fit under if you slam
def fin(b, x, n): E(b, 'fin', x=x, len=n)
def rock(b, x): E(b, 'rock', x=x)
def tree(b, x): E(b, 'tree', x=x)
def pil(b, x): E(b, 'pillar', x=x)
def rolls(a, b, n=1): [E(q, 'roll', **({'n': n} if n > 1 else {})) for q in range(a, b)]
def pad(b): E(b, 'pad')
def ledge(b, h=2.6, air=1): E(b, 'ledge', h=h, air=air)                          # a cliff. You come down "air" beats later
def pipe(b, n, up, swing=4, **k): E(b, 'pipe', len=n, up=up, swing=swing, **k)  # both sides curl up. Let go and you swing from one to the other in "swing" beats
def corner(b, dx, n=3, up=4.2):                                                  # a sharp corner with a bank on the outside that carries you round
    cut(b, dx, n); E(b - 1, 'pipe', len=round(n + 1.7, 3), up=up, side=-1 if dx > 0 else 1, swing=4)
def hole(b, n, x0, x1, **k): E(b, 'hole', len=n, **{'from': x0, 'to': x1}, **k)  # part of the floor is missing
def lean(b, n, by): E(b, 'lean', len=n, by=by)
def moguls(b, n, h=.9): E(b, 'moguls', len=n, h=h)
def deck(b, n, x, side, h=2.6): E(b, 'deck', len=n, x=x, side=side, h=h)
def over(a, b): E(a, 'gap', len=round(b - a, 3))                                 # nothing under you from a to b
def jump(*bs): do.extend([b, 'jump'] for b in bs)
def tip(b, keys, text): tips.append([b, keys, text])

# ---- 0 before sunrise. a gully that winds down between the trees, and at its end the ground drops away: you land with the beat
pipe(5, 24.5, 2.6); cut(9, 6, 5); cut(15, -9, 5); cut(21, 9, 4.5); cut(26, -6, 3.5)
for b, x in ((13, .45), (17.5, -.45), (22.5, .5), (27, -.48)): tree(b, x)
ledge(30, 5.5, 2); tip(7.5, 'A D', 'steer')
# ---- 32 the beat. banked corners, then moguls between the trees
pad(32); corner(33.5, 17); log(39); corner(41.5, -18); log(47); corner(49.5, 18, 2.8)
moguls(53, 8.6, 1.2)
for b, x in ((55, .5), (58, -.5), (61, .5)): tree(b, x)
ledge(62, 6, 2); tip(36.4, 'SPACE', 'jump')
# ---- 64 a halfpipe, and its floor opens up
pad(64); pipe(65, 22, 4.6)
hole(69, 5, -.4, .4); rock(75.5, -.1); hole(77, 4.6, -1, .15); rock(83, .1); hole(84, 3.6, -.34, .34)
slam(88); ledge(94, 5, 2)
tip(65.5, 'A D', 'ride up the side'); tip(85, 'hold SPACE then W', 'slam down')
# ---- 96 no kick. the glacier is one long tube: go up one side, let go, and it swings you across, once a bar
pipe(96.5, 15, 3.2)
for b in (99, 103, 107): pil(b, 0)
tip(96.8, 'A', 'up the side, then let go')
# ---- 112 out over the clouds, along the edge of the ridge
ledge(112, 9, 4); over(112.6, 115.2); cut(116.5, 6, 3.5); lean(116.5, 4, -.22); gap(121.5); cut(122.6, -5, 2); fly(124, 4); over(124.5, 127)
# ---- 128 drop. cliff steps: off on the kick, down on the clap
pad(128); ledge(130, 8.5, 2); cut(132.5, 7, 2.5); ledge(134, 8.5, 2); [ledge(b) for b in (138, 140)]
for b, x in ((137.2, -.5), (139.6, .5)): rock(b, x)
corner(144, -20, 2.8); log(148); tip(142.6, 'SHIFT A D', 'turn harder')
[ledge(b) for b in (150, 152)]; rock(151.6, -.68); ledge(154, 7, 2)
# ---- 156 the canyon has no floor. ride its walls, and change sides when they end
pad(160); pipe(157, 30, 5)
hole(161.3, 5.4, -.25, 1); hole(168, 6.5, -1, .25); hole(176, 4.4, -.42, .42); rock(178, -.7); hole(182, 4.4, -.42, .42); rock(184, .7)
slam(188)
# ---- 192 it builds: rollers, moguls, and then the song stops and so does the ground
rolls(192, 197); cut(192.4, 9, 3); rock(195, -.5); rock(197.5, .5); moguls(198, 8, 1.4)
for b, x in ((200, .5), (202, -.5), (204, .5)): tree(b, x)
chasm(208)
# ---- 212 second drop. the piste splits: the high way has to be jumped, the low way has to be steered
pad(212); deck(214, 9.5, 0, 1); hole(217.4, 1.1, 0, 1, sheer=1); hole(220.4, 1.1, 0, 1, sheer=1)
for b, x in ((217, -.7), (219, -.28), (221, -.7)): rock(b, x)
jump(217, 220); dbl(228); corner(232.4, 19, 2.8); log(237); corner(238.6, -19, 2.8); slam(244)
tip(223.8, 'hold SPACE then S', 'jump again in the air')
# ---- 248 from ridge to ridge
pad(248); cut(249, -12, 2.6)
for b, dx in ((257, 7), (261, -7.5), (265, 7)): over(b + .35, b + 1.6); cut(b, dx, 1.9); jump(b)
fly(268, 4); over(268.5, 271); rolls(273, 276)
# ---- 276 all of it, and a last cliff that lets you down on the last note
pad(276); pipe(276.5, 13.5, 5.2); rock(279.9, -.4); rock(284.8, .4); hole(277.8, 4.4, -.2, 1); hole(282.8, 4.2, -1, .2); hole(287.4, 3.2, -.2, 1)
[ledge(b) for b in (291, 293, 295)]; rock(292.6, .42); rock(294.6, -.42); rock(296.8, .42)
corner(297.3, 20, 2.6); log(301); ledge(303, 24, 5)
E(308, 'finish')

SPEED = [[0, .05], [4, .32], [10, .62], [24, .80], [32, .92], [62, .98], [90, 1.02], [97, .94], [122, .98], [128, 1.12], [190, 1.15], [206, 1.18], [212, 1.22], [272, 1.26], [276, 1.32], [306, 1.36], [311, 1.05], [317, .5], [325, .05]]
def at(k, b):
    for (b0, v0), (b1, v1) in zip(k, k[1:]):
        if b <= b1: return v0 + (v1 - v0) * max(0, b - b0) / (b1 - b0)
    return k[-1][1]
PADS = [e['b'] for e in ev if e['t'] == 'pad']; KICK = [[0, 0], [.7, .14], [4, .14], [8, 0]]      # a speed pad: 14% faster within a quarter of a second, held for a bar
speed = [[b, round(at(SPEED, b) * (1 + sum(at(KICK, b - p) for p in PADS if 0 <= b - p <= 8)), 4)] for b in sorted({q[0] for q in SPEED} | {p + k[0] for p in PADS for k in KICK})]
SEC = [(0, 'bluehour'), (32, 'dawn', 6), (48, 'dawn'), (64, 'dawn'), (80, 'dawn'), (96, 'cave', 2), (112, 'day', 1.5), (128, 'day'), (156, 'day'), (176, 'day'), (192, 'gather', 12), (212, 'dusk', 4), (228, 'dusk'), (248, 'dusk'), (276, 'night', 5), (292, 'night')]
L = {
 "format": 1, "id": "black_snow", "title": "black snow", "artist": "", "author": "ski to music", "piste": "green", "music": "res://assets/audio/black_snow.ogg", "gain": -2.5, "bpm": 160, "jump_beats": 2, "metres_per_beat": 12, "opening": 8, "end_beat": 308, "last_beat": 338,
 "energy": [[0, .15], [32, .7], [96, .3], [112, .4], [124, .1], [128, 1], [192, .8], [208, 0], [212, 1.05], [276, 1.15], [304, .3], [308, 0]],
 "sections": [dict(b=q[0], sky=q[1], **({'lead': q[2]} if len(q) > 2 else {})) for q in SEC],
 "speed": speed,
 "grade": [[0, .17], [30, .24], [62, .27], [92, .28], [98, .24], [122, .25], [128, .31], [129.4, .1], [141.2, .1], [142.8, .31], [148.6, .31], [149.8, .08], [153.4, .08], [155, .31], [206, .32], [212, .34], [289.6, .35], [290.8, .08], [296, .08], [297.4, .35], [306, .36], [312, .16], [318, .06], [325, .02]],
 "width": [[0, 12], [28, 9.5], [34, 8.5], [62, 8], [66, 8], [94, 7.6], [98, 7.6], [111, 7.4], [114, 6.5], [118, 4.6], [123, 4.6], [128, 8], [133, 7.6], [154, 7.6], [190, 7.4], [208, 7.4], [214, 8.6], [223, 8.6], [230, 7.4], [251, 7], [255, 5], [267, 5], [272, 7], [277, 7.4], [299, 7.4], [303, 8], [307, 10], [312, 14], [338, 30]],
 "walls": [[0, "forest"], [63, "canyon"], [95, "cave"], [111.5, "ridge"], [128, "forest"], [156, "canyon"], [191, "forest"], [231, "canyon"], [252, "ridge"], [271, "canyon"], [290, "forest"]],
 "center": ctr + [[338, cx]], "events": sorted(ev, key=lambda e: e['b']), "tips": sorted(tips), "do": sorted(do)}
for a, b in zip(L['center'], L['center'][1:]): assert b[0] > a[0] - 1e-6, ('cuts overlap', a, b)
out = '{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), ('[\n    ' + ',\n    '.join(', '.join(json.dumps(e, separators=(',', ':')) for e in v[i:i+8]) for i in range(0, len(v), 8)) + ']') if isinstance(v, list) and len(v) > 12 else json.dumps(v)) for k, v in L.items()) + '\n}\n'
json.loads(out); open(os.path.join(HERE, 'levels', 'black_snow.json'), 'w').write(out)
print(len(ev), 'events,', len(do), 'moves, x from', min(q[1] for q in ctr), 'to', max(q[1] for q in ctr))

if len(sys.argv) > 1:
    A = os.path.join(HERE, 'assets', 'audio'); ff = ['ffmpeg', '-y', '-loglevel', 'error', '-i', sys.argv[1]]; T0 = .028      # the first beat, measured on the hi-hats
    enc = ['-ar', '44100', '-c:a', 'libvorbis']
    subprocess.run(ff + ['-map', '0:a', '-af', 'atrim=start=%f,asetpts=PTS-STARTPTS,volume=-0.8dB,alimiter=limit=0.9:level=false' % T0] + enc + ['-q:a', '5', os.path.join(A, 'black_snow.ogg')], check=True)
    # behind the menus: the calm opening and the quiet middle part, both eight bars over the same chords, heard as if from another room. Loops without a seam
    part = lambda n, a, b, f: '[0:a]atrim=start=%f:end=%f,asetpts=PTS-STARTPTS,%s[%s]' % (T0 + a * .375, T0 + b * .375, f, n); soft = 'highpass=f=150:p=2,lowpass=f=1500:p=2,lowpass=f=2200:p=2'
    wet = 'aecho=0.8:0.7:187|375|562:0.32|0.22|0.12'
    chain = ';'.join([part('a', 0, 32, soft + ",volume='0.35+0.65*min(1,t/1.2)':eval=frame"), part('b', 96, 128, soft), '[a][b]concat=n=2:v=0:a=1,asplit[x][y]', '[x][y]concat=n=2:v=0:a=1,%s,atrim=start=24:end=48,asetpts=PTS-STARTPTS,volume=1.6[o]' % wet])
    subprocess.run(ff + ['-filter_complex', chain, '-map', '[o]'] + enc + ['-q:a', '3', os.path.join(A, 'title.ogg')], check=True)
