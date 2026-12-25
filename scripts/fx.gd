class_name Fx
extends Node3D
## Impact effects in the scene itself: shock rings, blades of light, afterimages, ribbons, snow plumes and debris.
## No outlines, no words. White-hot cores, one accent colour per section of the song, two or three frames of shock, then gone.

var accent := Color(0.1, 0.5, 1.0); var skier: Skier; var cam: Camera3D
var live: Array[Dictionary] = []; var noise: Texture2D = preload("res://assets/tex/noise.png")
var quad := QuadMesh.new(); var disc := PlaneMesh.new(); var arc_mesh: ArrayMesh
var aura := MeshInstance3D.new(); var aura_mat: ShaderMaterial; var aura_p := 0.0
var plume: GPUParticles3D; var dust: GPUParticles3D; var chunks := MultiMeshInstance3D.new(); var bits: Array[Dictionary] = []
var ribbon := ImmediateMesh.new(); var trails := [[], []]; var ribbon_on := 0.0

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/fx_%s.gdshader" % n); m.set_shader_parameter("noise", noise); m.set_shader_parameter("accent", accent); m.set_shader_parameter("seed", randf()); return m
func _add(mesh: Mesh, mat: ShaderMaterial, xf: Transform3D, life: float, stick: float, delay := 0.0) -> Dictionary:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = mat; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); i.global_transform = xf; i.visible = delay <= 0.0
	var e := {"n": i, "m": mat, "t": 0.0, "life": life, "stick": stick, "delay": delay}; live.append(e); return e

func setup(s: Skier, c: Camera3D) -> void:
	skier = s; cam = c; disc.size = Vector2(2, 2); quad.size = Vector2.ONE
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const N := 56   # 330 degrees of blade in the YZ plane
	for i in N + 1:
		var u := i / float(N); var a := u * TAU * 0.92
		for k in 2: st.set_uv(Vector2(u, k)); st.add_vertex(Vector3(0, cos(a), -sin(a)) * lerpf(0.52, 1.0, k))
	for i in N: for k in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
	arc_mesh = st.commit()
	var cone := CylinderMesh.new(); cone.top_radius = 0.12; cone.bottom_radius = 1.15; cone.height = 4.4; cone.cap_top = false; cone.cap_bottom = false; cone.radial_segments = 28
	aura.mesh = cone; aura_mat = _mat("aura"); aura.material_override = aura_mat; aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; aura.visible = false; add_child(aura)
	plume = _smoke(46, 0.62, 1.5); plume.one_shot = true; plume.explosiveness = 0.96; plume.emitting = false; plume.local_coords = true
	var pp: ParticleProcessMaterial = plume.process_material; pp.direction = Vector3(0, 0.35, 0); pp.spread = 88.0; pp.flatness = 0.55; pp.initial_velocity_min = 4.0; pp.initial_velocity_max = 13.0; pp.damping_min = 10.0; pp.damping_max = 20.0; pp.gravity = Vector3(0, 1.5, 0)
	dust = _smoke(70, 0.42, 0.62); var dp: ParticleProcessMaterial = dust.process_material; dp.direction = Vector3(0, 0.6, 1); dp.spread = 24.0; dp.initial_velocity_min = 4.0; dp.initial_velocity_max = 10.0; dp.gravity = Vector3(0, -7, 0)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var ice: Mesh = load("res://assets/models/moon_rock_02.obj"); mm.mesh = ice; mm.instance_count = 54; mm.visible_instance_count = 0; chunks.multimesh = mm; chunks.custom_aabb = AABB(Vector3(-5000, -5000, -5000), Vector3(10000, 10000, 10000))
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.90, 0.94, 1.0); sm.roughness = 0.7; chunks.material_override = sm; add_child(chunks)
	var ri := MeshInstance3D.new(); ri.mesh = ribbon; var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; rm.vertex_color_use_as_albedo = true; rm.cull_mode = BaseMaterial3D.CULL_DISABLED; rm.disable_fog = true; ri.material_override = rm; ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ri.extra_cull_margin = 200.0; add_child(ri)

func _smoke(n: int, life: float, sz: float) -> GPUParticles3D:
	var g := GPUParticles3D.new(); g.amount = n; g.lifetime = life; g.fixed_fps = 0; g.interpolate = false; g.local_coords = false; g.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80)); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := ParticleProcessMaterial.new(); q.scale_min = 0.55; q.scale_max = 1.25; q.angular_velocity_min = -90.0; q.angular_velocity_max = 90.0; var c := Curve.new(); c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(0.18, 0.85)); c.add_point(Vector2(1, 1.15)); var ct := CurveTexture.new(); ct.curve = c; q.scale_curve = ct; g.process_material = q
	var m := QuadMesh.new(); m.size = Vector2.ONE * sz; m.material = _mat("smoke"); g.draw_pass_1 = m; add_child(g); return g
func tint(lit: Color, shade: Color) -> void:
	for g in [plume, dust]: var m: ShaderMaterial = g.draw_pass_1.material; m.set_shader_parameter("lit", lit); m.set_shader_parameter("shade", shade)

# ---- vocabulary
func ring(at: Vector3, size: float, life: float, normal := Vector3.UP, wide := 0.30, delay := 0.0, stick := 0.72) -> void:
	var b := Basis(Quaternion(Vector3.UP, normal.normalized())) * Basis(Vector3.UP, randf() * TAU); var m := _mat("ring"); m.set_shader_parameter("wide", wide); _add(disc, m, Transform3D(b.scaled(Vector3.ONE * size), at + normal * 0.10), life, stick, delay)
