class_name CloudSea
extends Node3D
## The sea of cloud below the ridge. Child of World.backdrop, so it follows the camera in x and z and always sits below the piste.
## A fan of rings, tight in front and coarse behind, pushed up into billows in world space by a height field from tools/make_clouds.py.
## Rings are drawn far to near, so every billow can fade out at its edge over the one behind it, in one draw call.

const LEVEL := -135.0; const NEAR := 160.0; const FAR := 3420.0; const COLS := 184
const SHORE_LOW := -260.0; const SHORE_SPAN := 260.0   # mountain heights kept in the shore map
var mat := ShaderMaterial.new()

func _ready() -> void:
	mat.shader = load("res://shaders/clouds.gdshader")
	for t in [["heights", "cloud_h.png"], ["shape", "cloud_n.jpg"]]: mat.set_shader_parameter(t[0], load("res://assets/tex/" + t[1]))
	mat.set_shader_parameter("shore", _shore()); mat.set_shader_parameter("shore_low", SHORE_LOW); mat.set_shader_parameter("shore_span", SHORE_SPAN)
	var m := MeshInstance3D.new(); m.mesh = _fan(); m.material_override = mat; m.position.y = LEVEL; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.sorting_offset = -1000.0; add_child(m)

func _fan() -> ArrayMesh:
	var ring := PackedFloat32Array([0.5, 90.0]); var r := NEAR
	while r < FAR: ring.append(r); r += lerpf(8.0, 24.0, smoothstep(250.0, 1700.0, r)) + 55.0 * smoothstep(1700.0, FAR, r)
	ring.append(FAR); ring.reverse()
	var ang := PackedFloat32Array(); var tot := 0.0   # about one degree apart ahead, four behind
	for i in COLS: ang.append(tot); tot += lerpf(1.0, 4.0, smoothstep(0.55, 1.0, absf(i / float(COLS) * 2.0 - 1.0)))
	var P := PackedVector3Array(); var U := PackedVector2Array(); var ix := PackedInt32Array()
	for j in 9:   # first a plain floor, so a billow that fades out at the edge never shows sky behind it
		var rr := lerpf(FAR, 0.5, pow(j / 8.0, 0.6))
		for i in 97:
			var a := i / 96.0 * TAU; P.append(Vector3(sin(a) * rr, 0.0, -cos(a) * rr)); U.append(Vector2(90.0, 1.0))
			if j < 8 and i < 96: var k := j * 97 + i; ix.append_array([k, k + 1, k + 97, k + 1, k + 98, k + 97])
	var base := P.size()
	for j in ring.size():
		var gap := maxf(ring[j] - ring[mini(j + 1, ring.size() - 1)], ring[maxi(j - 1, 0)] - ring[j])
		for i in COLS + 1:
			var a := (ang[i] if i < COLS else tot) / tot * TAU - PI
			P.append(Vector3(sin(a) * ring[j], 0.0, -cos(a) * ring[j])); U.append(Vector2(maxf(gap, ring[j] * 0.02), 0.0))
			if j < ring.size() - 1 and i < COLS: var k := base + j * (COLS + 1) + i; ix.append_array([k, k + 1, k + COLS + 1, k + 1, k + COLS + 2, k + COLS + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.custom_aabb = AABB(Vector3(-FAR, -200, -FAR), Vector3(FAR * 2, 400, FAR * 2))
	print_verbose("clouds: %d triangles" % (ix.size() / 3)); return m

## how high the rock stands around us, so the cloud knows where to thin out: x = direction, y = distance, as in Mountains
func _shore() -> ImageTexture:
	var d := FileAccess.get_file_as_bytes("res://assets/mountains.bin"); var A := d.decode_s16(0); var R := d.decode_s16(2)
	var w := A / 2; var h := (R + 1) / 2; var px := PackedByteArray(); px.resize(w * h)
	for y in h:
		for x in w: px[y * w + x] = int(clampf((d.decode_s16(4 + (mini(y * 2, R - 1) * A + x * 2) * 2) / 16.0 * Mountains.LIFT - SHORE_LOW) / SHORE_SPAN, 0.0, 1.0) * 255.0)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_L8, px))

## called every frame: colour of sunlit cloud, colour of shaded cloud, colour of the air at the horizon, direction towards the sun, 0..1 night
func light(lit: Color, shade: Color, horizon: Color, sun_dir: Vector3, night: float) -> void:
	mat.set_shader_parameter("lit", lit); mat.set_shader_parameter("shade", shade); mat.set_shader_parameter("horizon", horizon); mat.set_shader_parameter("sun_dir", sun_dir); mat.set_shader_parameter("night", night)
