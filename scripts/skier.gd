class_name Skier
extends Node3D
## A bean floating above a pair of skis, or another plain shape, or a snowboard. The shape is as plain as it gets, so all the life is in the motion:
## every channel is a stiff underdamped spring, the body bends and squashes, the skis edge, split and carve. What it wears never changes how it rides.

enum { BENDX, BENDZ, HIP, LEAN, PITCH, SPREAD, SKIYAW, SKIPITCH, SPLIT, WEDGE, EDGE, SQUASH, LIFT, FLEX, COUNT }
const REST := [0.0, -0.16, 0.0, 0.0, -0.10, 0.23, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0]
const FIRM := [BENDX, HIP, LEAN, SKIYAW, EDGE, SPREAD]   ## these follow the turn exactly, only the rest is allowed to bounce

const FLOAT := 0.20      ## the bean hovers this far above the snow (in its own metres), clear of the skis: nothing connects them

var p := PackedFloat32Array(); var v := PackedFloat32Array(); var goal := PackedFloat32Array()
var lean := Node3D.new(); var flip := Node3D.new(); var rig := Node3D.new(); var body := MeshInstance3D.new(); var skis: Array[Ski] = []; var board: Ski; var boarding := false; var figure := {}; var tips: Array[Node3D] = []
var mat: ShaderMaterial; var spin := Vector3.ZERO; var trick := {}; var flash := 0.0; var clock := 0.0
var turn := 0.0          ## how deep in a turn, -1 left .. 1 right. Everything about riding follows from this
var turn_v := 0.0; var keys := 0.0; var pressed := 0.0; var air := 0.0; var ski_mat: Array[ShaderMaterial] = []; var lit := -1.0
# the soft part: the head lags behind every knock and swings back, a ripple runs up through the body after a hit
var sway := Vector2.ZERO; var sway_v := Vector2.ZERO; var curl := Vector2.ZERO; var curl_v := Vector2.ZERO; var slide := 0.0; var slide_v := 0.0; var across := 0.0      ## on a rail it turns across it: how far, how fast, how far it wants to
var ripple := 0.0; var ripple_t := 9.0; var was_p := Vector3.INF; var was_v := Vector3.ZERO

func _ready() -> void:
	add_child(lean); lean.add_child(flip); flip.add_child(rig); flip.position.y = 0.56; rig.position.y = -0.56
	mat = ShaderMaterial.new(); mat.shader = preload("res://shaders/bean.gdshader"); body.material_override = mat; body.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3.5, 3)); body.position.y = FLOAT; rig.add_child(body)
	for e: float in [-1.0, 1.0, 0.0]: var s := Ski.make(e); rig.add_child(s); skis.append(s)
	board = skis.pop_back()
	p.resize(COUNT); v.resize(COUNT); goal.resize(COUNT)
	for i in COUNT: p[i] = REST[i]; goal[i] = REST[i]

func kick(ch: int, vel: float) -> void: v[ch] += vel
## o: what Gear.outfit() says, slot -> item. Each slot is put on here and nowhere else.
func wear(o: Dictionary) -> void:
	figure = Figure.make(o.shape.id); body.mesh = figure.mesh; mat.set_shader_parameter("height", figure.height); mat.set_shader_parameter("color", o.body.color)
	boarding = o.ride.id == "board"; var on: Array[Ski] = skis.duplicate(); if boarding: on.assign([board])
	var paint: Dictionary = o.paint if o.paint.has("tint") else o.paint.merged({"tint": o.body.color})
	ski_mat.clear(); lit = -1.0; board.visible = boarding
	for s in skis: s.visible = not boarding
	for s in on: s.wear(o[o.ride.id], paint); ski_mat.append(s.mat)
	tips.assign([board.tail, board.nose] if boarding else [skis[0].tail, skis[1].tail])
