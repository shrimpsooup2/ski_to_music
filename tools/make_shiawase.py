"""Writes levels/shiawase.json, the hard one. The song: 150 bpm, 4/4.
In the drops the snare is on 1 and 3 of each bar (counting from 0), but the big chords sit on 2 and 5 of every two bars, three beats apart, and the last two bars of each eight are one long chord.
So the signature of this level is a flight of three: off on the 2, down on the 5. The two breaks (160 and 384) go 3 + 3 + 2, and so do the rings in them.
One mountain, three times:
  the first verse (32) shows a move on every clap. the second verse (256) is the same ride mirrored, on the ridge, with the ground gone from under it
  every eight bars of the drops are another kind of ride: corners in mid-air | rails over a canyon without a floor | cliffs and falling trees | the glacier coming down | high way, low way, moguls | wall to wall | ridge to ridge in the storm | the avalanche
  and the red end (448) is the whole run again in fast forward, one idea every two bars, scenery and all
Run: python3 tools/make_shiawase.py && godot --headless -s tests/run_bot.gd"""
import json, os
ev, ctr, do, tips = [], [[0, 0]], [], []
cx = 0.0
def at(k, b):
    for (b0, v0), (b1, v1) in zip(k, k[1:]):
        if b <= b1: return v0 + (v1 - v0) * max(0, b - b0) / (b1 - b0)
    return k[-1][1]
def E(b, t, **k):
    assert abs(k.get('x', 0)) <= .9 or t == 'deck', ('too far out', b, t, k)
    ev.append(dict(b=round(b, 3), t=t, **k))
BEND = [[0, 1], [32, 1.1], [80, 1.1], [96, 1.27], [150, 1.27], [151, 1.08], [159, 1.08], [168, 1.27], [216, 1.27], [256, 1.1], [300, 1.1], [320, 1.15], [340, 1.15], [344, 1.25], [440, 1.25], [448, 1.24], [470, 1.24], [471, 1.28], [495, 1.28], [496, 1.16]]      # how much sharper than written, part by part
def cut(b, dx, n=1.4):            # corridor swings sideways by dx metres, starting on beat b
    global cx
    dx *= at(BEND, b)
    ctr.append([round(b, 3), cx]); cx = round(cx + dx, 2); ctr.append([round(b + n, 3), cx])
def jump(*bs): do.extend([b, 'jump'] for b in bs)
def log(b): E(b, 'log'); jump(b - 1)
def gap(b, n=1.3): E(b - n / 2, 'gap', len=n); jump(b - 1)
def timber(b, side): E(b, 'timber', side=side); jump(b - 1)                       # a tree hits the snow two beats before you get there
def dbl(b): E(b + .4, 'gap', len=2.1); jump(b); do.append([b + 1.05, 'double'])     # jump on b, again on b+1, land on b+3
def over(a, b): E(a, 'gap', len=round(b - a, 3))                                 # nothing under you from a to b
def fly(b, air, clear=0.0):                                                      # a ramp. clear: how much of the flight has no ground under it
    E(b, 'kicker', air=air)
    if clear: over(b + .4, b + .4 + clear)
def turnfly(b, dx, air=3, clear=1.3): fly(b, air, clear); cut(b + .5, dx, air - .9)     # the corridor turns while you are up there: steer, but not hard, or you drop
def smash(b, what='arch'):                                                       # a flight of four that has to end after three: slam, down on the loudest chord. Too early and there is no ground, too late and you hit what is hanging there
    fly(b, 4, 1.8); do.append([b + 2.5, 'slam']); E(b + 3.25, 'arch', clear=4.0) if what == 'arch' else E(b + 4, 'ice')
def ice(b): jump(b - 2); do.append([b - 1, 'slam']); E(b, 'ice')
def ledge(b, h, air): E(b, 'ledge', h=h, air=air)                                # a cliff. You come down "air" beats later
def pipe(b, n, up, swing=4, **k): E(b, 'pipe', len=n, up=up, swing=swing, **k)
def corner(b, dx, n=2, up=4.2): cut(b, dx, n); E(b - .8, 'pipe', len=round(n + 1.4, 3), up=up, side=-1 if dx > 0 else 1, swing=4, ease=.8)      # a sharp corner with a bank on the outside
def hole(b, n, x0, x1, **k): E(b, 'hole', len=n, **{'from': x0, 'to': x1}, **k)
def lean(b, n, by): E(b, 'lean', len=n, by=by)
def moguls(b, n, h): E(b, 'moguls', len=n, h=h)
def road(b, n, side, *jumps):                                                    # the piste splits. The high way has to be jumped on the given beats, the low way is the caller's
    E(b, 'deck', len=n, x=0.0, side=side, h=2.6)
    for j in jumps: hole(j + .45, 1.1, *((0, 1) if side > 0 else (-1, 0)), sheer=1); jump(j)
