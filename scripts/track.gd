class_name Track
extends RefCounted
## The course. Everything is authored in beats (levels/*.json) and baked to lookup tables here.
## Distance down the hill is purely a function of song time, so gameplay can never drift off the music.
## World space: forward is -Z (z = -s), right is +X.

const STEP := 0.25
const GRAVITY := 36.0
const JUMP_BEATS := 1.5            ## default; a level can set "jump_beats". A plain jump is in the air for exactly this long
enum { FOREST, CANYON, CAVE, RIDGE }
const WALL := {"forest": FOREST, "canyon": CANYON, "cave": CAVE, "ridge": RIDGE}

var data: Dictionary
var spb: float                      ## seconds per beat
var end_beat: float
var jump_beats := JUMP_BEATS
var length: float
var n: int
var dist_tab := PackedFloat32Array()   # by 1/32 beat
var ctr := PackedFloat32Array()
var hw := PackedFloat32Array()
var base := PackedFloat32Array()       # smooth slope only
var kick := PackedFloat32Array()       # ramps and rollers on top
var gap := PackedByteArray()
var roll := PackedFloat32Array()       # banking
var wall := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
var obstacles: Array[Dictionary] = []  # sorted by s
var kickers: Array[Dictionary] = []
var gaps: Array[Dictionary] = []
## The shape of the land itself: what makes a hill more than a slide. All of it is ordinary snow, and all of it pushes the skis around
var step := PackedFloat32Array()       # cliffs: how far down they have taken us so far
var soft := PackedFloat32Array()       # the same without the edges, for the land around and the camera
var cup := [PackedFloat32Array(), PackedFloat32Array()]      # how high the left and right side curl up: halfpipes and banked corners
var lean := PackedFloat32Array()       # the whole slope tips to one side
var bumps := PackedFloat32Array(); var bump_c := PackedFloat32Array()      # moguls: how high, and where in the pattern
var deck := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]      # a raised road on one side: height, where it starts, which side
var loose := PackedFloat32Array()      # 0 flat piste, 1 let go of the keys and you slide
var draw := PackedFloat32Array()       # how hard it pulls. In a halfpipe exactly so hard that a swing takes a whole number of beats
var holes: Array[Dictionary] = []; var _hole := PackedInt32Array()      # a crevasse that takes only part of the width
const MOGUL := 3.0; const SIDE := 1.2  # metres between moguls, and the width of the slope up to a raised road

static func load_level(path: String) -> Track:
	var l := Level.open(path, Level.MAIN)
	for q in l.problems: push_error(q)
	return from(l.data)
static func from(d: Dictionary) -> Track:
	var t := Track.new(); t._build(d); return t

static func _keys(k: Array, b: float, smooth := false) -> float:
	if b <= k[0][0]: return k[0][1]
	for i in range(1, k.size()):
		if b < k[i][0]:
			var u: float = (b - k[i-1][0]) / (k[i][0] - k[i-1][0])
			if smooth: u = u * u * (3.0 - 2.0 * u)
			return lerpf(k[i-1][1], k[i][1], u)
	return k[-1][1]