## a shove in m/s, x sideways, y up, z backwards
func knock(d: Vector3) -> void: sway_v += Vector2(d.x, d.z) * 0.55; curl_v -= Vector2(d.x, d.z) * 0.9; v[SQUASH] += d.y * 0.6; ripple = maxf(ripple * exp(-ripple_t * 5.0), clampf(d.length() * 0.012, 0.0, 0.09)); ripple_t = 0.0
func hop() -> void: ripple = 0.08; ripple_t = 0.0; sway_v += Vector2(turn * 0.8, 1.9); curl_v.y -= 1.6; p[SQUASH] = 0.62; v[SQUASH] = 21.0; p[LIFT] = 0.0
func stomp(power: float) -> void: ripple = lerpf(0.05, 0.17, power); ripple_t = 0.0; curl_v += Vector2(randf_range(-1.0, 1.0) * 2.0, -4.0) * power; sway_v += Vector2(-turn * 2.0 + randf_range(-0.8, 0.8), -3.6) * lerpf(0.55, 1.0, power); p[SQUASH] = lerpf(0.88, 0.46, power); v[SQUASH] = 0.0; p[SPREAD] = lerpf(0.2, 0.32, power); p[FLEX] = -0.02; v[FLEX] = 2.0 + power * 7.0; trick = {}; spin = Vector3.ZERO
## turns: revolutions about x (+ is backwards), y (spin), z (corkscrew)
func do_trick(turns: Vector3, dur: float, snap := true) -> void: trick = {"r": turns, "t": 0.0, "d": dur, "snap": snap}
func tip(e: int) -> Vector3: return tips[e].global_position
func pose(d: Dictionary) -> void:
	for i in COUNT: goal[i] = REST[i]
	for k in d: goal[k] = d[k]

