class_name Snow
extends Node3D
## All the snow that moves: what a carving ski throws, the splash of a landing, clumps that bounce and roll, powder that hangs, and the grooves left behind.
## In the air everything follows the same rule: gravity, drag against the wind, and the finer the snow the harder the air holds it.
const PUFFS := 1500; const CLUMPS := 150; const KEEP := 90

var track: Track; var noise: Texture2D; var wind := Vector3.ZERO; var now := 0.0
var puffs := MultiMesh.new(); var puff_m := ShaderMaterial.new(); var next := 0; var last := []; var due := 0.0
var lumps: Array[Dictionary] = []; var lump_n := MultiMeshInstance3D.new(); var owed := 0.0
var groove := ArrayMesh.new(); var groove_m := ShaderMaterial.new(); var pts: Array = []; var dent := 0.0

func setup(t: Track, n: Texture2D) -> void:
	track = t; noise = n
	puff_m.shader = preload("res://shaders/snow_puff.gdshader"); puff_m.set_shader_parameter("puff", preload("res://assets/tex/spatter.png"))
	var quad := QuadMesh.new(); quad.size = Vector2.ONE; puffs.transform_format = MultiMesh.TRANSFORM_3D; puffs.use_custom_data = true; puffs.mesh = quad; puffs.instance_count = PUFFS
	var pn := MultiMeshInstance3D.new(); pn.multimesh = puffs; pn.material_override = puff_m; pn.custom_aabb = AABB(Vector3.ONE * -9000, Vector3.ONE * 18000); pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(pn)
	groove_m.shader = preload("res://shaders/snow_track.gdshader"); groove_m.set_shader_parameter("noise", noise); var gi := MeshInstance3D.new(); gi.mesh = groove; gi.material_override = groove_m; gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi.extra_cull_margin = 400.0; add_child(gi)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = load("res://assets/models/moon_rock_02.obj"); mm.instance_count = CLUMPS; mm.visible_instance_count = 0; lump_n.multimesh = mm; lump_n.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.92, 0.95, 1.0); sm.roughness = 0.75; sm.backlight_enabled = true; sm.backlight = Color(0.25, 0.30, 0.38); lump_n.material_override = sm; lump_n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(lump_n)
func clear() -> void:
	last = []; lumps.clear(); pts.clear(); groove.clear_surfaces(); lump_n.multimesh.visible_instance_count = 0; dent = 0.0; due = 0.0; now = 10.0
	for i in PUFFS: puffs.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.ZERO)); puffs.set_instance_custom_data(i, Color(0, 1, 0.1, 0))
func tint(lit: Color, shade: Color, sun: Vector3, sunlit: float) -> void: puff_m.set_shader_parameter("lit", lit * lerpf(1.45, 1.95, sunlit)); puff_m.set_shader_parameter("shade", shade.lerp(lit * lerpf(1.0, 1.45, sunlit), lerpf(0.25, 0.52, sunlit))); puff_m.set_shader_parameter("sun", sun); puff_m.set_shader_parameter("sunlit", sunlit)

# ------------------------------------------------------------------ thrown snow
## One burst: from, throw (m/s), along (what it keeps of our speed), size in metres, grain 1 = heavy lumps .. 0 = powder. Written once, flown by the shader.
func puff(from: Vector3, throw_: Vector3, along: Vector3, size: float, grain: float, life: float, amount := 1.0, ago := 0.0) -> void:
	puffs.set_instance_transform(next, Transform3D(Basis(throw_, along, Vector3(now - ago, size, randf())), from)); puffs.set_instance_custom_data(next, Color(grain, lerpf(5.2, 1.7, grain) * randf_range(0.8, 1.2), life, amount)); next = (next + 1) % PUFFS
