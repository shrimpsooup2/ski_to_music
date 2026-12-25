class_name Skier
extends Node3D
## A bean on skis. The shape is as plain as it gets, so all the life is in the motion:
## every channel is a stiff underdamped spring, the body bends and squashes, the skis edge, split and carve.

enum { BENDX, BENDZ, TWIST, LEAN, PITCH, SPREAD, SKIYAW, SKIPITCH, SPLIT, WEDGE, EDGE, SQUASH, LIFT, COUNT }
const REST := [0.0, -0.16, 0.0, 0.0, -0.10, 0.25, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0]

var p := PackedFloat32Array(); var v := PackedFloat32Array(); var goal := PackedFloat32Array()
var lean := Node3D.new(); var flip := Node3D.new(); var rig := Node3D.new(); var body := MeshInstance3D.new(); var skis: Array[Node3D] = []; var tips: Array[Node3D] = []
var mat: ShaderMaterial; var spin := Vector3.ZERO; var trick := {}; var flash := 0.0; var clock := 0.0

func _ready() -> void:
	add_child(lean); lean.add_child(flip); flip.add_child(rig); flip.position.y = 0.56; rig.position.y = -0.56
	var cap := CapsuleMesh.new(); cap.radius = 0.29; cap.height = 0.98; cap.radial_segments = 48; cap.rings = 24
	var st := SurfaceTool.new(); st.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.49, 0)))   # origin at the feet so it bends from there
	mat = ShaderMaterial.new(); mat.shader = preload("res://shaders/bean.gdshader"); body.mesh = st.commit(); body.material_override = mat; body.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 3.5, 3)); body.position.y = 0.07; rig.add_child(body)
	var top := StandardMaterial3D.new(); top.albedo_color = Color(0.055, 0.06, 0.07); top.roughness = 0.32; top.metallic_specular = 0.6
	var mesh := _ski()
	for e in 2:
		var s := Node3D.new(); rig.add_child(s); skis.append(s); var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = top; s.add_child(m)
		var bx := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(0.12, 0.05, 0.40); bx.mesh = b; var bm := StandardMaterial3D.new(); bm.albedo_color = Color(0.72, 0.74, 0.77); bm.roughness = 0.35; bm.metallic = 0.6; bx.material_override = bm; bx.position = Vector3(0, 0.055, 0); s.add_child(bx)
		var t := Node3D.new(); t.position = Vector3(0, 0.05, 1.0); s.add_child(t); tips.append(t)
	p.resize(COUNT); v.resize(COUNT); goal.resize(COUNT)
	for i in COUNT: p[i] = REST[i]; goal[i] = REST[i]

func _ski() -> ArrayMesh:   # shaped ski: wide shovel, narrow waist, turned-up tip
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1); const N := 20; var pts := []
	for i in N + 1:
		var u := i / float(N); var z := lerpf(1.05, -1.30, u); var w := 0.082 + 0.026 * pow(absf(u - 0.42) * 2.0, 2.0); w *= sqrt(clampf((1.0 - u) * 9.0, 0.02, 1.0)) * sqrt(clampf(u * 22.0, 0.3, 1.0))
		var y := 0.018 + 0.17 * pow(clampf((u - 0.84) / 0.16, 0.0, 1.0), 1.7) + 0.03 * pow(clampf((0.05 - u) / 0.05, 0.0, 1.0), 2.0); pts.append([Vector3(-w, y + 0.016, z), Vector3(w, y + 0.016, z), Vector3(w, y, z), Vector3(-w, y, z)])
	for i in N: for k in 4:
		var a: Vector3 = pts[i][k]; var b: Vector3 = pts[i][(k + 1) % 4]; var c: Vector3 = pts[i + 1][k]; var d: Vector3 = pts[i + 1][(k + 1) % 4]
		for q in [a, b, c, b, d, c]: st.add_vertex(q)
	st.generate_normals(); return st.commit()

func kick(ch: int, vel: float) -> void: v[ch] += vel
func hop() -> void: p[SQUASH] = 0.62; v[SQUASH] = 21.0; p[LIFT] = 0.0
func stomp(power: float) -> void: p[SQUASH] = lerpf(0.88, 0.46, power); v[SQUASH] = 0.0; p[SPREAD] = lerpf(0.2, 0.34, power); trick = {}; spin = Vector3.ZERO
## turns: revolutions about x (+ is backwards), y (spin), z (corkscrew)
func do_trick(turns: Vector3, dur: float, snap := true) -> void: trick = {"r": turns, "t": 0.0, "d": dur, "snap": snap}
func tip(e: int) -> Vector3: return tips[e].global_position
func pose(d: Dictionary) -> void:
	for i in COUNT: goal[i] = REST[i]
	for k in d: goal[k] = d[k]

