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

static func load_level(path: String) -> Track:
	return from(JSON.parse_string(FileAccess.get_file_as_string(path)))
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
	for i in n:   # lean the snow into the turns
		var a := clampi(i - 24, 0, n - 1); var z := clampi(i + 24, 0, n - 1)
		roll[i] = clampf((ctr[a] + ctr[z] - 2.0 * ctr[i]) / 36.0 * 3.2, -0.16, 0.16)
	for e in d.events: if e.t == "gap": _event(e)      # first, the rails want to know what is under them
	for e in d.events: if e.t != "gap": _event(e)
	for k in kickers:   # ramps are never banked
		for i in range(maxi(0, int((k.s - k.len - 12.0) / STEP)), mini(n - 1, int((k.s + 2.0) / STEP))):
			roll[i] *= 1.0 - smoothstep(k.s - k.len - 12.0, k.s - k.len, i * STEP)
	obstacles.sort_custom(func(p, q): return p.s < q.s)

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
func floor_y(s: float) -> float: return _at(base, s)
func weight(k: int, s: float) -> float: return _at(wall[k], s)
func in_gap(s: float) -> bool: return gap[clampi(int(s / STEP), 0, n - 1)] == 1
func center_slope(s: float) -> float: return (center(s + 1.0) - center(s - 1.0)) * 0.5
func grade(s: float) -> float: return (floor_y(s + 1.0) - floor_y(s - 1.0)) * 0.5
## Snow height including ramps and banking, ignoring gaps. Used for visuals and as the reference height.
func surface(s: float, x: float) -> float:
	var u := x - center(s)
	var w := half(s)
	var e := clampf((absf(u) / w - 0.72) / 0.28, 0.0, 1.0)
	return floor_y(s) + _at(kick, s) + _at(roll, s) * clampf(u, -w, w) + e * e * 0.7 * (1.0 - weight(RIDGE, s))
## Height profile along the run only (no banking): this is what can throw you into the air.
func profile(s: float) -> float: return floor_y(s) + _at(kick, s)
## What the skis can actually stand on.
func ground(s: float, x: float) -> float:
	if in_gap(s): return floor_y(s) - 60.0
	if weight(RIDGE, s) > 0.5 and absf(x - center(s)) > half(s) + 0.35: return floor_y(s) - 60.0
	return surface(s, x)