def rail(b, end, x, to=None): E(b, 'rail', x=x, to=x if to is None else to, len=round(end - b, 3))
def hoop(b, x, up, air, to): E(b, 'hoop', x=x, up=up, air=air, to=to)
def fin(b, x, n): E(b, 'fin', x=x, len=n)                                          # a wall down the middle: pick a side
def rock(b, x): E(b, 'rock', x=x)
def tree(b, x): E(b, 'tree', x=x)
def pil(b, x): E(b, 'pillar', x=x)
def drop(b, x): E(b, 'drop', x=x)
def rolls(a, b, n=1): [E(q, 'roll', **({'n': n} if n > 1 else {})) for q in range(a, b)]
def pad(b): E(b, 'pad')
def each(f, *q): [f(b, x) for b, x in q]
def tip(b, keys, text): tips.append([b, keys, text])

# ---- 0 blue hour. a gully that winds down through the trees, and then off the edge
pipe(5, 24.5, 2.8); cut(8, 8, 4); cut(13, -13, 4); cut(18, 14, 3.6); cut(22.4, -14, 3.4); cut(26.4, 7, 2.6)
each(tree, (11, .45), (14.6, -.5), (17, .45), (19.8, -.45), (22.2, .5), (25, -.5), (27.8, .4)); ledge(30, 9, 2)
# ---- 32 the claps: 4 5, 9, 12 13, 15. the trees come down on them
pad(32); corner(33, 15); timber(37, 1); corner(38.2, -15, 1.6); log(41); cut(42.2, 15); timber(45, -1); cut(46.3, -13, 1.3); tree(48, .4)
# 48 a high way and a low way
road(49, 9.4, -1, 52, 56); each(rock, (51, .3), (52.6, .72), (54.4, .28), (56.2, .72), (57.8, .3), (50.9, -.3), (54.9, -.72))
fly(60, 3); E(62.42, 'arch', clear=4.0); do.append([61.6, 'slam']); cut(62, 10, 1.2); log(64)
# 64 walls of ice
cut(65.2, 14); rock(66.7, -.5); ice(69); cut(69.4, -14); rock(71.2, .5); dbl(72); cut(75.2, 13); each(rock, (77, -.5), (77.9, .5), (78.8, -.5))
tip(66.2, 'hold SPACE then W', 'slam through the ice')
# ---- 80 it builds: rollers on every beat, then twice as many, then a very long way down
rolls(80, 88); cut(81, 11, 2.2); cut(85, -11, 2.2); each(rock, (81.8, -.5), (83.6, .5), (85.5, .5), (87, -.5)); rolls(88, 91, 2); ledge(92, 24, 4)
# ---- 96 drop. the canyon in the storm, and it turns while you are in the air. off on the 2, down on the 5
pad(96); cut(96.4, 13, 1.3); turnfly(98, -10.5); cut(101.2, -13, 1.3); fin(102.9, .1, .9)
cut(104.2, 12, 1.3); smash(106); cut(109.2, -14, 1.3); fin(110.8, -.1, 1)
cut(112.2, 13, 1.3); turnfly(114, 10.5); fin(116.4, 0, .8); cut(117.3, -11, 1.25); gap(119.1)
cut(120.3, 13, 1.3); rock(121.8, -.4); turnfly(123, -10); cut(126.2, 12, 1.3)
# ---- 128 the floor is gone. rails, and you change over on the chords. where the next one is too far: jump twice
pad(128.6); rail(130, 133.35, 0, .4); rail(134.2, 138.35, -.45, .4); rail(140.2, 142.35, -.45); rail(143.2, 146.35, .4, -.45); rail(148.2, 150.35, .45, .1); over(131, 151.2)
jump(133, 138, 142, 146, 150); do += [[139.05, 'double'], [147.05, 'double']]
cut(152.2, -13, 1.3); fin(153.7, -.1, .8); turnfly(155, 10.5); fin(157.6, .15, .8); rock(159.3, -.45)
tip(131, 'SPACE + A D', 'jump across'); tip(136.6, 'hold SPACE then S', 'jump again in the air')
# ---- 160 the storm tears open: 3 + 3 + 2, from ring to ring in blue sky
fly(160, 3.6); over(160.4, 167.2); hoop(163, .58, 5.2, 3, 5); hoop(166, -.58, 5, 2, 0); tip(160.3, 'A D', 'steer into the rings')
# ---- 168 down the cliffs, while the forest falls
pad(168); cut(168.3, -12, 1.3); ledge(170, 14, 3); cut(170.6, 10, 2); each(tree, (172.2, .4), (173.7, -.45))
ledge(174, 3, 1); cut(175.6, -13, 1.3); timber(179, 1); tree(180.6, .45); gap(182); cut(183.1, 14, 1.3)
each(tree, (184.8, .5), (185.7, -.45)); ledge(187, 17, 3); cut(187.6, -10, 2); tree(189.2, -.4); cut(190.3, 13, 1.3)
pad(192); each(tree, (191.8, -.5), (192.7, .45)); dbl(194); cut(197.2, -14, 1.3); each(tree, (198.8, -.5), (199.6, .45), (200.6, -.45))
ledge(202, 14, 3); cut(202.6, 10, 2); rock(205.5, -.5); ledge(206, 3, 1); cut(207.3, -13, 1.3); timber(210, -1); cut(211.1, 12, 1.3); smash(213, 'ice'); rock(217.8, -.3)
# ---- 220 inside the glacier. quiet, and it is coming down: let go and swing, but look where
pipe(219.5, 31.5, 3.6); hole(222.8, 4.2, -.3, .3); pil(227.8, 0); drop(229.6, .5); hole(231, 4.6, -1, .1); drop(236.4, -.35); hole(237.6, 4.6, -.05, 1)
pil(243.4, -.1); each(drop, (244.8, .5), (246, -.5)); hole(247, 3.4, -.36, .36); drop(250.8, 0); ledge(252, 26, 4); over(252.6, 255)
# ---- 256 the first verse again, mirrored, on the ridge. the claps are where the ground ends
cut(256.6, -14, 2); over(260.35, 261.7); cut(260, -8, 1.8); cut(262.4, 14, 1.6); over(264.35, 265.7); cut(264.4, 6, 1.6); cut(266.3, -13, 1.5); over(268.35, 269.7); cut(268, -6, 1.7); cut(270.3, 12, 1.5); jump(260, 264, 268)
lean(272.5, 9, .36); rock(275, -.5); gap(277); rock(279, -.45); gap(281); cut(282.2, -11, 1.5)
fly(284, 3); E(286.42, 'arch', clear=4.0); do.append([285.6, 'slam']); gap(288)
cut(289.2, -13); ice(293); cut(293.5, 13); dbl(296); cut(299.2, -12); each(rock, (301, .5), (301.9, -.5), (302.9, .5))
# ---- 304 it builds again, along the edge
rolls(304, 312); cut(305, -10, 2.3); cut(309, 10, 2.3); hole(305.8, 2.7, .1, 1); hole(309.6, 2.7, -1, -.1); rolls(312, 315, 2); ledge(316, 38, 4)
# ---- 320 drop two. night in the forest
pad(320); cut(320.6, -11.5, 1.5); dbl(322); cut(325.2, 14, 1.3); each(tree, (327, .5), (328.1, -.4))
road(328.9, 7.5, 1, 330, 333); each(tree, (330.2, -.72), (331.6, -.28), (333, -.72), (334.4, -.28), (335.6, -.7), (332.5, .3), (335.7, .68))
moguls(336.8, 6.8, 1.6); each(tree, (338, .5), (339, -.35), (340, .5), (341, -.5), (342, .35), (343, -.5))
cut(344.3, 11, 1.4); turnfly(346, -14, 4, 1.8); each(tree, (348.2, .4), (349.3, -.4)); each(tree, (350.6, .5), (351.4, -.45))
# ---- 352 the canyon has no floor. from wall to wall
pad(352); pipe(351.6, 24.4, 5.2); hole(353.3, 3.7, -.27, 1); rock(356, -.9); hole(357.5, 3.6, -1, .27); rock(360, .9); hole(361.6, 3.6, -.4, .4); rock(363.6, -.7)
hole(366, 3.5, -.24, 1); hole(370.1, 3.4, -1, .24); rock(372.4, .9); hole(373.8, 2.2, -.4, .4); cut(376.3, -11, 1.3); turnfly(378, 13, 4, 1.8); fin(381.7, -.25, .7); rock(383.4, -.5)
# ---- 384 thunder. the rings again, and the last one drops you on a rail
fly(384, 3.6); over(384.4, 399.3); hoop(387, -.6, 5.2, 3, 5); hoop(390, .55, 5, 2, .8); rail(391, 395.35, .4, -.4); rail(396.2, 398.35, .45, .1); jump(395, 398)
# ---- 400 from ridge to ridge, in threes
cut(400.3, 12.5, 1.45); rock(402.1, .45); over(403.35, 404.7); cut(403, 9, 1.8); over(406.35, 407.7); cut(406, -9, 1.8); jump(403, 406); lean(407.6, 3.6, -.28); rock(409, -.4); rock(410, .4); turnfly(411, -10); cut(414.2, 11, 1.3)
# ---- 416 the mountain comes loose. it lands two beats ahead of you
pad(416); each(drop, (416.7, .45), (417.6, -.45)); cut(419, 13, 1.3); log(422); cut(423.1, -13, 1.3)
each(drop, (424.8, -.5), (425.6, .45), (426.4, -.45), (427.2, .45), (428.2, -.45)); gap(430); cut(431.1, 13, 1.3); rock(432.7, .5); smash(434, 'ice'); cut(438.4, -13, 1.3)
each(drop, (440, .45), (440.8, -.5), (441.7, .5)); turnfly(443, 10.5); each(drop, (446.6, .45), (447.4, -.45))
# ---- 448 red. the whole run again, two bars for each
pad(448); cut(448.2, 14, 1.3); turnfly(450, -11.5); cut(453.2, -14, 1.3); rock(454.8, -.5); rock(455.5, .5)    # the storm canyon
tree(456.3, -.45); tree(457.2, .5); tree(457.8, -.55); timber(459, 1); tree(460.6, .4); gap(462)                              # the falling forest
rail(463.8, 466.35, 0, .4); rail(467.2, 469.35, -.45, .1); over(465.4, 470.3); jump(466, 469)                   # the rails
cut(471.3, 13, 1.3); fin(472.7, .05, .9); smash(474); cut(477.4, -12, 1.35); rock(479, -.5)                        # the slams
pad(480); pipe(479.4, 8.6, 4.6, ease=.8); hole(480.6, 3.1, -.22, 1); drop(482.6, -.9); hole(484.2, 3.1, -1, .22); drop(486.2, .9)                    # the glacier
road(487.9, 6.9, -1, 490, 493); each(tree, (489.8, .3), (491.4, .72), (493, .28), (494.4, .7), (492.4, -.72), (489.6, -.28))     # the two ways
cut(496.2, 12, 1.4); smash(498, 'ice'); cut(502.3, -14, 1.3); each(drop, (504, -.5), (504.8, .45), (505.5, -.45))      # the ice
fly(506, 3.6); over(506.4, 511.2); hoop(509, .5, 5.2, 3, 0)                                               # the rings, and it just stops
E(512, 'finish')

