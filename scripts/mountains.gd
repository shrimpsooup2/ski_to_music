class_name Mountains
extends Node3D
## tools/make_mountains.py: the ring of peaks around Zermatt with a second range behind it, squeezed into 3 km. In sectors, so only what is in view gets drawn

const LIFT := 1.35   ## a little taller than life
const SECT := 12
var mat := ShaderMaterial.new(); var plume := ShaderMaterial.new(); var plumes := MeshInstance3D.new(); var blown := 0.0
func _ready() -> void:
	mat.shader = load("res://shaders/mountain.gdshader"); plume.shader = load("res://shaders/weather_plume.gdshader"); plume.set_shader_parameter("noise", load("res://assets/tex/noise.png"))
	var maps := {"noise": "noise.png", "rock_a": "rock.jpg", "shape": "mount_n.png", "occ": "mount_ao.jpg"}
	for q in maps: mat.set_shader_parameter(q, load("res://assets/tex/" + maps[q]))
	# file: directions, rings, heights, summits, then one bit for every face that can be seen from the run
	var d := FileAccess.get_file_as_bytes("res://assets/mountains.bin"); var A := d.decode_s16(0); var R := d.decode_s16(2); var W := A / SECT
	var at := 4 + A * R * 2; var n := d.decode_s16(at); var tops: Array[Vector3] = []
	for i in n: tops.append(Vector3(d.decode_s16(at + 2 + i * 6), d.decode_s16(at + 4 + i * 6), d.decode_s16(at + 6 + i * 6)) / 8.0)
	var bits := at + 2 + n * 6; var used := PackedInt32Array(); used.resize((W + 1) * R)
	for q in SECT:
		var P := PackedVector3Array(); var U := PackedVector2Array(); var ix := PackedInt32Array(); var N := PackedVector3Array(); used.fill(-1)
		for r in R - 1:
			for w in W:
				var f := r * A + q * W + w; if not (d[bits + (f >> 3)] >> (f & 7)) & 1: continue
				var i := r * (W + 1) + w
				for k: int in [i, i + W + 1, i + 1, i + 1, i + W + 1, i + W + 2]:
					if used[k] < 0:
						var rr := k / (W + 1); var a := q * W + k % (W + 1); var v := rr / float(R - 1); var rad := 950.0 + v * 2350.0; var an := a / float(A) * TAU; used[k] = P.size()
						P.append(Vector3(sin(an) * rad, d.decode_s16(4 + (rr * A + a % A) * 2) / 16.0 * LIFT, -cos(an) * rad)); U.append(Vector2(a / float(A), v))
					ix.append(used[k])
		if ix.is_empty(): continue
		N.resize(P.size()); N.fill(Vector3.UP); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	_plumes(tops)

## snow torn off the highest summits. The wind blows towards +x, as in Weather
func _plumes(tops: Array[Vector3]) -> void:
	var P := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedVector2Array(); var ix := PackedInt32Array()
	for i in tops.size():
		var t := tops[i]; var side := Vector3(-t.z, 0, t.x).normalized(); if side.x < 0.0: side = -side
		var big := 0.75 + 0.5 * fposmod(i * 0.618, 1.0); var pull := t * 0.985; pull.y = t.y; var o := P.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: P.append(pull + side * (c.x * 640.0 - 16.0) * big + Vector3(0, (c.y - 0.42) * 190.0 * big - 9.0 + c.x * 26.0, 0)); U.append(c); C.append(Vector2(i * 0.37, big))
		for k in [0, 1, 2, 0, 2, 3]: ix.append(o + k)
	if P.is_empty(): return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TEX_UV2] = C; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	plumes.mesh = m; plumes.material_override = plume; plumes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; plumes.sorting_offset = -1500.0; add_child(plumes)

static func _lin(c: Color, e: float) -> Vector3: var l := c.srgb_to_linear(); return Vector3(l.r, l.g, l.b) * e
## called every frame. o: the current mood (see moods.gd), hz: colour of the air at the horizon, k: 1 normal, towards 0 when an impact darkens the world
func light(o: Dictionary, hz: Color, k: float) -> void:
	var sd: Vector3 = o.sun; mat.set_shader_parameter("haze", hz); mat.set_shader_parameter("haze_amt", o.haze); mat.set_shader_parameter("sun_haze", hz.lerp(o.sun_c * k, 0.6) * lerpf(1.0, 0.6, o.night)); mat.set_shader_parameter("sun_dir", sd.normalized())
	mat.set_shader_parameter("key_dir", Vector3(sd.x + signf(sd.x) * 0.9, sd.y * 0.8 + 0.1, sd.z + 0.75).normalized()); mat.set_shader_parameter("key", _lin(o.sun_c, o.sun_e * 0.85 * k)); mat.set_shader_parameter("amb", _lin(o.amb, o.amb_e * k))
	var wind: float = o.wind; plumes.visible = wind > 0.12; plume.set_shader_parameter("amount", smoothstep(0.10, 0.50, wind) * (1.0 - 0.45 * o.cover)); plume.set_shader_parameter("lit", hz.lerp(o.sun_c * k, 0.6) * lerpf(1.75, 1.3, o.night)); plume.set_shader_parameter("haze", hz); plume.set_shader_parameter("haze_amt", o.haze)
