class_name Mapper
extends RefCounted
## Writes a course for a Song at a chosen difficulty: which move goes on which beat. Whether it can be ridden is Prover's job.
## A move is one thing to do (a corner, a log, a slam...) with everything it needs, so it can be taken out whole.
## The moves and their timings are those of the hand-written levels (tools/make_shiawase.py), in seconds so they work at any tempo.

const MPS := 38.75            ## metres a second at speed 1.0, as in shiawase
const BLOCK := 8              ## beats the song is judged in
enum { QUIET, DRIVE, BUILD, DROP }
const SWING := {QUIET: [7.0, 1.3], DRIVE: [9.0, 0.8], DROP: [11.0, 0.6]}   ## a corner: metres sideways, seconds it takes

## What a difficulty changes, one entry per Level.PISTES.
## air: about how long a plain jump is, seconds. grid: obstacles land on multiples of this many beats.
## rest: seconds of nothing after a move. every: one move in this many is a plain corner.
## turn, quick: a corner's width and time, times this. pace, wide: speed and corridor width, times this.
## hops: most logs in a row. gates: trees or rocks in a slalom. pool: how often each move comes up.
const TIERS := {
	"green": {"air": 0.9, "grid": 4.0, "rest": {QUIET: 2.0, DRIVE: 1.3, DROP: 0.8}, "every": 2, "turn": 0.8, "quick": 1.2, "pace": 0.9, "wide": 1.2, "hops": 1, "gates": 2, "pool": {
		QUIET: {"flags": 3.0, "tree": 2.0, "log": 1.0, "ramp": 1.0},
		DRIVE: {"flags": 2.0, "tree": 2.0, "log": 2.0, "ramp": 1.0},
		DROP: {"log": 2.0, "trees": 1.0, "rocks": 1.0, "ramp": 1.0}}},
	"blue": {"air": 0.8, "grid": 2.0, "rest": {QUIET: 1.2, DRIVE: 0.45, DROP: 0.1}, "every": 2, "turn": 1.0, "quick": 1.0, "pace": 1.0, "wide": 1.0, "hops": 1, "gates": 2, "pool": {
		QUIET: {"flags": 3.0, "tree": 2.0, "log": 1.0, "ramp": 1.0},
		DRIVE: {"log": 2.0, "trees": 2.0, "rocks": 2.0, "ramp": 1.0, "gap": 1.0, "timber": 1.0, "slam": 1.0},
		DROP: {"log": 2.0, "rocks": 2.0, "trees": 1.0, "fin": 1.0, "gap": 1.5, "slam": 2.0, "side": 1.0, "double": 1.0, "chasm": 0.6, "ice": 0.8}}},
	"red": {"air": 0.7, "grid": 1.0, "rest": {QUIET: 0.5, DRIVE: 0.1, DROP: 0.0}, "every": 3, "turn": 1.1, "quick": 0.9, "pace": 1.08, "wide": 0.93, "hops": 2, "gates": 3, "pool": {
		QUIET: {"log": 2.0, "tree": 1.0, "trees": 2.0, "flags": 1.0, "gap": 1.0},
		DRIVE: {"log": 2.0, "trees": 2.0, "rocks": 2.0, "gap": 1.5, "timber": 1.0, "slam": 1.5, "fin": 1.0, "double": 0.5, "ice": 0.5},
		DROP: {"log": 2.0, "rocks": 2.0, "trees": 2.0, "fin": 1.0, "gap": 1.5, "slam": 2.0, "side": 1.0, "double": 1.5, "chasm": 0.4, "ice": 1.0}}},
	"black": {"air": 0.6, "grid": 0.5, "rest": {QUIET: 0.15, DRIVE: 0.0, DROP: 0.0}, "every": 4, "turn": 1.2, "quick": 0.8, "pace": 1.15, "wide": 0.88, "hops": 3, "gates": 4, "pool": {
		QUIET: {"log": 2.0, "trees": 2.0, "rocks": 1.0, "gap": 1.0, "double": 0.5, "slam": 1.0},
		DRIVE: {"log": 3.0, "trees": 3.0, "rocks": 2.0, "gap": 2.0, "timber": 1.0, "slam": 1.5, "side": 0.5, "double": 1.5, "ice": 1.0, "fin": 1.0},
		DROP: {"log": 3.0, "trees": 3.0, "rocks": 2.0, "gap": 2.0, "slam": 1.5, "side": 1.0, "double": 2.0, "ice": 1.5, "fin": 1.0}}},
}