static func _blend(w: Array, j: int) -> float: return 4.0 if w[j][1] == "forest" and w[j-1][1] == "ridge" else 1.0      # beats it takes one kind of wall to become the next. A forest rises out of the clouds slowly
func _build(d: Dictionary) -> void:
	data = d
	spb = 60.0 / d.bpm
	end_beat = d.end_beat; jump_beats = d.get("jump_beats", JUMP_BEATS)
	var last: int = int(d.last_beat) * 32
	dist_tab.resize(last + 1)
	var acc := 0.0
	for i in last + 1:
		dist_tab[i] = acc
		acc += _keys(d.speed, (i + 0.5) / 32.0) * d.metres_per_beat / 32.0
	length = dist_tab[last]
	n = int(length / STEP) + 1
	for a in [ctr, hw, base, kick, roll] + wall: a.resize(n)
	gap.resize(n)
	var h := 0.0
	for i in n:
		var b := beat_at(i * STEP)
		ctr[i] = _keys(d.center, b, true)
		hw[i] = _keys(d.width, b, true)
		h -= _keys(d.grade, b, true) * STEP
		base[i] = h
		var w := [0.0, 0.0, 0.0, 0.0]
		for j in d.walls.size():
			var cur: float = d.walls[j][0]
			var a := 1.0 if j == 0 else smoothstep(cur - _blend(d.walls, j), cur + _blend(d.walls, j), b)
			var z := 1.0 if j == d.walls.size() - 1 else 1.0 - smoothstep(float(d.walls[j+1][0]) - _blend(d.walls, j + 1), float(d.walls[j+1][0]) + _blend(d.walls, j + 1), b)
			w[WALL[d.walls[j][1]]] += a * z
		for j in 4: wall[j][i] = w[j]
	for a in [step, soft, lean, bumps, bump_c, loose, draw] + cup + deck: a.resize(n)
	_hole.resize(n); _hole.fill(-1)
	for e in d.events: _land(e)
	var sum := 0.0; var reach := 56      # 14 m either way
	for i in range(-reach, n): sum += step[mini(n - 1, i + reach)] - (step[i - reach - 1] if i - reach - 1 >= 0 else 0.0); if i >= 0: soft[i] = sum / (2 * reach + 1)
	for i in n:   # lean the snow into the turns
		var a := clampi(i - 24, 0, n - 1); var z := clampi(i + 24, 0, n - 1)
		roll[i] = clampf((ctr[a] + ctr[z] - 2.0 * ctr[i]) / 36.0 * 3.2, -0.16, 0.16)
	for e in d.events: if e.t == "gap": _event(e)      # first, the rails want to know what is under them
	for e in d.events: if e.t != "gap": _event(e)
	for k in kickers:   # ramps are never banked
		for i in range(maxi(0, int((k.s - k.len - 12.0) / STEP)), mini(n - 1, int((k.s + 2.0) / STEP))):
			roll[i] *= 1.0 - smoothstep(k.s - k.len - 12.0, k.s - k.len, i * STEP)
	obstacles.sort_custom(func(p, q): return p.s < q.s)

## Shapes that change the land under everything else, so they come first
func _land(e: Dictionary) -> void:
	if e.t not in ["ledge", "pipe", "lean", "moguls", "deck", "hole"]: return
	var s := dist(e.b); var i0 := int(s / STEP)
	if e.t == "ledge":
		for i in range(i0 + 1, n): step[i] -= e.h
		return
	var s1 := dist(e.b + e.len); var i1 := mini(n - 1, int(s1 / STEP)); var ease: float = minf(e.get("ease", 1.5), e.len * 0.5)
	var up0 := dist(e.b + ease); var up1 := dist(e.b + e.len - ease)
	match e.t:
		"pipe":
			for i in range(i0, i1 + 1):
				var q := i * STEP; var k := smoothstep(s, up0, q) * (1.0 - smoothstep(up1, s1, q)); var w := PI / (float(e.swing) * spb)
				for z in 2: if e.side == 0 or signf(e.side) == z * 2 - 1: cup[z][i] = maxf(cup[z][i], e.up * k)
				loose[i] = maxf(loose[i], k); draw[i] = clampf(w * w * hw[i] * hw[i] / (2.0 * maxf(0.5, e.up)), 3.0, 60.0)
		"lean":
			for i in range(i0, i1 + 1): var q := i * STEP; var k := smoothstep(s, up0, q) * (1.0 - smoothstep(up1, s1, q)); lean[i] += e.by * k; loose[i] = maxf(loose[i], k); draw[i] = GRAVITY * 0.8
		"moguls":
			for i in range(i0, i1 + 1): var q := i * STEP; var k := smoothstep(s, up0, q) * (1.0 - smoothstep(up1, s1, q)); bumps[i] = e.h * k; bump_c[i] = cos(PI * (beat_at(q) - e.b)); loose[i] = maxf(loose[i], 0.35 * k); draw[i] = GRAVITY
		"deck":      # a ramp up, and a sheer end
			for i in range(i0, i1 + 1): deck[0][i] = e.h * smoothstep(s, up0, i * STEP); deck[1][i] = e.x; deck[2][i] = signf(e.side + 0.01)
		"hole":
			for i in range(i0, i1 + 1): _hole[i] = holes.size()
			holes.append({"s": i0 * STEP, "s1": (i1 + 1) * STEP, "a": minf(e.from, e.to), "b": maxf(e.from, e.to), "sheer": e.sheer > 0.5, "ease": minf(dist(e.b + 0.8) - s, (s1 - s) * 0.45)})
## The two sides of a hole, s metres down the hill, as parts of the half width. Closed: both the same
func hole_edges(h: Dictionary, s: float) -> Vector2:
	if h.sheer: return Vector2(h.a, h.b)
	var mid: float = -1.0 if h.a < -0.99 else (1.0 if h.b > 0.99 else (h.a + h.b) * 0.5); var k := smoothstep(h.s, h.s + h.ease, s) * (1.0 - smoothstep(h.s1 - h.ease, h.s1, s))
	return Vector2(lerpf(mid, h.a, k), lerpf(mid, h.b, k))
