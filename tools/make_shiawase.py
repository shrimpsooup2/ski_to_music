"""Writes levels/shiawase.json. The song: 150 bpm, 4/4. In the drops the snare is on beats 1 and 3 of each bar (counting from 0) with a push on 2,
so that is where things happen: cuts start on snares, a jump leaves on one snare, clears its obstacle on 2 and lands on the next snare, slams land on 2.
Run: python3 tools/make_shiawase.py && godot --headless -s tests/run_bot.gd"""
import json, os
ev, ctr, do, tips = [], [[0, 0]], [], []
cx = 0.0
def E(b, t, **k): ev.append(dict(b=b, t=t, **k))
def cut(b, dx, n=1.6):            # corridor swings sideways by dx metres, starting on beat b
    global cx
    if n <= 1.6 and not 220 <= b < 320: n, dx = (min(n, 1.36), dx * 1.10) if b >= 448 else (min(n, 1.42), dx * 1.08) if b >= 320 else (min(n, 1.5), dx * 1.05) if b >= 168 else (n, dx)   # later in the song the corners get quicker
    ctr.append([b, cx]); cx = round(cx + dx, 2); ctr.append([round(b + n, 3), cx])
def log(b): E(b, 'log'); do.append([b - 1, 'jump'])
def gap(b): E(round(b - .65, 3), 'gap', len=1.3); do.append([b - 1, 'jump'])
def dbl(b): E(b + .35, 'gap', len=2.3); do.append([b, 'jump']); do.append([b + 1.02, 'double'])     # jump on b, again on b+1, land on b+3
def kick(b, air): E(b, 'kicker', air=air)
def chasm(b, air): E(b, 'kicker', air=air); E(b + .4, 'gap', len=air - 1.0)
def slam(b, air=3):               # ramp, then a banner you only fit under if you slam. Down on b+2
    E(b, 'kicker', air=air); E(b + (2.42 if air == 3 else 2.75), 'arch', clear=4.0); do.append([b + (1.66 if air == 3 else 1.6), 'slam'])
def side(b, dx, air=3):           # same, but the way on is off to the side
    E(b, 'kicker', air=air); E(b + (2.5 if air == 3 else 2.8), 'arch', clear=4.0); do.append([b + 1.5, 'slamR' if dx > 0 else 'slamL']); cut(b + 1.35, dx, 1.15)
def fin(b, x, n=1.0): E(b, 'fin', x=x, len=n)
def rock(b, x): E(b, 'rock', x=x)
def tree(b, x): E(b, 'tree', x=x)
def pil(b, x): E(b, 'pillar', x=x)
def rolls(a, b, n=1): [E(q, 'roll', **({'n': n} if n > 1 else {})) for q in range(a, b)]
def pad(b): E(b, 'pad')