## side: speed across the hill, -1..1    bump: how hard the ground pushes back (m/s2), + in dips, - over crests
func animate(dt: float, st: String, steer: float, hard: bool, fall: float, beat: float, side := 0.0, bump := 0.0) -> void:
	clock += dt; var pump := maxf(0.0, 1.0 - fposmod(beat, 1.0) * 3.0); var freq := 5.6; var damp := 0.44; var riding := st == "ride"; var n := maxi(1, int(ceil(dt / 0.006))); var h := dt / n
	# the turn builds up and lets go like weight moving across, however the keys are tapped
	keys = lerpf(keys, steer, 1.0 - exp(-(30.0 if steer != 0.0 else 5.0) * dt))   # grabs at once, lets go gently: tapping holds one steady turn
	pressed = lerpf(pressed, 1.0 if hard and steer != 0.0 else 0.0, 1.0 - exp(-(30.0 if hard and steer != 0.0 else 6.0) * dt))
	var want := 0.0
	if riding: want = clampf(side * 0.58 + keys * lerpf(0.32, 0.50, pressed), -1.12, 1.12); want += sin(beat * PI * 0.5) * 0.30 * (1.0 - minf(1.0, absf(want) * 2.2))   # going straight: short swings from edge to edge, deepest on the snares
	elif st in ["air", "glide", "dive"]: want = clampf(side * 0.35 + keys * 0.65, -1.0, 1.0)
	for q in n: turn_v += (1300.0 * (want - turn) - 50.0 * turn_v) * h; turn += turn_v * h
	var c := turn; var bite := clampf(turn + turn_v * 0.030, -1.2, 1.2) if riding else turn   # the skis go first, the body follows
	var m := absf(c); var deep := clampf((m - 0.55) * 2.0, 0.0, 1.0)
	match st:
		"ride":
			var rise := clampf(absf(turn_v) * 0.011, 0.0, 0.14) * (1.0 - minf(1.0, m * 1.6))   # tall between two turns, low inside them
			pose({LEAN: -c * (0.86 + 0.10 * deep), BENDX: -c * (0.02 + 0.20 * deep), HIP: c * 0.10, EDGE: -bite * 1.0, SKIYAW: -bite * (0.24 + 0.36 * deep), SPREAD: 0.20 + 0.07 * m, BENDZ: -0.26 - 0.10 * m, PITCH: -0.12, FLEX: 0.03 + 0.10 * m,
				SQUASH: 1.0 + rise - 0.24 * m - pump * 0.045 - clampf(bump * 0.0036, -0.17, 0.24), LIFT: -clampf(bump * 0.0006, -0.05, 0.0)})
		"air":   # push off long, fold up at the top, reach down for the snow
			var up := clampf(-fall * 0.08, -1.0, 1.0); var top := 1.0 - clampf(absf(fall) / 11.0, 0.0, 1.0)
			pose({BENDX: -c * 0.20, BENDZ: -0.12 + up * 0.14 - 0.16 * top, LEAN: -c * 0.62, SKIPITCH: 0.10 + up * 0.26 + 0.10 * top, SPREAD: 0.21 - 0.04 * top, WEDGE: 0.04, SPLIT: c * 0.20 + 0.10 * top, SQUASH: 1.03 + clampf(absf(fall) * 0.009, 0.0, 0.19) - 0.20 * top, LIFT: 0.045 - 0.05 * top, FLEX: -0.05})
		"grind": pose({BENDX: sin(clock * 5.3) * 0.10, BENDZ: -0.20 + sin(clock * 7.9) * 0.05, LEAN: sin(clock * 6.1) * 0.05, PITCH: 0.10, SPREAD: 0.24, SPLIT: sin(clock * 9.0) * 0.05, SQUASH: 0.84 - pump * 0.05, FLEX: -0.05 + sin(clock * 40.0) * 0.012})      # low, arms-out kind of balance, chattering
		"glide": pose({BENDX: -c * 0.2, BENDZ: 0.42, LEAN: -c * 0.45, PITCH: 0.42, SKIPITCH: 0.50, SPREAD: 0.24, WEDGE: 0.20, SPLIT: sin(clock * 11.0) * 0.05, SQUASH: 1.06, FLEX: -0.06, LIFT: 0.05})
		"dive": pose({BENDX: -c * 0.2, BENDZ: -0.30, PITCH: -0.95, LEAN: -c * 0.55, SKIPITCH: -0.18, SPREAD: 0.09, SQUASH: 1.24})
		"slam", "slamside": freq = 10.0; pose({BENDX: -steer * 0.3, BENDZ: 0.0, LEAN: -steer * (0.95 if st == "slamside" else 0.0), PITCH: -0.25, SKIPITCH: -0.06, SPREAD: 0.17, SQUASH: 1.42})
		"title": pose({BENDX: sin(clock * 0.9) * 0.035, BENDZ: -0.05 + sin(clock * 1.3) * 0.015, SPREAD: 0.22, SQUASH: 1.0 + sin(clock * 2.1) * 0.010, PITCH: 0.0})
		"win": pose({BENDZ: 0.03, PITCH: 0.0, SPREAD: 0.23, SKIYAW: 0.0, SQUASH: 1.0 + sin(clock * 2.1) * 0.012})
		"dead": pose({BENDX: sin(clock * 14.0) * 0.16, BENDZ: 0.22, SPREAD: 0.36, WEDGE: 0.7, SPLIT: 0.8, SKIYAW: 0.4, SQUASH: 0.96})
	for i in COUNT:
		var f := 8.5 if i == FLEX else (15.0 if riding and i in FIRM else freq); var d := 0.17 if i == FLEX else (0.85 if riding and i in FIRM else damp); var w0 := TAU * f
		for q in n: v[i] += (w0 * w0 * (goal[i] - p[i]) - 2.0 * d * w0 * v[i]) * h; p[i] += v[i] * h
	# inertia: whatever the feet do, the head finds out a little later
	var at := global_position
	if was_p != Vector3.INF and dt > 0.0 and at.distance_to(was_p) < 6.0:
		var vel := (at - was_p) / dt; var dv := (vel - was_v).limit_length(14.0); was_v = vel; sway_v -= Vector2(dv.x * 0.34, clampf(dv.z, -4.0, 4.0) * 0.20); curl_v += Vector2(dv.x * 0.30, dv.y * 0.22)
		if not riding: v[SQUASH] -= clampf(dv.y, -4.0, 4.0) * 0.10
	else: was_v = Vector3.ZERO
	was_p = at; ripple_t += dt
	if not trick.is_empty(): curl_v += Vector2(trick.r.z + trick.r.y * 0.6, trick.r.x) * dt * 26.0 * (1.0 - trick.t / trick.d)   # flung outwards by a spin
	for q in n: sway_v += (-sway * 700.0 - sway_v * 9.0) * h; sway += sway_v * h; curl_v += (-curl * 1900.0 - curl_v * 11.0) * h; curl += curl_v * h
	sway = sway.limit_length(0.30); curl = curl.limit_length(0.16)
	if trick.is_empty(): spin = Vector3.ZERO
	else:
		trick.t += dt; var u: float = clampf(trick.t / trick.d, 0.0, 1.0); spin = trick.r * TAU * (1.0 - pow(1.0 - u, 2.6) if trick.snap else u * u * (3.0 - 2.0 * u))
		if u >= 1.0: trick = {}; spin = Vector3.ZERO
	# in the air skis and body tip over together. On snow the skis stay down and roll onto their edges, and only the body leans
	air = move_toward(air, 0.0 if st in ["ride", "title", "win"] else 1.0, dt * (14.0 if riding else 10.0))
	lean.rotation = Vector3(0, 0, p[LEAN] * air); for q in n: slide_v += (900.0 * ((across if st == "grind" else 0.0) - slide) - 34.0 * slide_v) * h; slide += slide_v * h
	flip.basis = Basis(Vector3.UP, spin.y + slide) * Basis(Vector3.RIGHT, spin.x + p[PITCH] * air) * Basis(Vector3.BACK, spin.z)
	body.basis = Basis(Vector3.BACK, p[LEAN] * (1.0 - air)) * Basis(Vector3.RIGHT, p[PITCH] * (1.0 - air)); body.position = Vector3(p[HIP], FLOAT + figure.up + (0.05 if boarding and figure.foot > 0.0 else 0.0) + p[LIFT] + figure.round * (1.0 - body.basis.y.y) + figure.foot * 0.7 * sqrt(maxf(0.0, 1.0 - body.basis.y.y * body.basis.y.y)), 0.0)   # its underside stays that high, however far it leans
	mat.set_shader_parameter("bend", Vector2(p[BENDX], p[BENDZ]) + sway); mat.set_shader_parameter("curl", curl); mat.set_shader_parameter("ripple", Vector2(ripple * exp(-ripple_t * 5.0), ripple_t)); mat.set_shader_parameter("squash", clampf(p[SQUASH], 0.35, 1.7))
	if boarding:
		var edge := p[EDGE] * 0.86; var rough := (0.005 + 0.010 * deep) if riding else 0.0; var ph := clock * 71.0
		var on := Vector3(c * 0.03, absf(sin(edge)) * board.half + rough * absf(sin(ph) + sin(ph * 0.61)), 0.0); var on_b := Basis(Vector3.UP, p[SKIYAW] * 1.3) * Basis(Vector3.RIGHT, rough * 1.4 * sin(ph * 0.83 + 1.0)) * Basis(Vector3.BACK, edge)
		var off_b := Basis(Vector3.UP, p[SKIYAW] - c * 0.45 - p[SPLIT] * 0.9) * Basis(Vector3.RIGHT, p[SKIPITCH]) * Basis(Vector3.BACK, p[EDGE])      # swung round a little in the air
		board.position = on.lerp(Vector3.ZERO, air); board.basis = Basis(on_b.get_rotation_quaternion().slerp(off_b.get_rotation_quaternion(), air)); board.mat.set_shader_parameter("flex", p[FLEX] * 0.8)
	else: for e in 2:
		var sg := -1.0 if e == 0 else 1.0; var out := -sg * c   # + for the ski on the outside of the turn, which carries the weight
		var edge := p[EDGE] * (1.0 if out > 0.0 else 0.82); var rough := (0.006 + 0.012 * deep) if riding else 0.0; var ph := clock * 71.0 + e * 2.1
		var on := Vector3(sg * p[SPREAD] - c * (0.13 if out > 0.0 else 0.10), absf(sin(edge)) * 0.085 + rough * absf(sin(ph) + sin(ph * 0.61)), out * 0.17)
		var on_b := Basis(Vector3.UP, p[SKIYAW]) * Basis(Vector3.RIGHT, rough * 0.9 * sin(ph * 0.83 + 1.0)) * Basis(Vector3.BACK, edge)
		var off := Vector3(sg * p[SPREAD], 0.0, -sg * p[SPLIT] * 0.5); var off_b := Basis(Vector3.UP, p[SKIYAW] + sg * p[WEDGE] * 0.6) * Basis(Vector3.RIGHT, p[SKIPITCH] + sg * p[SPLIT] * 0.5) * Basis(Vector3.BACK, p[EDGE])
		skis[e].position = on.lerp(off, air); skis[e].basis = Basis(on_b.get_rotation_quaternion().slerp(off_b.get_rotation_quaternion(), air)); skis[e].mat.set_shader_parameter("flex", p[FLEX] * (1.0 if out > -0.2 or not riding else 0.5))
	var f: Variant = mat.get_shader_parameter("fill")      # the skis glow as much as the bean does
	if f != null and f != lit: lit = f; for sm in ski_mat: sm.set_shader_parameter("fill", f)
	flash = maxf(0.0, flash - dt * 10.0); mat.set_shader_parameter("flash_amt", flash)
## where the working ski throws snow from
func edge_point() -> Vector3: return board.global_transform * Vector3(-signf(turn) * board.half * 0.9, 0, 0) if boarding else skis[0 if turn > 0.0 else 1].global_position
## which way that edge runs. Two skis throw their snow together, as if they pointed straight ahead
func edge_line() -> Vector3: var d := board.global_basis.z if boarding else Vector3.BACK; d.y = 0.0; return d.normalized()
## the tracks it leaves: x of the left and the right one, and how wide the one track of a board is (0: two skis)
func prints() -> Vector3: return Vector3(board.global_position.x, board.global_position.x, board.half * scale.x) if boarding else Vector3(skis[0].global_position.x, skis[1].global_position.x, 0.0)
