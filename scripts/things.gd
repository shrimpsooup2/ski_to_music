class_name Things
extends Node3D
## Everything on the course that moves, lights up or breaks: slalom gates, rails, rings, ice walls, falling blocks and trees.
## What you see is worked out from the beat and from what the ride says was hit, so starting over needs no cleaning up.

signal fell(kind: String, at: Vector3, away: float)       ## a block or a tree came down, exactly on its beat, this many metres ahead of you
const RED := Color(0.78, 0.05, 0.06); const BLUE := Color(0.03, 0.18, 0.70)
const FALL := 1.5              ## beats a block is in the air
const TOPPLE := 2.0            ## beats a tree takes to go over

var world: World; var track: Track; var live: Array[Dictionary] = []; var was := 0.0
var glow: ShaderMaterial; var mark: StandardMaterial3D; var line: StandardMaterial3D

func build(w: World) -> void:
	world = w; track = w.track; var turn := 0
	glow = w.shader("hoop"); line = w._std(Color(1.0, 0.36, 0.05), 0.4); line.emission_enabled = true; line.emission = line.albedo_color; line.emission_energy_multiplier = 0.8
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.55, 0.80, 0.86, 1.0]); g.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0)])
	var tx := GradientTexture2D.new(); tx.gradient = g; tx.fill = GradientTexture2D.FILL_RADIAL; tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(0.5, 0.0); tx.width = 128; tx.height = 128
	mark = StandardMaterial3D.new(); mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mark.albedo_texture = tx; mark.albedo_color = Color(0.03, 0.06, 0.20)
	for o in track.obstacles:
		var n: Node3D = null; var more := {}
		match o.t:
			"flags": n = _flags(o, RED if turn % 2 == 0 else BLUE, more); turn += 1
			"rail": n = _rail(o)
			"hoop": n = _hoop(o, more)
			"ice": n = _ice(o)
			"drop": n = _drop(o, more)
			"timber": n = _timber(o, more)
		if n: add_child(n); more.o = o; more.n = n; more.k = 9.0; n.visible = false; live.append(more)

func _at(s: float, x: float, up := 0.0) -> Vector3: return world.pos(s, x, up)
func _flags(o: Dictionary, c: Color, more: Dictionary) -> Node3D:   # two panels you ride between, like a giant slalom
	var n := Node3D.new(); var m := world._std(c, 0.55); m.emission_enabled = true; m.emission = c; more.m = m; more.flaps = []
	for e: float in [-1.0, 1.0]:
		var p := Node3D.new(); p.position = _at(o.s, o.x + e * (o.r + 0.45)); n.add_child(p); more.flaps.append(p); var q := BoxMesh.new(); q.size = Vector3(0.80, 0.56, 0.02); world._part(p, q, m, Vector3(0, 1.45, 0))
		for f in [-0.40, 0.40]: world._part(p, world._cyl(0.020, 0.017, 1.95, 8), m, Vector3(f, 0.85, 0))
	return n
func _rail(o: Dictionary) -> Node3D:   # a square steel tube with a painted top, on legs that go down as far as they have to
	var n := Node3D.new(); n.position = Vector3(track.rail_x(o, o.s), track.rail_y(o, o.s), -o.s)
	for layer in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var w := 0.19 if layer == 0 else 0.075; var hi := -0.012 if layer == 0 else 0.0; var lo := -0.17 if layer == 0 else -0.03
		var ring := [[Vector2(-w, lo), Vector2(-1, 0)], [Vector2(-w, hi), Vector2(-1, 0)], [Vector2(-w, hi), Vector2(0, 1)], [Vector2(w, hi), Vector2(0, 1)], [Vector2(w, hi), Vector2(1, 0)], [Vector2(w, lo), Vector2(1, 0)], [Vector2(w, lo), Vector2(0, -1)], [Vector2(-w, lo), Vector2(0, -1)]]; var rn := int((o.s1 - o.s) / 0.8) + 2
		for r in rn:
			var s := lerpf(o.s, o.s1, r / float(rn - 1)); var end := clampf(minf(s - o.s, o.s1 - s) / 1.6, 0.0, 1.0); var dip := 0.0 if o.low and s < o.s1 - 1.6 else 0.45 * pow(1.0 - end, 2.0)      # the ends bend down, nothing to run into
			for q in ring: st.set_normal(Vector3(q[1].x, q[1].y, 0)); st.set_uv(Vector2(0, s)); st.add_vertex(Vector3(track.rail_x(o, s) + q[0].x, track.rail_y(o, s) - dip + q[0].y, -s) - n.position)
		for r in rn - 1: for q in [0, 2, 4, 6]:
			var i := r * 8 + int(q)
			for k in [i, i + 1, i + 8, i + 1, i + 9, i + 8]: st.add_index(k)
		var mi := world._part(n, st.commit(), world.mats.steel if layer == 0 else line); mi.custom_aabb = AABB()
	var s: float = o.s + (5.0 if o.low else 2.0)
	while s < o.s1 - 1.0:
		var deep := lerpf(44.0, 160.0, track.weight(Track.RIDGE, s)) if track.in_gap(s) else 1.4; world._part(n, world._cyl(0.10 + deep * 0.0012, 0.07, deep, 8), world.mats.steel, Vector3(track.rail_x(o, s), track.rail_y(o, s) - 0.15 - deep * 0.5, -s) - n.position); s += 7.0
	return n