# ---- 0 blue hour. nobody else on the hill
for b in (4, 8, 12): E(b, 'gate')
cut(6, 8, 4); cut(12, -12, 4); log(18); cut(20, 9, 3); tree(23, -.5); cut(24, -9, 3); log(27); kick(30, 2)
tips += [[1, 'A D', 'steer'], [15.6, 'SPACE', 'jump']]
# ---- 32 first sun. the vocal chops: everything once, slowly
cut(33, 11, 2); cut(35.5, -11, 2); tree(38.5, .5); tree(39.5, -.5)
log(42); cut(43.5, 12, 2); kick(46, 2)
cut(49, -13, 1.8); cut(51, 13, 1.8); tree(54, -.45); slam(56, 3); cut(59, -10, 2); log(62)
cut(65, 13, 1.7); cut(67, -13, 1.7); side(68, 11); tree(72, .5); tree(73, -.5); dbl(74); cut(77.4, -9, 1.6); tree(79.2, .5)
tips += [[31.6, 'SHIFT A D', 'turn harder'], [54.4, 'hold SPACE then W', 'slam'], [66.4, 'hold SPACE then D', 'slam sideways'], [72.4, 'hold SPACE then S', 'jump again in the air']]
# ---- 80 it builds: rollers on every beat, then twice as many, then nothing under you
rolls(80, 88); cut(81, 9, 2.5); cut(85, -9, 2.5); rolls(88, 91, 2); chasm(92, 4)
tips += [[92.4, 'SHIFT S', 'lean back and float']]
# ---- 96 drop. blizzard, canyon
pad(96); cut(97, 11); cut(99, -11); cut(101, 11); rock(102.9, .5); rock(103.8, -.5); log(106); cut(107.2, -13); slam(108, 3); cut(111, 10, 1.7)
fin(113.2, .45); rock(114.6, -.5); cut(115, -11); gap(118); cut(119, 12); side(120, -12); cut(123, 11); rock(125, -.5); log(126); 
# 128
pad(128); cut(129, -12); cut(131, 12); fin(133, -.45); rock(134.6, .55); cut(135, -11); slam(136, 4); cut(139, 12); gap(142); cut(143.1, -11)
rock(145, -.55); rock(146, .55); cut(147, 12); log(150); cut(151.1, -13); side(152, 13); fin(155.2, 0.0, .8); cut(156.4, -11, 1.5); log(158.5)
# ---- 160 the band stops, the storm tears open: two long flights into blue sky
chasm(160, 4); chasm(164, 4)
# ---- 168 drop, second half. clear, fast, trees
pad(168); cut(169, 12); cut(171, -12); tree(173, .5); tree(174, -.5); cut(175, 12, 1.5)
log(178); cut(179.1, -13); slam(180, 3); cut(183, 12); gap(186); cut(187.1, -12); tree(189, -.5); tree(190, .5); cut(190.8, 11, 1.4)
pad(192); cut(193, -13); cut(195, 13); side(196, -13); cut(199, 12); log(202); log(204.5); cut(206, -12, 1.6)
fin(209, .4, .8); cut(210.2, 12, 1.4); gap(213); cut(214.2, -11, 1.5); slam(216, 3); 
# ---- 220 inside the glacier. quiet, but not easy
pil(222, 0.0); pil(224, .5); pil(225, -.5); cut(226, 9, 2.5); dbl(230); pil(235, .35); pil(236, -.45); cut(236.5, -10, 2.2); 
dbl(240); pil(244.5, .5); pil(245.5, -.5); pil(246.5, .5); log(249); chasm(252, 4)
# ---- 256 last light, on the ridge. nothing on either side
cut(257, 9, 2); cut(259.5, -11, 2); log(263); cut(264.5, 11, 2); rock(267, -.5); kick(268, 3)
cut(272, -10, 1.8); cut(274, 11, 1.8); gap(277); cut(278.5, -11, 1.8); rock(281, .5); rock(282, -.5); slam(284, 3)
cut(288, 11, 1.7); cut(290, -12, 1.7); dbl(292); cut(295.5, 11, 1.8); log(299); cut(300.2, -10, 1.6); rock(302.4, .5); rock(303.2, -.5)
# ---- 304 builds again
rolls(304, 312); cut(305, -9, 2.5); cut(309, 10, 2.5); rolls(312, 315, 2); chasm(316, 4)
# ---- 320 drop two. night, trees
pad(320); cut(321, -13); cut(323, 13); tree(325, -.5); tree(326, .5); log(327.9); cut(329, -13); tree(331, .45); side(332, 13); cut(335, -12, 1.5); tree(336.6, .5)
gap(338); cut(339.1, 13); tree(341, .5); log(342); cut(343.1, -13); slam(344, 4); cut(347, 13); tree(348.5, -.45); tree(349.4, .45); log(350.8); 
pad(352); cut(353, -13); cut(355, 13); fin(357, .4); cut(358.6, -12, 1.5); gap(362); cut(363.1, 13); slam(364, 3); cut(367, -12, 1.5); rock(368.5, .5)
fin(369, -.45, .9); cut(370.4, 12, 1.5); side(372, -13); cut(375, 13, 1.5); log(378); log(380.4); cut(381.6, -12, 1.5)
# ---- 384 break: thunder, open ridge
chasm(384, 4); chasm(388, 4)
# ---- 392 ridge in the storm, then back between walls
pad(392); cut(393, 12); cut(395, -12); log(398); cut(399.1, 12); rock(401, -.5); rock(402, .5); cut(403, -12, 1.5); gap(406); cut(407.1, 12); kick(408, 3); cut(411.2, -11, 1.5); log(414); 
pad(416); cut(417, 14); cut(419, -14); slam(420, 3); cut(423, 13); rock(424.4, -.5); fin(425.2, .45, .9); cut(426.4, -13, 1.5); gap(430); cut(431.1, 13, 1.5)
rock(432.7, -.45); rock(433.6, .45); rock(434.5, -.4); cut(435, -13); side(436, 13); cut(439, -13, 1.5); log(442); chasm(444, 4)
# ---- 448 red. everything at once
pad(448); cut(449, 14); cut(451, -14); cut(453, 14); rock(454.6, -.5); log(456); cut(457.1, -14); slam(458, 3); cut(461, 13, 1.5); rock(462.8, .5); rock(463.6, -.5); rock(464.4, .5)
gap(466); cut(467.1, -14); fin(469, .4, .9); cut(470.3, 14, 1.5); side(472, -13); cut(475, 14, 1.5); log(478); cut(479.1, -13, 1.5)
pad(480); rock(480.8, -.5); rock(481.6, .5); rock(482.4, -.5); cut(483, 14); rock(484.7, .5); gap(486); cut(487.1, -14, 1.5); slam(488, 4); cut(491, 14, 1.5); rock(492.7, -.5); log(494); cut(495.1, -13, 1.5)
fin(497, 0.0, .9); cut(498.3, 14, 1.5); dbl(500); cut(503.2, -14, 1.5); log(506); chasm(508, 4)
# ---- 512 it just stops
E(512, 'finish')