SPEED = [[0,.05],[4,.7],[28,.82],[32,.92],[78,.98],[92,1.06],[96,1.22],[158,1.24],[168,1.26],[214,1.26],[222,.95],[250,.98],[256,1.04],[302,1.06],[316,1.1],[320,1.28],[446,1.33],[449,1.42],[510,1.46],[514,1.1],[521,.6],[529,.05]]
PADS = [e['b'] for e in ev if e['t'] == 'pad']; KICK = [[0, 0], [.6, .15], [4, .15], [7.5, 0]]      # a speed pad really is one: 15% faster within a quarter of a second, held for a bar
speed = [[b, round(at(SPEED, b) * (1 + sum(at(KICK, b - p) for p in PADS if 0 <= b - p <= 7.5)), 4)] for b in sorted({q[0] for q in SPEED} | {round(p + k[0], 3) for p in PADS for k in KICK})]

SEC = [(0,'bluehour'),(32,'dawn',10),(48,'dawn'),(64,'dawn'),(80,'gather',10),(96,'storm',6),(112,'storm'),(128,'storm'),(152,'storm'),(160,'day',5),(176,'day'),(192,'day'),(208,'day'),(220,'cave',2),(240,'cave'),(256,'dusk',2),(272,'dusk'),(288,'dusk'),(304,'dusk'),(320,'night',15),(336,'night'),(352,'night'),(368,'night'),(384,'nightstorm',5),(400,'nightstorm'),(416,'nightstorm'),(432,'nightstorm'),(448,'crimson',1.5),(464,'crimson'),(480,'crimson'),(496,'crimson'),(512,'sunrise',4)]
L = {
 "format": 1, "id": "shiawase", "title": "shiawase", "artist": "dion timmer", "author": "ski to music", "piste": "black", "music": "res://assets/audio/shiawase.ogg", "gain": -6.0, "bpm": 150, "jump_beats": 2, "metres_per_beat": 15.5, "end_beat": 512, "last_beat": 542,
 "energy": [[0,.15],[32,.45],[80,.6],[88,.75],[92,0],[96,1],[160,.4],[168,1],[220,.15],[252,.3],[256,.45],[304,.6],[312,.75],[316,0],[320,1],[384,.4],[392,1],[448,1.15],[508,.3],[512,0]],
 "sections": [dict(b=q[0], sky=q[1], **({'lead': q[2]} if len(q) > 2 else {})) for q in SEC],
 "speed": speed,
 "grade": [[0,.18],[32,.24],[78,.28],[96,.33],[168,.33],[169.4,.1],[174.6,.1],[176,.33],[185.4,.33],[186.6,.12],[189,.12],[190.4,.33],[200.4,.33],[201.6,.1],[206.6,.1],[208,.33],[216,.32],[222,.26],[250,.26],[256,.27],[302,.28],[320,.35],[446,.36],[450,.40],[508,.38],[516,.16],[522,.06],[529,.02]],
 "width": [[0,11],[16,8.5],[32,6.2],[47,5.4],[50,7.4],[58,7.4],[62,5.1],[78,4.9],[92,5.4],[97,4.7],[126,4.5],[131,7],[150,7],[152.4,5],[158,4.9],[161,8.6],[167,8.6],[170,5.2],[178,4.8],[190,4.6],[214,4.5],[221,7],[250,7],[256,4.6],[271,4.3],[284,4.7],[303,4.6],[306,6],[314,6],[319,7],[321,6.6],[323.4,4.7],[327,4.7],[329.8,7.4],[335.5,7.4],[338,7],[343,6.4],[346,5],[351,5.4],[353.3,6.9],[374,6.9],[378,5.2],[383,5.4],[386,8.4],[391,7],[398,5.6],[402,4.4],[414,4.3],[418,4.9],[442,4.7],[449,4.5],[462,4.6],[465,6.4],[470,6.4],[473,4.6],[478,4.8],[481,7],[486.5,7],[489.4,7.4],[494.5,7.4],[498,4.8],[505,4.9],[508,7.5],[511,9],[514,16],[542,30]],
 "walls": [[0,"forest"],[63.5,"canyon"],[159.6,"ridge"],[170,"forest"],[217.4,"cave"],[251.4,"ridge"],[318,"forest"],[351,"canyon"],[383,"ridge"],[415,"canyon"],[455.5,"forest"],[464,"ridge"],[471,"canyon"],[479.4,"cave"],[487.6,"forest"],[495.6,"canyon"],[505.4,"ridge"],[521,"forest"]],
 "center": ctr + [[542, cx]], "events": sorted(ev, key=lambda e: e['b']), "tips": sorted(tips), "do": sorted(do)}
TIGHT = .93      # one knob for the whole level: how wide the narrow parts are
L['width'] = [[b, round(w * TIGHT, 2) if 30 < b < 508 and w < 6 else w] for b, w in L['width']]
for a, b in zip(L['center'], L['center'][1:]): assert b[0] > a[0] - 1e-6, ('cuts overlap', a, b)
out = '{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), ('[\n    ' + ',\n    '.join(', '.join(json.dumps(e, separators=(',', ':')) for e in v[i:i+8]) for i in range(0, len(v), 8)) + ']') if isinstance(v, list) and len(v) > 12 else json.dumps(v)) for k, v in L.items()) + '\n}\n'
json.loads(out); open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'levels', 'shiawase.json'), 'w').write(out)
print(len(ev), 'events,', len(do), 'moves, x from', min(q[1] for q in ctr), 'to', max(q[1] for q in ctr))