func hole_at(s: float) -> int: return _hole[clampi(int(s / STEP), 0, n - 1)]
func in_hole(s: float, x: float) -> bool:      # a hand's width of the edge still holds you
	var i := hole_at(s); if i < 0: return false
	var e := hole_edges(holes[i], s); var w := half(s); var u := x - center(s); return u > e.x * w + 0.3 and u < e.y * w - 0.3
## The shape of the land across the hill, x metres from the left or right: everything that is not flat piste
func form(s: float, x: float) -> float:
	var f := clampf(s / STEP, 0.0, n - 1.001); var i := int(f); f -= i
	var u := x - lerpf(ctr[i], ctr[i+1], f); var w := lerpf(hw[i], hw[i+1], f); var side: PackedFloat32Array = cup[1 if u > 0.0 else 0]; var v := clampf(u / w, -1.0, 1.0)
	var y := lerpf(side[i], side[i+1], f) * v * v + lerpf(lean[i], lean[i+1], f) * clampf(u, -w, w)
	if bumps[i] > 0.0 or bumps[i+1] > 0.0: y += 0.5 * lerpf(bumps[i], bumps[i+1], f) * (1.0 + lerpf(bump_c[i], bump_c[i+1], f) * cos(PI * u / MOGUL))
	if deck[0][i] > 0.0: var sg: float = deck[2][i]; y += lerpf(deck[0][i], deck[0][i+1], f) * smoothstep(-SIDE * 0.75, SIDE * 0.25, sg * (u - deck[1][i] * w))
	return y
## How steeply the snow falls to the side, right is up when positive
func tilt(s: float, x: float) -> float: return (form(s, x + 0.2) - form(s, x - 0.2)) / 0.4

## How much further the slope falls away than a straight line would, over `beats` from beat b.
func _extra_drop(b: float, beats: float) -> float:
	var s := dist(b)
	return floor_y(s) + grade(s) * speed_at_beat(b) * beats * spb - floor_y(dist(b + beats))
## Upward speed (relative to the slope) that lands exactly `beats` later.
func hop(b: float, beats: float) -> float:
	var air := beats * spb
	return clampf(GRAVITY * 0.5 * air - _extra_drop(b, beats) / air, GRAVITY * 0.35 * air, GRAVITY * 0.65 * air)
## Upward speed (relative to the slope) that brings you from height h to height `to` exactly `beats` later.
func toss(b: float, beats: float, h: float, to: float) -> float:
	var air := beats * spb
	return GRAVITY * 0.5 * air + (to - h - _extra_drop(b, beats)) / air
## Where a rail is, s metres down the hill. The ones that start on snow come up out of it.
func rail_x(o: Dictionary, s: float) -> float: return center(s) + half(s) * lerpf(o.x0, o.x1, smoothstep(o.s, o.s1, s))
func rail_y(o: Dictionary, s: float) -> float:
	var y: float = floor_y(s) + o.h
	return lerpf(surface(s, rail_x(o, s)) + 0.04, y, smoothstep(o.s, o.s + 7.0, s)) if o.low else y
func kicker_at(s: float) -> Dictionary:
	for k in kickers: if absf(k.s - s) < 1.0: return k
	return {}