var spb := 0.5
var piste := "blue"           ## a key of TIERS
var tier: Dictionary          ## TIERS[piste]
var jump := 2.0               ## beats a plain jump lasts
var end_beat := 0
var kinds := PackedInt32Array()           ## one per BLOCK beats
var moves: Array[Dictionary] = []         ## in order, none overlapping: {"from", "to", "events", "do", "swing", "pad"}
var _rng := RandomNumberGenerator.new()
var _x := 0.0; var _way := 1.0

## song: needs at least 32 beats. piste_: a key of TIERS. seed_ decides every choice: the same song, difficulty and seed give the same course.
static func plan(song: Song, seed_: int, piste_: String) -> Mapper:
	assert(song.loud.size() >= 32, "too short to make a course of")
	assert(TIERS.has(piste_), "no such difficulty: " + piste_)
	var m := Mapper.new()
	m._rng.seed = seed_
	m.piste = piste_; m.tier = TIERS[piste_]
	m.spb = 60.0 / song.bpm
	m.jump = clampf(roundf(m.tier.air / m.spb * 2.0) / 2.0, 1.0, 4.0)
	m.end_beat = (song.loud.size() / 4) * 4
	m.kinds = parts(song.loud)
	m._fill()
	return m

## What each block of the song is: quiet, driving, building up to a drop, or a drop. By how loud it is next to the rest of the song.
static func parts(loud: PackedFloat32Array) -> PackedInt32Array:
	var level := PackedFloat32Array()
	for i in range(0, loud.size(), BLOCK):
		var sum := 0.0; var n := mini(BLOCK, loud.size() - i)
		for k in n: sum += loud[i + k]
		level.append(sum / n)
	var sorted := level.duplicate(); sorted.sort()
	var lo: float = sorted[int(sorted.size() * 0.1)]; var hi: float = sorted[int((sorted.size() - 1) * 0.9)]
	var out := PackedInt32Array()
	for i in level.size():
		if hi - lo < 3.0: out.append(DRIVE if (i / 4) % 2 == 0 else DROP)      # equally loud all the way: take turns, so it is not one long sameness
		else:
			var u := (level[i] - lo) / (hi - lo)
			out.append(DROP if u > 0.72 else (QUIET if u < 0.4 else DRIVE))
	for i in out.size() - 1:
		if out[i] != DROP and out[i + 1] == DROP and i > 0: out[i] = BUILD
	return out

func kind_at(beat: float) -> int: return kinds[clampi(int(beat) / BLOCK, 0, kinds.size() - 1)]

func _beats(seconds: float) -> float: return snappedf(seconds / spb, 0.5)
func _whole_air(seconds: float, least: int) -> int: return clampi(roundi(seconds / spb), least, 6)
func _e(beat: float, type: String, more := {}) -> Dictionary: more.b = snappedf(beat, 0.001); more.t = type; return more
func _side() -> float: return 1.0 if _rng.randf() < 0.5 else -1.0
func _next_way() -> float:                 ## corners alternate, but the run as a whole never wanders far
	_way = -signf(_x) if absf(_x) > 30.0 else -_way
	return _way
func _add(from: float, to: float, events: Array, presses := [], swing := [], pad := false) -> void:
	moves.append({"from": from, "to": to, "events": events, "do": presses, "swing": swing, "pad": pad})