## at: where the edge cuts, side: -1/+1 the way it flies, load: 0..1 how hard the ski is pressed, vel: how fast we go
func carve(dt: float, at: Vector3, side: float, load_: float, vel: Vector3) -> void:
	var was := last; last = [at, side, load_]; if was.is_empty() or dt <= 0.0 or at.distance_to(was[0]) > 6.0: return
	due += dt * (26.0 + 900.0 * pow(load_, 0.8)) * (1.0 if load_ > 0.0 else 0.0)
	while due >= 1.0:
		due -= 1.0; var u := randf(); var l := lerpf(was[2], load_, u); var f := pow(randf(), 0.75); var grain := 1.0 if randf() < 0.72 else 0.0; var from := (was[0] as Vector3).lerp(at, u) + Vector3(side * 0.06, 0.03, randf_range(-0.55, 0.85))
		var reach := lerpf(0.25, 1.0, f) * randf_range(0.85, 1.15); var o := Vector3(side * lerpf(2.5, 15.0, l) * reach, lerpf(2.4, 14.5, l) * reach * randf_range(0.45, 1.25), 0.0)      # low and flat near the ski, high at the far end
		if grain > 0.5: puff(from, o, vel * randf_range(0.80, 0.90), randf_range(0.20, 0.55) * lerpf(0.6, 1.25, l), 1.0, randf_range(0.30, 0.60), lerpf(0.6, 1.0, l), dt * (1.0 - u))
		else: puff(from, o * Vector3(1.5, 1.2, 1), vel * randf_range(0.76, 0.86), randf_range(0.30, 0.62) * lerpf(0.6, 1.4, l), 0.0, randf_range(0.45, 0.90), lerpf(0.55, 1.0, l), dt * (1.0 - u))
	owed += dt * maxf(0.0, load_ - 0.35) * 70.0
	while owed >= 1.0: owed -= 1.0; _lump(at + Vector3(side * 0.1, 0.05, randf() * 0.8), Vector3(side * randf_range(2.0, 9.0) * load_, randf_range(1.5, 6.5) * load_, 0) + vel * randf_range(0.72, 0.94), pow(randf(), 2.0) * 0.040 + 0.012)
## a landing: snow thrown out and up in a ring, and a low roll of powder along the ground
func splash(at: Vector3, vel: Vector3, power: float) -> void:
	var r := lerpf(0.25, 0.65, power)
	for i in int(lerpf(16, 330, power)):
		var a := randf() * TAU; var d := Vector3(cos(a), 0, sin(a) * 0.7); var f := pow(randf(), 0.7); var kind := randf()
		if kind < 0.50: puff(at + d * r * randf(), (d * lerpf(5.0, 14.0, power) * lerpf(0.3, 1.0, f) + Vector3(0, lerpf(3.0, 12.0, power) * lerpf(0.35, 1.0, randf()), 0)), vel * randf_range(0.86, 0.95), randf_range(0.20, 0.50) * lerpf(0.7, 1.35, power), 1.0, randf_range(0.35, 0.70))
		elif kind < 0.72: puff(at + d * r * randf(), (d * lerpf(5.0, 13.0, power) * f + Vector3(0, lerpf(4.0, 17.0, power) * f, 0)), vel * randf_range(0.84, 0.92), randf_range(0.30, 0.60) * lerpf(0.7, 1.4, power), 0.0, randf_range(0.5, 0.95), 1.0)
		else: puff(at + d * r, d * lerpf(9.0, 26.0, power) * randf_range(0.6, 1.0) + Vector3(0, randf_range(0.5, 2.5), 0), vel * randf_range(0.84, 0.92), randf_range(0.30, 0.55) * lerpf(0.7, 1.5, power), 0.0, randf_range(0.5, 1.0), 0.95)
	for i in int(lerpf(4, 34, power)): var a := randf() * TAU; var o := randf_range(0.3, 1.0); _lump(at + Vector3(cos(a), 0.1, sin(a)) * r, Vector3(cos(a) * (4.0 + o * 9.0), randf_range(3.0, 10.0), sin(a) * o * 6.0) * lerpf(0.5, 1.0, power) + vel * randf_range(0.78, 0.96), pow(randf(), 2.6) * lerpf(0.035, 0.060, power) + 0.012)
	dent = maxf(dent, power)
func _lump(at: Vector3, v: Vector3, size: float) -> void:
	if lumps.size() >= CLUMPS: lumps.pop_front()
	lumps.append({"p": at, "v": v, "s": size, "t": 0.0, "r": Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), "a": randf() * TAU, "w": randf_range(8, 24)})

