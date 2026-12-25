class_name SkiBot
extends RefCounted
## Autopilot: plans a line through the corridor, then presses keys like a person would.
## Used by the tests to prove every level can be finished, and for the attract mode behind the title.

const DS := 3.0
var track: Track
var line := PackedFloat32Array()
var todo: Array = []
var _i := 0

func _init(tr: Track) -> void:
	track = tr
	var lanes := 13; var cnt := int(track.length / DS) + 1
	var cost := PackedFloat32Array(); cost.resize(lanes)
	var from: Array[PackedByteArray] = []
	var oi := 0
	for k in cnt:
		var s := k * DS; var c := track.center(s); var w := track.half(s)
		while oi < track.obstacles.size() and track.obstacles[oi].s1 < s - 8.0: oi += 1
		var nc := PackedFloat32Array(); nc.resize(lanes); var fr := PackedByteArray(); fr.resize(lanes)
		var pw := track.half(maxf(0.0, s - DS)); var pc := track.center(maxf(0.0, s - DS))
		for j in lanes:
			var f := (j - (lanes - 1) / 2.0) / ((lanes - 1) / 2.0) * 0.74
			var x := c + f * w; var pen := f * f * 0.25
			for q in range(oi, track.obstacles.size()):
				var o: Dictionary = track.obstacles[q]
				if o.s > s + 5.0: break
				if s > o.s - 5.0 and s < o.s1 + 3.0:
					var gapx: float = absf(x - o.x) - o.r
					if o.t in ["rock", "tree", "pillar", "fin", "drop"]: pen += maxf(0.0, 1.0 - gapx) * 40.0 + maxf(0.0, 2.2 - gapx) * 1.2
					if o.t in ["flags", "hoop"]: pen += maxf(0.0, absf(x - o.x) - 0.5) * 12.0
					if o.t == "rail": pen += maxf(0.0, absf(x - track.rail_x(o, clampf(s, o.s, o.s1))) - 0.3) * 12.0
					if o.t == "snowman": pen -= 0.3 * maxf(0.0, 1.2 - absf(x - o.x))
			if track._at(track.deck[0], s + 14.0) > 0.0: pen += maxf(0.0, 2.6 - absf(x - track.center(s) - track._at(track.deck[1], s + 14.0) * w)) * 12.0      # up or down, not along the edge
			for ahead in [0.0, 5.0]:
				var hi := track.hole_at(s + ahead)
				if hi >= 0 and not track.holes[hi].sheer: var he := track.hole_edges(track.holes[hi], s + ahead) * track.half(s + ahead); var u := x - track.center(s + ahead); pen += clampf(minf(u - he.x, he.y - u) + 1.3, 0.0, 3.0) * 30.0
			var best := 1e9
			for p in lanes:
				var px := pc + (p - (lanes - 1) / 2.0) / ((lanes - 1) / 2.0) * 0.74 * pw
				var v := cost[p] + pow((x - px) / DS, 2) * 4.0
				if v < best: best = v; fr[j] = p
			nc[j] = best + pen
		cost = nc; from.append(fr)
	var at := 0
	for j in lanes: if cost[j] < cost[at]: at = j
	line.resize(cnt)
	for k in range(cnt - 1, -1, -1):
		line[k] = track.center(k * DS) + (at - (lanes - 1) / 2.0) / ((lanes - 1) / 2.0) * 0.74 * track.half(k * DS)
		at = from[k][at]
	todo = track.data.get("do", [])

func reset(beat: float) -> void:
	_i = 0
	while _i < todo.size() and todo[_i][0] < beat: _i += 1

func _x(s: float) -> float:
	var f := clampf(s / DS, 0.0, line.size() - 1.001); var i := int(f)
	return lerpf(line[i], line[i+1], f - i)

func input(sim: SkiSim) -> int:
	var b := sim.beat()
	if _i < todo.size() and b >= todo[_i][0]:
		var act: String = todo[_i][1]
		if b > todo[_i][0] + 0.12: _i += 1
		match act:
			"jump": return SkiSim.SPACE
			"double": return SkiSim.SPACE | SkiSim.D
			"slam": return SkiSim.SPACE | SkiSim.U
			"slamL": return SkiSim.SPACE | SkiSim.L
			"slamR": return SkiSim.SPACE | SkiSim.R
	var look := 0.16 * sim.speed
	var want := (_x(sim.s + look) - sim.x) / 0.16; if sim.grounded: want += clampf(track.tilt(sim.s, sim.x), -1.0, 1.0) * SkiSim.PULL * 0.7      # lean against the slope
	var out := 0
	if absf(want) > 3.5 and absf(want - sim.vx) > -99.0:
		if absf(want) > absf(sim.vx) * 0.9 or signf(want) != signf(sim.vx):
			out = SkiSim.R if want > 0 else SkiSim.L
			if absf(want) > 15.0: out |= SkiSim.SHIFT
	return out
