"""Writes levels/black_snow.json, the first level. The song: 160 bpm, 4/4, 77 bars, a kick on every beat and a clap on 1 and 3 of each bar (counting from 0).
0 calm | 32 the beat comes in | 96 the kick drops out | 128 drop | 192 it builds | 208 one bar of nothing | 212 second drop | 276 everything | 308 last hit.
Jumps leave on a kick, clear their obstacle on the clap and land on the next kick. Corners start on claps.
Every part of the song is a different kind of ride: slalom | falling trees | ice walls to slam through | falling ice, then rings over the clouds | rails over a crevasse | an avalanche | rollers | and from 212 on they get mixed.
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
def flags(b, x): E(b, 'flags', x=x)
def timber(b, side): E(b, 'timber', side=side); do.append([b - 1, 'jump'])      # hits the snow two beats before you get there
def drop(b, x): E(b, 'drop', x=x)
def ice(b, fly_in=False):                                                        # slam on the clap, one beat before the wall
    if fly_in: fly(b - 4, 4)
    else: do.append([b - 2, 'jump'])
    do.append([b - 1, 'slam']); E(b, 'ice')
def hoop(b, x, up, air, to): E(b, 'hoop', x=x, up=up, air=air, to=to)
def rail(b, end, x, to=None): E(b, 'rail', x=x, to=x if to is None else to, len=round(end - b, 3))
def over(a, b): E(a, 'gap', len=round(b - a, 3))                                 # nothing under you from a to b
def jump(*bs): do.extend([b, 'jump'] for b in bs)
def tip(b, keys, text): tips.append([b, keys, text])

# ---- 0 before sunrise. a slalom, wide and slow at first
cut(9, 5, 5); cut(15, -8, 5); cut(21, 8, 4.5); cut(26, -5, 4); fly(30, 2)
for i, b in enumerate((11, 14, 17, 20, 22, 24, 26, 28)): flags(b, (-.35, .4, -.45, .45)[i % 4])
tip(7.5, 'A D', 'steer')
# ---- 32 the beat. long swings, and the forest starts to come down on the claps
pad(32); cut(33, 9, 3); log(39); cut(40, -10, 3); timber(45, 1)
cut(48, 11, 3); timber(53, -1); cut(54.6, -11, 3); timber(59, 1); fly(62, 2)
tip(36.4, 'SPACE', 'jump')
# ---- 64 walls of ice. the last one shuts the way into the glacier
pad(64); cut(65, 11, 2.6); ice(72, True); cut(73, -12, 2.8); rock(77, .5); rock(78, -.5); ice(82)
cut(83, 10, 2.6); gap(87); cut(88, -8, 1.9); ice(94, True)
tip(68, 'hold SPACE then W', 'slam through the ice')
# ---- 96 no kick. the roof is coming down, then out through the other end, from ring to ring over the clouds
for b, x in ((100, .4), (102, -.45), (105, .45), (107, -.4), (109, .3)): drop(b, x)
cut(100, -7, 4); cut(105, 7, 4); fly(112, 4.5); over(112.4, 127.2)
hoop(116, .35, 5, 2, 5); hoop(118, -.4, 5, 2, 5); hoop(120, .45, 5, 4, 5); hoop(124, -.4, 5, 2, 5); hoop(126, .2, 5, 2, 0)
tip(112.8, 'A D', 'steer into the rings')
# ---- 128 drop. rails
pad(128); cut(129, 11, 2.6); rock(133, .5); over(137, 152.4)
rail(135, 140.6, 0, -.35); rail(141, 144.6, .35); rail(145, 148.6, -.35, 0); rail(149, 153.2, .5, .2); jump(140, 144, 148)
tip(128.4, 'SHIFT A D', 'turn harder'); tip(136.6, 'SPACE + A D', 'jump across')
# ---- 156 the mountain comes loose. everything lands two beats ahead of you, on the beat
log(157); pad(160); cut(161, 12, 2.6)
for b, x in ((165, -.88), (166, .4), (167, .9), (168, -.45), (169, -.9), (170, .45), (171, .9), (173, -.85), (174, .85)): drop(b, x)
ice(176, True); cut(177, -13, 2.6); timber(181, 1)
for b, x in ((183, -.88), (184, .4), (185.5, -.45), (186.5, .88)): drop(b, x)
slam(188)
# ---- 192 it builds. rollers through the gates, then the song stops and so does the ground
rolls(192, 199); cut(192.4, 9, 3); cut(196, -9, 3)
for b, x in ((193, .4), (195, -.4), (197, .45), (199, -.45)): flags(b, x)
rock(201, .5); timber(203, -1); chasm(208)
# ---- 212 second drop. one after the other, faster
pad(212); cut(213, 13, 2.4); drop(217, .4); log(219); cut(220.6, -13, 2.4); drop(224.6, -.45); dbl(228)
cut(231.4, 12, 2.2); ice(236); cut(237, -12, 2.3); timber(241, 1); slam(244)
tip(223.6, 'hold SPACE then S', 'jump again in the air')
# ---- 248 rails into rings
pad(248); cut(249, -13, 2.3); over(255, 271.2)
rail(253, 258.6, 0, .35); rail(259, 262.6, -.35, -.1); jump(258, 262); hoop(264, .4, 1.5, 4, 5); hoop(268, -.45, 5, 4, 0)
rolls(273, 276)
# ---- 276 all of it, and a last flight that comes down on the last note
pad(276); cut(277, -13, 2.1); drop(280.4, .5); log(283); cut(284.4, 13, 2.1); ice(290); cut(291, -13, 2.1)
timber(295, 1); drop(297.4, .5); fly(300, 4.5); over(300.4, 307.2); hoop(304, .4, 5, 2, 5); hoop(306, -.2, 5, 2, 0)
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
 "grade": [[0, .17], [30, .24], [62, .27], [92, .28], [98, .24], [122, .25], [128, .31], [206, .32], [212, .34], [306, .36], [312, .16], [318, .06], [325, .02]],
 "width": [[0, 12], [28, 9.5], [34, 8], [62, 7.4], [94, 7], [98, 7.6], [111, 7.6], [114, 8], [128, 8], [133, 7], [190, 6.6], [208, 7], [214, 6.6], [252, 6.6], [256, 7.4], [270, 7.4], [277, 6.2], [298, 6.2], [302, 7.5], [307, 9], [312, 14], [338, 30]],
 "walls": [[0, "forest"], [63, "canyon"], [95, "cave"], [111.5, "ridge"], [129, "forest"], [159, "canyon"], [191, "forest"], [211, "canyon"], [230, "forest"], [252, "ridge"], [272, "canyon"], [293, "forest"], [299, "ridge"], [307, "forest"]],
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