func tick(dt: float) -> void:
	if dt <= 0.0: return
	now += dt; puff_m.set_shader_parameter("now", now); puff_m.set_shader_parameter("wind", wind)
	# clumps fly, hit the slope, bounce, roll and break up
	var mm := lump_n.multimesh; lumps = lumps.filter(func(b): return b.t < 1.4 and b.s > 0.008); var k := 0
	for b in lumps:
		b.t += dt; b.v.y -= 22.0 * dt; b.p += b.v * dt; b.a += b.w * dt; var s: float = -b.p.z
		if b.v.y < 0.0 or b.t > 0.2:
			var y := track.surface(s, b.p.x)
			if b.p.y < y and b.p.y > y - 1.5 and not track.in_gap(s):
				var slope: float = track.grade(s) * -b.v.z; b.p.y = y; var hit: float = slope - b.v.y
				if hit > 3.0: b.s *= 0.86; b.v = Vector3(b.v.x * 0.72, slope + hit * 0.34, b.v.z * 0.88)
				else: b.v = Vector3(b.v.x * exp(-3.0 * dt), slope, b.v.z * exp(-1.8 * dt))
		mm.set_instance_transform(k, Transform3D(Basis(b.r, b.a).scaled(Vector3.ONE * b.s * (1.0 - smoothstep(1.0, 1.4, b.t))), b.p)); k += 1
	mm.visible_instance_count = k

# ------------------------------------------------------------------ grooves
## x0, x1: where the two skis are, turn: -1..1, on: touching. Each stretch of groove is worked out once and then stays as it was pressed.
func press(s: float, x0: float, x1: float, turn: float, on: bool) -> void:
	if not pts.is_empty() and s < pts[-1].s: pts.clear()
	var here := _cut(s, x0, x1, turn, on)
	if pts.is_empty() or s - pts[-1].s > 0.45: pts.append(here); dent = 0.0 if on else dent
	if pts.size() > KEEP: pts.pop_front()
	groove.clear_surfaces(); if pts.size() < 2: return
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var co := PackedColorArray(); var ix := PackedInt32Array(); var L := pts.size()
	for i in L + 1:
		var b: Dictionary = pts[i] if i < L else here; vs.append_array(b.v); ns.append_array(b.n); co.append_array(b.c)
		if i > 0 and b.on and pts[i - 1].on:
			for e in 2: for j in 5: var q := i * 12 + e * 6 + j; ix.append_array(PackedInt32Array([q - 12, q, q - 11, q - 11, q, q + 1]))
	if ix.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_COLOR] = co; arr[Mesh.ARRAY_INDEX] = ix; groove.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
func _cut(s: float, x0: float, x1: float, turn: float, on: bool) -> Dictionary:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var m := clampf(absf(turn), 0.0, 1.0); var skid := clampf((m - 0.6) * 2.0, 0.0, 1.0); var mid := (x0 + x1) * 0.5
	var y0 := track.surface(s, mid - 0.6); var y1 := track.surface(s, mid + 0.6); var tilt := (y1 - y0) / 1.2; var ym := (y0 + y1) * 0.5; var j := 0.85 + 0.16 * sin(s * 0.9) + 0.10 * sin(s * 2.1 + 1.0)
	for e in 2:
		var x := x0 if e == 0 else x1; var outer := (e == 0) == (turn > 0.0); var load_ := m * (1.0 if outer else 0.5); var w := 0.075 + 0.06 * skid + dent * 0.16
		var hl := (0.028 + 0.10 * load_ * (1.0 if turn > 0.0 else 0.15) + dent * 0.10) * j; var hr := (0.028 + 0.10 * load_ * (1.0 if turn < 0.0 else 0.15) + dent * 0.10) * j   # the snow is pushed to the outside
		var bl := 0.07 + hl * 2.2; var br := 0.07 + hr * 2.2; var deep := 0.55 + 0.40 * load_
		var px := [-w - bl, -w - bl * 0.30, -w * 0.55, w * 0.55, w + br * 0.30, w + br]; var ph := [0.0, hl, 0.0, 0.0, hr, 0.0]; var cr := [0.0, 0.0, deep, deep, 0.0, 0.0]; var ca := [0.0, 1.0, 1.0, 1.0, 1.0, 0.0]
		for q in 6:
			v.append(Vector3(x + px[q], ym + (x + px[q] - mid) * tilt + ph[q] + 0.025, -s)); c.append(Color(cr[q], clampf(hl + hr, 0.0, 0.16) * 5.0 * (1.0 - cr[q]), 0, ca[q]))
			var a := maxi(0, q - 1); var b := mini(5, q + 1); n.append(Vector3(-(ph[b] - ph[a]) / maxf(0.02, px[b] - px[a]) * 1.5 - tilt, 1.0, 0.0).normalized())
	return {"s": s, "on": on, "v": v, "n": n, "c": c}