func _event(e: Dictionary) -> void:
	var s := dist(e.b)
	var sp := speed_at_beat(e.b)
	match e.t:
		"kicker":
			var air: float = e.air * spb
			var L := clampf(4.0 + e.air * 2.2, 8.0, 12.5)
			var v := (GRAVITY * 0.5 * air * air - _extra_drop(e.b, e.air)) / (air + L / (2.0 * sp))
			var top := v * L / (2.0 * sp)
			kickers.append({"s": s, "len": L, "h": top, "air": e.air, "b": e.b, "v": v})
			for i in range(maxi(0, int((s - L) / STEP)), int(s / STEP) + 1):
				var u := clampf((i * STEP - (s - L)) / L, 0.0, 1.0)
				kick[i] += top * u * u
		"ledge":      # the ground is suddenly somewhere else. You leave with just enough of a push to come down on the beat
			var lip := int(s / STEP) * STEP; var air: float = (e.b + e.air - beat_at(lip)) * spb; var drop := floor_y(lip) + grade(lip) * sp * air - floor_y(dist(e.b + e.air))
			kickers.append({"s": lip, "len": 0.5, "h": 0.0, "air": e.air, "b": e.b, "v": maxf(0.0, GRAVITY * 0.5 * air - drop / air), "ledge": true})
		"pipe", "lean", "moguls", "deck", "hole": pass
		"roll":
			var cnt: int = e.get("n", 1)
			for k in cnt:
				var L := sp * spb * 0.92 / cnt
				var mid := s + sp * spb * k / cnt
				for i in range(maxi(0, int((mid - L / 2) / STEP)), int((mid + L / 2) / STEP) + 1):
					kick[i] += (0.85 if cnt == 1 else 0.38) * (0.5 + 0.5 * cos(TAU * (i * STEP - mid) / L))
		"gap":
			var s1 := dist(e.b + e.len)
			gaps.append({"s": s, "s1": s1})
			for i in range(int(s / STEP), int(s1 / STEP) + 1): gap[i] = 1
		_:
			var o := {"t": e.t, "s": s, "s1": s, "b": e.b, "x": center(s) + e.get("x", 0.0) * half(s), "r": 0.0, "h": 99.0, "clear": e.get("clear", 0.0), "hit": false, "i": obstacles.size()}
			match e.t:
				"rock": o.r = 1.35; o.h = 1.7
				"tree", "pillar": o.r = 0.8
				"snowman": o.r = 1.0; o.h = 2.2
				"fin": o.r = 0.75; o.s1 = dist(e.b + e.len); o.h = 5.0
				"log": o.h = 0.95
				"flags": o.r = 2.5
				"drop": o.r = 1.45; o.h = 2.4; o.lead = e.get("lead", 2.0)
				"timber": o.h = 0.95; o.lead = e.get("lead", 2.0); o.side = signf(e.get("side", 1.0) + 0.01)
				"ice": o.h = 2.9
				"hoop": o.r = 2.6; o.up = e.get("up", 4.0); o.air = e.get("air", 2.0); o.to = e.get("to", 4.0)
				"rail": o.s1 = dist(e.b + e.get("len", 4.0)); o.h = 0.8; o.x0 = e.get("x", 0.0); o.x1 = e.get("to", o.x0); o.low = not in_gap(s)
			obstacles.append(o)

# ---- lookups
func dist(b: float) -> float:
	var f := clampf(b * 32.0, 0.0, dist_tab.size() - 1.001)
	var i := int(f)
	return lerpf(dist_tab[i], dist_tab[i+1], f - i)
func speed_at_beat(b: float) -> float:   ## m/s
	return (dist(b + 0.05) - dist(b - 0.05)) / (minf(0.05, b) + 0.05) / spb
func beat_at(s: float) -> float:
	var lo := 0; var hi := dist_tab.size() - 1
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if dist_tab[m] <= s: lo = m
		else: hi = m
	return (lo + (s - dist_tab[lo]) / maxf(0.0001, dist_tab[hi] - dist_tab[lo])) / 32.0
func _at(a: PackedFloat32Array, s: float) -> float:
	var f := clampf(s / STEP, 0.0, n - 1.001)
	var i := int(f)
	return lerpf(a[i], a[i+1], f - i)
func center(s: float) -> float: return _at(ctr, s)
func half(s: float) -> float: return _at(hw, s)
func floor_y(s: float) -> float: return _at(base, s) + _at(step, s)
func eased(s: float) -> float: return _at(soft, s) - _at(step, s)      ## from the floor to what it would be if the cliffs were slopes
func weight(k: int, s: float) -> float: return _at(wall[k], s)
func in_gap(s: float) -> bool: return gap[clampi(int(s / STEP), 0, n - 1)] == 1
func center_slope(s: float) -> float: return (center(s + 1.0) - center(s - 1.0)) * 0.5
func grade(s: float) -> float: return (_at(base, s + 1.0) - _at(base, s - 1.0)) * 0.5      # without the cliffs
## Snow height including ramps and banking, ignoring gaps. Used for visuals and as the reference height.
func surface(s: float, x: float) -> float:
	var u := x - center(s)
	var w := half(s)
	var e := clampf((absf(u) / w - 0.72) / 0.28, 0.0, 1.0)
	return floor_y(s) + _at(kick, s) + _at(roll, s) * clampf(u, -w, w) + e * e * 0.7 * (1.0 - weight(RIDGE, s)) + form(s, x)
## Height profile along the run only (no banking): this is what can throw you into the air.
func profile(s: float) -> float: return floor_y(s) + _at(kick, s)
## What the skis can actually stand on.
func ground(s: float, x: float) -> float:
	if in_gap(s) or in_hole(s, x): return floor_y(s) - 60.0
	if weight(RIDGE, s) > 0.5 and absf(x - center(s)) > half(s) + 0.35: return floor_y(s) - 60.0
	return surface(s, x)