func _hoop(o: Dictionary, more: Dictionary) -> Node3D:
	var n := Node3D.new(); n.position = _at(o.s, o.x, o.up + 0.9); var t := TorusMesh.new(); t.inner_radius = o.r + 0.05; t.outer_radius = o.r + 0.40; t.rings = 56; t.ring_segments = 10
	var m: ShaderMaterial = glow.duplicate(); more.m = m; world._part(n, t, m, Vector3.ZERO, Vector3.ONE, Vector3(PI * 0.5, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
func _lumps(n: Node3D, k: int, xf: Array, lit := 0.9, top := 0.7) -> void:   # blocks of glacier ice, with a little snow on top
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = IceCave._block(k); mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i]); mm.set_instance_color(i, Color(lit * (0.85 + 0.3 * randf()), 0.10, top))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = world.mats.ice; n.add_child(mi)
func _ice(o: Dictionary) -> Node3D:   # slabs shoulder to shoulder from one side to the other
	var n := Node3D.new(); n.position = _at(o.s, track.center(o.s)); var r := RandomNumberGenerator.new(); r.seed = int(o.b * 7.0); var w := track.half(o.s) + 1.2; var xf := [[], []]; var x := -w
	while x < w:
		var wd := r.randf_range(0.75, 1.15); var h := r.randf_range(2.6, 3.9)
		xf[r.randi() % 2].append(Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.12, 0.12), r.randf() * TAU, r.randf_range(-0.14, 0.14))) * Basis.from_scale(Vector3(wd * 1.35, h, wd * 1.35)), Vector3(x + wd * 0.5, h * 0.36, r.randf_range(-0.35, 0.35))))
		if r.randf() < 0.7: xf[r.randi() % 2].append(Transform3D(Basis.from_euler(Vector3(r.randf() * 6.0, r.randf() * 6.0, 0)).scaled(Vector3.ONE * r.randf_range(0.5, 0.9)), Vector3(x + r.randf_range(-0.3, 0.6), 0.2, r.randf_range(0.6, 1.1))))
		x += wd
	for i in 2: _lumps(n, i, xf[i], 0.55, 0.45)
	return n
func _drop(o: Dictionary, more: Dictionary) -> Node3D:   # a block, and the dark spot where it is going to land
	var n := Node3D.new(); n.position = _at(o.s, o.x); var b := Node3D.new(); n.add_child(b); more.body = b; more.land = o.b - o.lead; more.high = lerpf(34.0, 15.0, track.weight(Track.CAVE, o.s)); var r := RandomNumberGenerator.new(); r.seed = int(o.b * 5.0)
	if track.weight(Track.CAVE, o.s) < 0.5:      # out in the open it is the mountain itself that comes down: dark rock, easy to see on snow
		for q in [[Vector3(0, 0.75, 0), 1.9], [Vector3(1.1, 0.1, 0.5), 0.8], [Vector3(-1.0, 0.0, 0.7), 0.6]]: world._part(b, world.rock_mesh(r.randi() % 3), world.mats.rock, q[0], Vector3(1.0, 1.15, 1.0) * q[1], Vector3(r.randf() * 0.8, r.randf() * 6.0, r.randf() * 0.8))
	else: _lumps(b, o.i % 2, [Transform3D(Basis.from_euler(Vector3(r.randf() * 6.0, r.randf() * 6.0, r.randf() * 6.0)).scaled(Vector3(2.1, 2.3, 2.1)), Vector3(0, 0.75, 0)), Transform3D(Basis.from_euler(Vector3(1.0, r.randf() * 6.0, 0)).scaled(Vector3.ONE * 1.1), Vector3(0.9, 0.2, 0.7)), Transform3D(Basis.from_euler(Vector3(2.0, r.randf() * 6.0, 0)).scaled(Vector3.ONE * 0.8), Vector3(-1.0, 0.1, 0.5))])
	var d := PlaneMesh.new(); d.size = Vector2(5.4, 5.4); more.mark = world._part(n, d, mark, Vector3(0, 0.10, 0), Vector3.ONE, Vector3(atan(track.grade(o.s)), 0, 0)); more.mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