SPEED = [[0,.05],[4,.7],[28,.8],[32,.9],[78,.95],[92,1.05],[96,1.15],[158,1.15],[168,1.2],[218,1.2],[222,.92],[250,.95],[256,1.0],[302,1.0],[316,1.08],[320,1.2],[446,1.24],[449,1.34],[510,1.38],[514,1.1],[521,.6],[529,.05]]
def at(k, b):
    for (b0, v0), (b1, v1) in zip(k, k[1:]):
        if b <= b1: return v0 + (v1 - v0) * max(0, b - b0) / (b1 - b0)
    return k[-1][1]
PADS = [e['b'] for e in ev if e['t'] == 'pad']; KICK = [[0, 0], [.6, .16], [4, .16], [7.5, 0]]      # a speed pad really is one: 16% faster within a quarter of a second, held for a bar
speed = [[b, round(at(SPEED, b) * (1 + sum(at(KICK, b - p) for p in PADS if 0 <= b - p <= 7.5)), 4)] for b in sorted({q[0] for q in SPEED} | {p + k[0] for p in PADS for k in KICK})]

SEC = [(0,'bluehour'),(32,'dawn',10),(48,'dawn'),(64,'dawn'),(80,'gather',10),(96,'storm',6),(112,'storm'),(128,'storm'),(144,'storm'),(160,'day',5),(176,'day'),(192,'day'),(208,'day'),(220,'cave',2),(240,'cave'),(256,'dusk',2),(272,'dusk'),(288,'dusk'),(304,'dusk'),(320,'night',15),(336,'night'),(352,'night'),(368,'night'),(384,'nightstorm',5),(400,'nightstorm'),(416,'nightstorm'),(432,'nightstorm'),(448,'crimson',1.5),(464,'crimson'),(480,'crimson'),(496,'crimson'),(512,'sunrise',4)]
L = {
 "format": 1, "id": "shiawase", "title": "shiawase", "artist": "dion timmer", "author": "ski to music", "piste": "black", "music": "res://assets/audio/shiawase.ogg", "gain": -6.0, "bpm": 150, "jump_beats": 2, "metres_per_beat": 15.5, "end_beat": 512, "last_beat": 542,
 "energy": [[0,.15],[32,.45],[80,.6],[88,.75],[92,0],[96,1],[160,.4],[168,1],[220,.15],[252,.3],[256,.45],[304,.6],[312,.75],[316,0],[320,1],[384,.4],[392,1],[448,1.15],[508,.3],[512,0]],
 "sections": [dict(b=q[0], sky=q[1], **({'lead': q[2]} if len(q) > 2 else {})) for q in SEC],
 "speed": speed,
 "grade": [[0,.18],[32,.24],[78,.28],[96,.33],[216,.32],[222,.26],[250,.26],[256,.27],[302,.28],[320,.35],[446,.36],[450,.40],[508,.38],[516,.16],[522,.06],[529,.02]],
 "width": [[0,11],[16,8.5],[32,7.4],[48,6.8],[64,6.4],[78,6.4],[92,6.6],[97,5.9],[128,5.5],[158,5.3],[161,6.8],[168,5.6],[192,5.3],[216,5.1],[222,6.4],[248,6.2],[256,6.4],[288,5.8],[304,6.4],[318,6.8],[322,5.4],[352,5.1],[381,4.9],[385,6.8],[392,5.6],[414,5.4],[418,5.0],[442,4.8],[446,6.6],[450,5.0],[480,4.7],[506,4.6],[511,9],[514,16],[542,30]],
 "walls": [[0,"forest"],[95,"canyon"],[163,"forest"],[191,"canyon"],[220,"cave"],[251,"ridge"],[318,"forest"],[351,"canyon"],[384,"ridge"],[415,"canyon"],[510,"forest"]],
 "center": ctr + [[542, cx]], "events": sorted(ev, key=lambda e: e['b']), "tips": sorted(tips), "do": sorted(do)}
for a, b in zip(L['center'], L['center'][1:]): assert b[0] > a[0] - 1e-6, ('cuts overlap', a, b)
out = '{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), ('[\n    ' + ',\n    '.join(', '.join(json.dumps(e, separators=(',', ':')) for e in v[i:i+8]) for i in range(0, len(v), 8)) + ']') if isinstance(v, list) and len(v) > 12 else json.dumps(v)) for k, v in L.items()) + '\n}\n'
json.loads(out); open(os.path.join(os.path.dirname(__file__), '..', 'levels', 'shiawase.json'), 'w').write(out)
print(len(ev), 'events,', len(do), 'moves, x from', min(q[1] for q in ctr), 'to', max(q[1] for q in ctr))