func arc(axis: Basis, size: float, life: float, delay := 0.0) -> void: _add(arc_mesh, _mat("arc"), Transform3D(axis.scaled(Vector3.ONE * size), skier.global_position + Vector3(0, 1.1, 0)), life, 1.0, delay)
func beam(from: Vector3, to: Vector3, width: float, life: float) -> void:
	var y := from - to; var x := y.cross(cam.global_position - to).normalized(); if y.length() < 0.3: return
	_add(quad, _mat("beam"), Transform3D(Basis(x * width, y, x.cross(y).normalized()), (from + to) * 0.5), life, 0.92)
func ghost(life := 0.22) -> void:
	var m := _mat("ghost"); m.set_shader_parameter("bend", skier.mat.get_shader_parameter("bend")); m.set_shader_parameter("squash", skier.mat.get_shader_parameter("squash")); _add(skier.body.mesh, m, skier.body.global_transform, life, 0.80)
func burst(at: Vector3, k: float) -> void: plume.global_position = at + Vector3(0, 0.15, 0); plume.amount_ratio = clampf(k, 0.1, 1.0); plume.scale = Vector3.ONE * lerpf(0.55, 1.15, k); plume.restart(); plume.emitting = true
func debris(at: Vector3, n: int, power: float) -> void:
	for i in n:
		if bits.size() >= 54: bits.pop_front()
		var a := randf() * TAU; var o := randf_range(0.3, 1.0); bits.append({"p": at + Vector3(cos(a), 0.1, sin(a)) * 0.6, "v": Vector3(cos(a) * o * power * 0.75, randf_range(0.5, 1.25) * power, sin(a) * o * power * 0.6), "r": Vector3(randf(), randf(), randf()).normalized(), "w": randf_range(6, 20), "a": randf() * TAU, "s": pow(randf(), 2.2) * 0.17 + 0.035, "t": 0.0})
func clear() -> void:
	for e in live: e.n.queue_free()
	live.clear(); bits.clear(); trails = [[], []]; ribbon.clear_surfaces(); chunks.multimesh.visible_instance_count = 0

## Everything travels with the skier (mostly), otherwise it is behind the camera before you can see it.
func tick(dt: float, move: Vector3, dive: float, ribbons: bool, vel: Vector3) -> void:
	for e in live:
		if e.delay > 0.0: e.delay -= dt; e.n.visible = e.delay <= 0.0
		else: e.t += dt
		e.n.global_position += move * e.stick; e.m.set_shader_parameter("t", clampf(e.t / e.life, 0.0, 1.0))
	for e in live.filter(func(q): return q.t >= q.life): e.n.queue_free()
	live = live.filter(func(q): return q.t < q.life)
	plume.position += move * 0.80
	var mm := chunks.multimesh; bits = bits.filter(func(b): return b.t < 0.9)
	for i in bits.size():
		var b := bits[i]; b.t += dt; b.v.y -= 30.0 * dt; b.p += b.v * dt + move * 0.80; b.a += b.w * dt; mm.set_instance_transform(i, Transform3D(Basis(b.r, b.a).scaled(Vector3.ONE * b.s * (1.0 - smoothstep(0.6, 0.9, b.t))), b.p))
	mm.visible_instance_count = bits.size()
	aura_p = lerpf(aura_p, dive, 1.0 - exp(-20.0 * dt)); aura.visible = aura_p > 0.03; aura_mat.set_shader_parameter("power", aura_p); aura_mat.set_shader_parameter("accent", accent)
	if aura.visible and vel.length() > 1.0: aura.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, vel.normalized())), skier.global_position + Vector3(0, 0.9, 0) - vel.normalized() * 1.1)
	_ribbons(dt, ribbons, move)

func _ribbons(dt: float, on: bool, move: Vector3) -> void:   # light drawn by the ski tails through a flip
	ribbon_on = move_toward(ribbon_on, 1.0 if on else 0.0, dt * (12.0 if on else 5.0)); ribbon.clear_surfaces()
	var any := false
	for e in 2:
		var T: Array = trails[e]
		for q in T: q[0] += move * 0.62; q[1] += dt
		if ribbon_on > 0.02: T.append([skier.tip(e), 0.0, ribbon_on])
		while T.size() > 0 and (T[0][1] > 0.26 or T.size() > 40): T.pop_front()
		if T.size() > 2: any = true
	if not any: return
	ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 2: for T in trails:
		var w0 := 0.085 if layer == 0 else 0.030; var c := Color(accent.r * 1.4, accent.g * 1.4, accent.b * 1.4) if layer == 0 else Color(2.2, 2.2, 2.2); var prev := []
		for i in T.size():
			var u: float = i / float(maxi(1, T.size() - 1)); var a: Vector3 = T[maxi(0, i - 1)][0]; var b: Vector3 = T[mini(T.size() - 1, i + 1)][0]; var d := b - a
			var s: Vector3 = d.cross(cam.global_position - T[i][0]).normalized() * w0 * sin(minf(u * 1.15, 1.0) * PI * 0.5) * T[i][2]; var col := Color(c.r, c.g, c.b, u * (0.75 if layer == 0 else 1.0) * T[i][2]); var now := [T[i][0] + s, T[i][0] - s, col]
			if i > 0:
				for k in [[prev, 0], [prev, 1], [now, 0], [prev, 1], [now, 1], [now, 0]]: ribbon.surface_set_color(k[0][2]); ribbon.surface_add_vertex(k[0][k[1]])
			prev = now
	ribbon.surface_end()