func _fill() -> void:
	var b := 6.0                            # the first beats are for looking around
	var stop := end_beat - 8.0
	var move := 0                           # one in tier.every is a plain corner
	var dropped := false
	while b < stop:
		var block := int(b) / BLOCK
		var kind := kinds[clampi(block, 0, kinds.size() - 1)]
		if kind == DROP and not dropped:
			var at := float(maxi(block * BLOCK, ceili(b)))
			_add(at, at + 1.0, [_e(at, "pad")], [], [], true)
			b = at + 1.0; dropped = true; continue
		dropped = kind == DROP
		if kind == BUILD:
			var next := float((block + 1) * BLOCK)
			b = maxf(b, _build_up(b, next)); continue
		var limit := minf(stop, _next_of(block, [BUILD]))
		if move % int(tier.every) == 0:
			var dx: float = SWING[kind][0] * tier.turn * _rng.randf_range(0.85, 1.15) * _next_way(); var n := maxf(1.0, _beats(SWING[kind][1] * tier.quick))
			var at := ceilf(b)
			if at + n <= limit:
				_add(at, at + n, [], [], [at, snappedf(dx, 0.01), n]); _x += dx; b = at + n + _beats(tier.rest[kind])
			else: b = limit
		else:
			b = _obstacle(_pick(tier.pool[kind]), b, limit, kind)
		move += 1

func _next_of(block: int, which: Array) -> float:
	for i in range(block, kinds.size()): if kinds[i] in which: return float(i * BLOCK)
	return float(end_beat)

func _pick(pool: Dictionary) -> String:
	var total := 0.0
	for k in pool: total += pool[k]
	var at := _rng.randf() * total
	for k in pool:
		at -= pool[k]
		if at <= 0.0: return k
	return pool.keys()[-1]

## Rollers on every beat and then, if there is room, over the edge: the flight lands as the drop starts.
func _build_up(b: float, drop_at: float) -> float:
	var air := _whole_air(1.6, 2)
	var from := ceilf(b)
	var edge := drop_at - air - 1.0
	var rolls: Array = []
	var q := from
	while q < edge - 1.0: rolls.append(_e(q, "roll")); q += 1.0
	if not rolls.is_empty(): _add(from, q, rolls)
	if edge >= from:
		_add(edge, drop_at - 0.5, [_e(edge, "kicker", {"air": air}), _e(edge + 0.16 / spb, "gap", {"len": maxf(0.5, snappedf(air - 0.4 / spb, 0.001))})])
	return drop_at

## Places one obstacle at or after beat b. Returns where the next move may start, or limit if it did not fit.
## Things you meet land on the difficulty's grid: whole bars at the easiest, half beats at the hardest.
func _obstacle(kind_of: String, b: float, limit: float, part: int) -> float:
	var lead := 0.0
	match kind_of:
		"log", "gap", "timber": lead = jump * 0.5
		"ice": lead = jump
	if kind_of == "timber": lead = maxf(lead, 2.0)
	var at := ceilf((b + lead) / tier.grid) * float(tier.grid)
	var from := at - lead
	var to := at + 1.0
	var events: Array = []; var presses: Array = []; var swing: Array = []
	var dx := 0.0
	match kind_of:
		"flags":
			var x := 0.4 * _side()
			for i in 3: events.append(_e(at + i * 2.0, "flags", {"x": x if i % 2 == 0 else -x}))
			to = at + 5.0
		"tree": events.append(_e(at, "tree", {"x": 0.5 * _side()})); to = at + 1.0
		"trees", "rocks":
			var x := 0.5 * _side(); var apart := maxf(0.5, _beats(0.35))
			var what := "tree" if kind_of == "trees" else "rock"
			for i in int(tier.gates): events.append(_e(at + i * apart, what, {"x": x if i % 2 == 0 else -x}))
			to = at + (tier.gates - 1) * apart + _beats(0.3)
		"fin":
			var n := clampf(_beats(0.4), 0.5, 3.0)
			events.append(_e(at, "fin", {"x": 0.45 * _side(), "len": n})); to = at + n + _beats(0.3)
		"log":                                       # one, or several to jump in a row
			var period := ceilf((jump + 0.25) * 2.0) / 2.0
			var n := _rng.randi_range(1, tier.hops)
			for i in n: events.append(_e(at + i * period, "log")); presses.append([at + i * period - jump * 0.5, "jump"])
			to = at + (n - 1) * period + jump * 0.5 + 0.5
		"gap":
			events.append(_e(at - jump * 0.325, "gap", {"len": maxf(0.5, snappedf(jump * 0.65, 0.001))})); presses.append([at - jump * 0.5, "jump"]); to = at + jump * 0.5 + 0.5
		"timber":
			events.append(_e(at, "timber", {"side": _side(), "lead": 2.0})); presses.append([at - jump * 0.5, "jump"]); to = at + jump * 0.5 + 0.5
		"double":
			events.append(_e(at + jump * 0.175, "gap", {"len": maxf(0.5, snappedf(jump * 1.15, 0.001))})); presses.append([at, "jump"]); presses.append([at + jump * 0.51, "double"]); to = at + jump * 1.6 + 0.5
		"ice":
			events.append(_e(at, "ice")); presses.append([at - jump, "jump"]); presses.append([at - jump * 0.5, "slam"]); to = at + 1.0
		"ramp":
			var air := _whole_air(0.8, 1)
			events.append(_e(at, "kicker", {"air": air})); to = at + air + 0.5
		"chasm":
			var air := _whole_air(1.6, 2)
			events.append(_e(at, "kicker", {"air": air})); events.append(_e(at + 0.16 / spb, "gap", {"len": maxf(0.5, snappedf(air - 0.4 / spb, 0.001))})); to = at + air + 1.0
		"slam":
			var air := _whole_air(1.2, 2)
			events.append(_e(at, "kicker", {"air": air})); events.append(_e(at + air * 0.807, "arch", {"clear": 4.0})); presses.append([at + air * 0.553, "slam"]); to = at + air + 1.0
		"side":
			var air := _whole_air(1.2, 2)
			dx = 11.0 * _next_way()
			events.append(_e(at, "kicker", {"air": air})); events.append(_e(at + air * 0.833, "arch", {"clear": 4.0})); presses.append([at + air * 0.5, "slamR" if dx > 0.0 else "slamL"])
			swing = [at + air * 0.45, dx, air * 0.383]; to = at + air + 1.0
		_: assert(false, "no such move: " + kind_of)
	if to > limit: return limit
	_add(from, to, events, presses, swing)
	_x += dx
	return to + _beats(tier.rest[part])