func _timber(o: Dictionary, more: Dictionary) -> Node3D:   # a thin old spruce beside the piste. It goes over the way you are not expecting only the first time
	var n := Node3D.new(); var w := track.half(o.s); n.position = _at(o.s, track.center(o.s) + o.side * (w + 1.3), 0.38); var b := Node3D.new(); n.add_child(b); more.body = b; more.land = o.b - o.lead; var L := w * 2.0 + 5.0
	var t := world._part(b, world.conifer(int(o.b) % 5 + 20, 30, 6), world.mats.tree); t.scale = Vector3(3.4, L * 1.12, 3.4); world._part(b, world._cyl(0.40, 0.16, L, 10), world.mats.wood, Vector3(0, L * 0.5 - 0.4, 0)); world._part(b, world._cyl(0.34, 0.12, L * 0.96, 8), world.mats.snow, Vector3(o.side * 0.13, L * 0.5 - 0.4, 0)); return n

## which: the number the event carries. what: how to answer, "good" lights up and shakes, "gone" flies apart
func touch(which: int) -> void: for q in live: if q.o.i == which: q.k = 0.0

func tick(dt: float, beat: float, s: float, pulse: float, playing: bool) -> void:
	line.emission_energy_multiplier = 0.7 + pulse * 1.6 + 1.2 * float(world.sky_now.get("night", 0.0)); var step := beat > was and beat - was < 1.0
	for q in live:
		var o: Dictionary = q.o; var n: Node3D = q.n; n.visible = o.s < s + 260.0 and o.s1 > s - 12.0; q.k += dt; var k: float = q.k
		if not n.visible: continue
		match o.t:
			"flags":
				q.m.emission_energy_multiplier = 0.25 + 0.9 * float(world.sky_now.get("night", 0.0)) + 3.0 * exp(-k * 4.0)
				for p: Node3D in q.flaps: p.rotation.x = -sin(k * 22.0) * exp(-k * 4.5) * 0.55
			"hoop":
				var got: float = clampf(k * 4.0, 0.0, 1.0) if o.hit else 0.0; n.scale = Vector3.ONE * (1.0 + pulse * 0.035 + got * 0.9); n.rotation.z = beat * 0.4; q.m.set_shader_parameter("gone", got); q.m.set_shader_parameter("power", 1.0 + got); n.visible = got < 1.0
			"ice": n.visible = not o.hit
			"drop":
				var u: float = (beat - (q.land - FALL)) / FALL; var after: float = maxf(0.0, beat - q.land) * track.spb; q.body.visible = u > 0.0
				q.body.position.y = q.high * (1.0 - u * u) if u < 1.0 else -0.10 + 0.35 * absf(sin(after * 13.0)) * exp(-after * 9.0); q.body.rotation = Vector3(0.9, 0.5, 0.7) * (1.0 - minf(u, 1.0)) * 1.6
				var near := clampf((beat - (q.land - 3.0)) / 3.0, 0.0, 1.0); q.mark.visible = near > 0.0; q.mark.scale = Vector3.ONE * lerpf(1.7, 0.85, near * near); q.mark.transparency = 1.0 - near * (1.0 if u < 1.0 else 0.55)
			"timber":
				var u: float = clampf((beat - (q.land - TOPPLE)) / TOPPLE, 0.0, 1.0); var after: float = maxf(0.0, beat - q.land) * track.spb; var a := 0.02 * sin(beat * 9.0) * smoothstep(0.0, 0.2, u) * (1.0 - u) + pow(u, 2.6) * PI * 0.5
				if u >= 1.0: a = PI * 0.5 - 0.06 * absf(sin(after * 14.0)) * exp(-after * 8.0)
				var full := lerpf(2.1, 1.0, smoothstep(0.55, 1.0, u)); q.body.rotation.z = a * o.side; q.body.scale = Vector3(full, 1.0, full)      # a full tree while it stands, its branches crushed flat once it lies
		if q.has("land") and playing and step and was < q.land and beat >= q.land: fell.emit(o.t, Vector3(o.x if o.t == "drop" else track.center(o.s), n.position.y, -o.s), o.s - s)
	was = beat