func animate(dt: float, st: String, steer: float, hard: bool, fall: float, beat: float) -> void:
	clock += dt; var pump := maxf(0.0, 1.0 - fposmod(beat, 1.0) * 3.0); var freq := 5.6; var damp := 0.44; var h := 1.0 if hard else 0.0; var a := absf(steer)
	match st:
		"ride": pose({BENDX: steer * (0.10 - 0.36 * h), BENDZ: -0.18 - 0.10 * a - 0.10 * h * a, TWIST: -steer * (0.25 + 0.4 * h), LEAN: -steer * (0.42 + 0.46 * h), SKIYAW: -steer * (0.20 + 0.66 * h), EDGE: -steer * (0.35 + 0.35 * h), SPREAD: 0.25 + 0.09 * a, SPLIT: steer * 0.05, SQUASH: 1.0 - 0.05 * a - 0.10 * h * a - pump * 0.025})
		"air": var up := clampf(-fall * 0.08, -1.0, 1.0); pose({BENDX: -steer * 0.22, BENDZ: -0.12 + up * 0.16, LEAN: -steer * 0.62, SKIPITCH: 0.12 + up * 0.26, SPREAD: 0.24, WEDGE: 0.05, SPLIT: steer * 0.16, SQUASH: 1.0 + clampf(absf(fall) * 0.009, 0.0, 0.18)})
		"glide": pose({BENDX: -steer * 0.2, BENDZ: 0.42, LEAN: -steer * 0.45, PITCH: 0.42, SKIPITCH: 0.50, SPREAD: 0.26, WEDGE: 0.20, SPLIT: sin(clock * 11.0) * 0.05, SQUASH: 1.06})
		"dive": pose({BENDX: -steer * 0.2, BENDZ: -0.30, PITCH: -0.95, LEAN: -steer * 0.55, SKIPITCH: -0.18, SPREAD: 0.09, SQUASH: 1.24})
		"slam", "slamside": freq = 10.0; pose({BENDX: -steer * 0.3, BENDZ: 0.0, LEAN: -steer * (0.95 if st == "slamside" else 0.0), PITCH: -0.25, SKIPITCH: -0.06, SPREAD: 0.17, SQUASH: 1.42})
		"title": pose({BENDX: sin(clock * 0.9) * 0.035, BENDZ: -0.05 + sin(clock * 1.3) * 0.015, SPREAD: 0.24, SQUASH: 1.0 + sin(clock * 2.1) * 0.010, PITCH: 0.0})
		"win": pose({BENDZ: 0.03, PITCH: 0.0, SPREAD: 0.25, SKIYAW: 0.0, SQUASH: 1.0 + sin(clock * 2.1) * 0.012})
		"dead": pose({BENDX: sin(clock * 14.0) * 0.16, BENDZ: 0.22, SPREAD: 0.36, WEDGE: 0.7, SPLIT: 0.8, SKIYAW: 0.4, SQUASH: 0.96})
	var w0 := TAU * freq; var n := maxi(1, int(ceil(dt / 0.006))); var h2 := dt / n
	for q in n:
		for i in COUNT: v[i] += (w0 * w0 * (goal[i] - p[i]) - 2.0 * damp * w0 * v[i]) * h2; p[i] += v[i] * h2
	if trick.is_empty(): spin = Vector3.ZERO
	else:
		trick.t += dt; var u: float = clampf(trick.t / trick.d, 0.0, 1.0); spin = trick.r * TAU * (1.0 - pow(1.0 - u, 2.6) if trick.snap else u * u * (3.0 - 2.0 * u))
		if u >= 1.0: trick = {}; spin = Vector3.ZERO
	lean.rotation = Vector3(0, 0, p[LEAN]); flip.basis = Basis(Vector3.UP, spin.y) * Basis(Vector3.RIGHT, spin.x + p[PITCH]) * Basis(Vector3.BACK, spin.z)
	body.rotation.y = p[TWIST]; mat.set_shader_parameter("bend", Vector2(p[BENDX], p[BENDZ])); mat.set_shader_parameter("squash", clampf(p[SQUASH], 0.35, 1.7))
	for e in 2:
		var sg := -1.0 if e == 0 else 1.0; skis[e].position = Vector3(sg * p[SPREAD], 0.0, -sg * p[SPLIT] * 0.5)
		skis[e].basis = Basis(Vector3.UP, p[SKIYAW] + sg * p[WEDGE] * 0.6) * Basis(Vector3.RIGHT, p[SKIPITCH] + sg * p[SPLIT] * 0.5) * Basis(Vector3.BACK, p[EDGE])
	flash = maxf(0.0, flash - dt * 10.0); mat.set_shader_parameter("flash_amt", flash)