# ------------------------------------------------------------------ the level
## The moves as a level file. about: the fields that say what it is (id, title, artist, music, offset, gain).
func level(about: Dictionary) -> Dictionary:
	var last := end_beat + 30
	var events: Array = []; var presses: Array = []; var center: Array = [[0.0, 0.0]]; var pads: Array = []; var x := 0.0
	for m in moves:
		events.append_array(m.events); presses.append_array(m.do)
		if m.pad: pads.append(m.from)
		if not m.swing.is_empty():
			if m.swing[0] > center[-1][0]: center.append([snappedf(m.swing[0], 0.001), snappedf(x, 0.01)])
			x += m.swing[1]; center.append([snappedf(m.swing[0] + m.swing[2], 0.001), snappedf(x, 0.01)])
	center.append([float(last), snappedf(x, 0.01)])
	events.append(_e(end_beat, "finish"))
	events.sort_custom(func(p, q): return p.b < q.b)
	presses.sort_custom(func(p, q): return p[0] < q[0])
	var d := about.duplicate()
	d.merge({"format": Level.FORMAT, "bpm": snappedf(60.0 / spb, 0.001), "jump_beats": jump, "metres_per_beat": snappedf(clampf(MPS * spb, 4.0, 40.0), 0.01), "end_beat": end_beat, "last_beat": last, "piste": piste,
		"events": events, "do": presses, "center": center, "speed": _speed(pads, last), "tips": _tips()})
	d.merge(_scenery(last))
	return d

## Faster in the loud parts and on harder pistes, and every drop starts with a real shove (a speed pad is part of the speed curve).
func _speed(pads: Array, last: int) -> Array:
	const PACE := {QUIET: 0.85, DRIVE: 0.98, BUILD: 1.0, DROP: 1.14}
	var curve: Array = [[0.0, 0.05], [4.0, 0.7]]
	for i in range(1, ceili(float(end_beat) / BLOCK)): curve.append([float(i * BLOCK), PACE[kinds[i]] * tier.pace])
	curve.append_array([[float(end_beat + 2), 1.05], [float(end_beat + 9), 0.6], [float(end_beat + 17), 0.05], [float(last), 0.05]])
	const KICK := [[0.0, 0.0], [0.6, 0.14], [4.0, 0.14], [7.5, 0.0]]
	var beats := {}
	for q in curve: beats[q[0]] = true
	for p in pads: for k in KICK: beats[p + k[0]] = true
	var order := beats.keys(); order.sort()
	var out: Array = []
	for b: float in order:
		if b > last: break
		var push := 0.0
		for p: float in pads: if b >= p and b - p <= 7.5: push += Track._keys(KICK, b - p)
		out.append([snappedf(b, 0.001), snappedf(Track._keys(curve, b) * (1.0 + push), 0.0001)])
	return out

## The hints a first ride needs, when the move first comes up.
func _tips() -> Array:
	var out: Array = [[1.0, "A D", "steer"]]
	for m in moves:
		if out.size() == 1 and not m.do.is_empty() and m.do[0][1] == "jump": out.append([snappedf(maxf(2.0, m.do[0][0] - 0.4), 0.001), "SPACE", "jump"])
	for m in moves:
		if m.do.any(func(q): return q[1] == "slam"): out.append([snappedf(maxf(2.0, m.from - 1.0), 0.001), "hold SPACE then W", "slam"]); break
	out.sort_custom(func(p, q): return p[0] < q[0])
	return out

## Light, weather, walls, width, steepness and how hard the world pumps: everything that is looked at rather than done.
func _scenery(last: int) -> Dictionary:
	const SKIES := {QUIET: ["bluehour", "dawn", "dusk", "night"], DRIVE: ["dawn", "day", "dusk", "night"], BUILD: ["gather"], DROP: ["storm", "day", "night", "crimson"]}
	const WIDTH := {QUIET: 8.0, DRIVE: 6.8, BUILD: 6.6, DROP: 5.6}
	const GRADE := {QUIET: 0.23, DRIVE: 0.28, BUILD: 0.29, DROP: 0.33}
	const PUMP := {QUIET: 0.3, DRIVE: 0.55, BUILD: 0.75, DROP: 1.0}
	var sections: Array = []; var walls: Array = [[0.0, "forest"]]; var width: Array = [[0.0, 11.0]]; var grade: Array = [[0.0, 0.18]]; var energy: Array = [[0, 0.15]]
	var seen := {QUIET: 0, DRIVE: 0, BUILD: 0, DROP: 0}; var was := -1; var sky := ""; var wall := "forest"; var quiets := 0
	for b in range(0, end_beat, 16):
		var kind := kind_at(b)
		var changed := kind != was
		if changed:
			sky = SKIES[kind][seen[kind] % SKIES[kind].size()]; seen[kind] += 1
		sections.append({"b": b, "sky": sky, "lead": 4.0} if changed and b > 0 else {"b": b, "sky": sky})
		was = kind
	was = -1
	for i in kinds.size():
		var b := float(i * BLOCK); var kind := kinds[i]
		if b >= end_beat: break
		if kind == was: continue
		was = kind
		if b > 0.0:
			var next := wall
			if kind == DROP: next = "canyon"
			elif kind == QUIET: quiets += 1; next = "ridge" if quiets % 2 == 1 else "forest"
			else: next = "forest"
			if next != wall: walls.append([b, next]); wall = next
			width.append([b, width[-1][1]]); grade.append([b, grade[-1][1]])
		width.append([b + 2.0, WIDTH[kind] * tier.wide]); grade.append([b + 2.0, GRADE[kind]]); energy.append([int(b), PUMP[kind]])
	if wall != "forest": walls.append([float(end_beat - 2), "forest"])
	width.append_array([[float(end_beat), width[-1][1]], [float(end_beat + 4), 14.0], [float(last), 30.0]])
	grade.append_array([[float(end_beat), 0.3], [float(end_beat + 6), 0.14], [float(end_beat + 16), 0.02]])
	sections.append({"b": end_beat, "sky": "sunrise", "lead": 4.0}); energy.append([end_beat, 0.0])
	return {"sections": sections, "walls": walls, "width": width, "grade": grade, "energy": energy}
