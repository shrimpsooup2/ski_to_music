class_name IceCave
extends Node3D
## One glacier cave. A single skin runs from the edge of the piste, up over benches and ledges, across the ceiling and down the other side;
## at the mouths it turns inside out and becomes the front of the glacier. The cups melted into it, the light coming through it and the dirt
## frozen into it are all done in shaders/cave.gdshader. It only ever grows outwards from the shape made here, so nothing can reach into the run.

const FLOOR_CLEAR := 15.4      ## nothing hangs lower than this over the piste: the camera needs 13.5
const ROW := 0.6; const CHUNK := 56
const PER := [1, 2, 3, 4, 5, 5, 7, 6, 7, 7]     # columns between the control points of one side, from the piste edge to the top
const LIP := [[-0.5, 0.35], [-0.95, 0.95], [-0.9, 1.9], [-0.2, 3.2], [1.6, 4.8], [5.0, 6.4], [11.0, 7.8], [24.0, 9.0], [48.0, 9.5], [90.0, 9.5], [150.0, 9.5]]   # glacier front: [metres into the cave, thickness]

var world: World; var track: Track
var s0 := 0.0; var s1 := 0.0        ## the two mouths, metres down the run
var halls: Array[Vector2] = []       ## [from, to] where the roof lifts, over jumps and crevasses
var shafts: Array[Vector3] = []      ## melt shafts open to the sky: [s, metres from the middle, radius]
var holes: Array[Vector4] = []
var _v: PackedVector3Array; var _n: PackedVector3Array; var _u: PackedVector2Array; var _c: PackedColorArray; var _m := 0    # the skin's points, kept while things are hung on it
var mat: ShaderMaterial; var rng := RandomNumberGenerator.new()

static func find(w: World) -> Array[IceCave]:
	var out: Array[IceCave] = []; var on := false; var s := 0.0; var tr := w.track
	while s < tr.length:
		var c := tr.weight(Track.CAVE, s) > 0.5
		if c and not on: var v := IceCave.new(); v.world = w; v.track = tr; v.s0 = s; out.append(v)
		if c: out[-1].s1 = s
		on = c; s += 1.0
	for v in out: v._plan()
	return out

func _plan() -> void:
	rng.seed = 5
	for k in track.kickers: if k.s > s0 - 4.0 and k.s < s1: halls.append(Vector2(k.s - 8.0, track.dist(k.b + k.air + 0.6)))
	for g in track.gaps: if g.s > s0 and g.s < s1 and (halls.is_empty() or halls[-1].y < g.s): halls.append(Vector2(g.s - 4.0, g.s1 + 8.0))
	halls.sort_custom(func(a, b): return a.x < b.x)
	for h in halls:
		var s := lerpf(h.x, h.y, 0.62)
		if s > s0 + 50.0 and s < s1 - 60.0: shafts.append(Vector3(s, track.half(s) * (0.35 if shafts.size() % 2 else -0.4), 3.3 + 0.6 * shafts.size()))
	holes = [Vector4(track.center(s0), track.floor_y(s0) + 9.0, -s0 + 5.0, 1.5), Vector4(track.center(s1), track.floor_y(s1) + 9.0, -s1 - 5.0, 1.5)]
	for h in shafts: if holes.size() < 8: holes.append(Vector4(track.center(h.x) + h.y, track.floor_y(h.x) + roof(h.x) + 4.0, -h.x, -2.4))

func hall(s: float) -> float:
	var a := 0.0
	for h in halls: a = maxf(a, smoothstep(h.x - 22.0, h.x, s) * (1.0 - smoothstep(h.y, h.y + 26.0, s)))
	return a
func roof(s: float) -> float: return lerpf(18.0 + 1.3 * world._nz(s * 0.021, 3.0), 23.0 + 1.5 * world._nz(s * 0.02, 8.0), hall(s)) + 1.5 * (smoothstep(16.0, 0.0, s - s0) + smoothstep(16.0, 0.0, s1 - s))
## light on the snow: x daylight from the mouths and shafts, y blue light coming down through the roof
func floor_light(s: float, x: float, y: float) -> Vector2:
	var d := 0.0
	for h in holes: var r := 17.0 if h.w > 0.0 else 8.0; d += absf(h.w) / (1.0 + Vector3(h.x - x, h.y - y, h.z + s).length_squared() / (r * r))
	for h in shafts: d += 1.3 * exp(-Vector2(s - h.x, x - track.center(h.x) - h.y).length_squared() / (h.z * h.z * 2.2))
	return Vector2(d, _river(s).y)
func _river(s: float) -> Vector3:   # a seam of thin ice wanders along the ceiling: where across (-1..1), how bright, how wide
	var k := smoothstep(34.0, 0.0, s - s0) + smoothstep(46.0, 0.0, s1 - s)
	return Vector3(0.62 * world._nz(s * 0.016, 21.0), clampf(0.62 + 0.36 * world._nz(s * 0.024, 31.0) + 0.16 * hall(s) + 0.3 * k, 0.12, 1.0), 0.24 + 0.12 * world._nz(s * 0.03, 41.0))

## cross-section as control points of a smooth curve, left foot to right foot. x from the middle of the run, y above its floor
func _points(s: float) -> PackedVector2Array:
	var H := roof(s); var hf := track.half(s); var ha := hall(s); var fy := track.floor_y(s); var c := track.center(s); var gap := track.in_gap(s)
	var out := PackedVector2Array(); out.resize(21); var top := Vector2(hf * 0.45 * world._nz(s * 0.017, 51.0), H)
	for e in 2:
		var sg := -1.0 if e == 0 else 1.0; var lift := track.surface(s, c + sg * hf) - fy - 0.7
		var bench := clampf(1.8 + 1.7 * world._nz(s * 0.030, 60.0 + e * 7.0), 0.9, 3.4); var sd := clampf(3.0 + 6.5 * world._nz(s * 0.019, 70.0 + e * 9.0) + 2.5 * ha, 0.15, 8.6)
		var P := [Vector2(0.44, -50.0 if gap else -1.0), Vector2(0.60, 0.1), Vector2(0.95, bench * 0.6), Vector2(1.15, bench), Vector2(1.4 + sd * 0.35, bench + 0.25), Vector2(1.6 + sd * 0.9, bench + 0.8 + sd * 0.08),
			Vector2(2.0 + sd * 1.08, lerpf(bench, H, 0.36)), Vector2(1.7 + sd * 0.92, H * 0.68), Vector2(1.0 + sd * 0.45, maxf(H * 0.87, FLOOR_CLEAR + 0.9)), Vector2(-hf * 0.42, H * 0.97)]
		for i in 10: var p: Vector2 = P[i]; out[i if e == 0 else 20 - i] = Vector2(sg * (hf + p.x), p.y + lift * (1.0 - smoothstep(4.0, 12.0, p.y)))
	out[10] = top; return out

func _ceiling(s: float, x: float) -> Vector2:   ## the finished roof x metres from the middle: how high, how thin
	var b := clampi(LIP.size() + roundi((s - s0) / ROW), 0, _v.size() / _m - 1) * _m; var at := -_v[b + _m / 2].z; var px := track.center(at) + x
	for q in range(_m / 4, _m * 3 / 4):
		var p := _v[b + q]; var p1 := _v[b + q + 1]
		if px >= p.x and px < p1.x: var k := (px - p.x) / (p1.x - p.x); return Vector2(lerpf(p.y, p1.y, k) - track.floor_y(at), lerpf(_c[b + q].r, _c[b + q + 1].r, k))
	return Vector2(roof(s), 0.4)

func build() -> void:
	var t0 := Time.get_ticks_usec()
	var full := holes.duplicate(); full.resize(8)
	mat = world.shader("cave", {"noise": world.tex("noise.png"), "cup": world.tex("scallop.jpg"), "snow_n": world.tex("snow_n.jpg"), "hole_n": holes.size()}); mat.set_shader_parameter("holes", full)
	_shell(); var t1 := Time.get_ticks_usec(); _air(); _icicles(); _rubble(); _n.clear(); _u.clear()
	print_verbose("cave: shell %d ms, rest %d ms" % [(t1 - t0) / 1000, (Time.get_ticks_usec() - t1) / 1000])

func _shell() -> void:
	# ---- where along the curve every column sits, and its four weights, are the same in every row
	var seg := PackedInt32Array(); var W := PackedVector4Array(); var per := PER.duplicate(); var back := PER.duplicate(); back.reverse(); per.append_array(back)
	for i in per.size():
		for k in per[i] + (1 if i == per.size() - 1 else 0):
			var u: float = k / float(per[i]); seg.append(i)
			W.append(Vector4((1 - u) * (1 - u) * (1 - u), 3 * u * u * u - 6 * u * u + 4, -3 * u * u * u + 3 * u * u + 3 * u + 1, u * u * u) / 6.0)
	var M := seg.size(); var mid := M / 2
	var rows := []   # [s along the run, metres pushed outwards, 1 = outside]
	for i in range(LIP.size() - 1, -1, -1): rows.append([s0 + LIP[i][0], LIP[i][1], 1.0])
	var s := s0
	while s < s1: rows.append([s, 0.0, 0.0]); s += ROW
	for i in 5: rows.append([s1 - LIP[i][0], LIP[i][1], 1.0])
	var R := rows.size(); var V := PackedVector3Array(); V.resize(R * M); var UVs := PackedVector2Array(); UVs.resize(R * M); var U2 := PackedVector2Array(); U2.resize(R * M); var C := PackedColorArray(); C.resize(R * M)
	for r in R:
		s = rows[r][0]; var o: float = rows[r][1]; var out: float = rows[r][2]; var at := clampf(s, s0, s1) if out > 0.0 else s
		var cp := _points(at); var c := track.center(s); var fy := track.floor_y(s); var hf := track.half(at) + 0.25; var riv := _river(at); var b := r * M
		var near := maxf(exp(-(at - s0) / 3.5), exp(-(s1 - at) / 3.5)); var drift := smoothstep(16.0, 1.0, minf(at - s0, s1 - at)); var sh := Vector3.ZERO
		for h in shafts: if absf(at - h.x) < 12.0: sh = h
		var alc := Vector2(smoothstep(0.35, 0.75, world._nz(at * 0.045, 81.0)), smoothstep(0.35, 0.75, world._nz(at * 0.045, 91.0)))   # now and then a wall is thin too
		var grime := 0.06 if track.in_gap(at) else 0.55; var arc := 0.0; var half_arc := 0.0; var last := Vector2.ZERO; var ru := 0.0; var rv := 0.0
		for q in M:
			var i := seg[q]; var w := W[q]
			var p := cp[maxi(i - 1, 0)] * w.x + cp[i] * w.y + cp[i + 1] * w.z + cp[mini(i + 2, 20)] * w.w
			if q == 0: p = cp[0]
			elif q == M - 1: p = cp[20]
			if absf(p.x) < hf and p.y < FLOOR_CLEAR: p.y = FLOOR_CLEAR
			var f := (q - mid) / float(mid); var thin := 0.0; var open := 0.0; var ds := 0.0; var y0 := p.y
			var x := absf(f)
			# a melt shaft punches up through the roof; its walls carry the pattern upwards as flutes
			if sh.x > 0.0 and x < 0.62:
				var dx := p.x - sh.y; var dz := at - sh.x; var a := atan2(dx, dz); var rad := sh.z * (1.0 + 0.16 * sin(a * 3.0 + sh.x) + 0.10 * sin(a * 5.0 + 1.0)); var d := sqrt(dx * dx + dz * dz)
				var rise := 13.0 * smoothstep(rad * 1.12, rad * 0.62, d) + 1.4 * smoothstep(rad * 2.6, rad, d)
				p.y += rise; ru = rise * dz / maxf(d, 0.3); rv = rise * dx / maxf(d, 0.3); open = clampf((rad * 0.60 - d) / 1.1 + 0.5, 0.0, 1.0); thin = 0.95 * smoothstep(rad * 3.4, rad * 0.9, d)
			else: ru = 0.0; rv = 0.0
			if q > 0: arc += Vector2(p.x - last.x, minf(y0, 40.0) - last.y).length()
			last = Vector2(p.x, y0); if q == mid: half_arc = arc
			var g := (f - riv.x) / riv.z; thin = maxf(thin, riv.y * exp(-g * g) + 0.20 * (1.0 - x) + 0.10)
			var al := alc.x if q < mid else alc.y; thin = maxf(thin, al * 0.62 * smoothstep(0.42, 0.55, x) * (1.0 - smoothstep(0.62, 0.78, x)))
			thin *= 1.0 - smoothstep(0.62, 0.95, x) * 0.75; if grime < 0.1: thin = maxf(thin, 0.60 * smoothstep(0.82, 0.90, x))   # the lip of a crevasse
			thin = lerpf(thin, 0.9, 0.5 * near)
			if near > 0.01:   # a mouth is torn, not cut
				var j := world._nz(q * 0.23, at * 0.02 + s0); var j2 := world._nz(q * 0.61, 7.0 + s0); p.y += near * (absf(j) * 1.7 + absf(j2) * 0.6) * smoothstep(5.0, 12.0, y0); ds = near * (j * 2.4 + j2 * 0.9)
			if o > 0.0:
				var away := Vector2(p.x, maxf(0.0, p.y - 5.0)).normalized(); p += away * o * (1.0 + 0.25 * world._nz(q * 0.17, o))
			V[b + q] = Vector3(c + p.x, fy + p.y, -s - ds) if ds == 0.0 else Vector3(track.center(s + ds) + p.x, track.floor_y(s + ds) + p.y, -s - ds)
			UVs[b + q] = Vector2(at + ds + ru + (o + absf(s - at)) * signf(at - (s0 + s1) * 0.5), arc + rv); U2[b + q] = Vector2(y0, out)
			C[b + q] = Color(clampf(thin, 0.0, 1.0), smoothstep(0.80, 0.97, x) * grime, open, drift * smoothstep(0.35, 0.95, x))
		for q in M: UVs[b + q].y -= half_arc
	var N := PackedVector3Array(); N.resize(R * M)
	for r in R:
		var ra := maxi(r - 1, 0) * M; var rb := mini(r + 1, R - 1) * M; var b := r * M
		for q in M: N[b + q] = (V[rb + q] - V[ra + q]).cross(V[b + mini(q + 1, M - 1)] - V[b + maxi(q - 1, 0)]).normalized()
	_v = V; _n = N; _u = U2; _c = C; _m = M
	for r0 in range(0, R - 1, CHUNK):
		var r1 := mini(r0 + CHUNK, R - 1); var ix := PackedInt32Array(); ix.resize((r1 - r0) * (M - 1) * 6); var k := 0
		for r in r1 - r0:
			for q in M - 1: var a := r * M + q; ix[k] = a; ix[k + 1] = a + 1; ix[k + 2] = a + M; ix[k + 3] = a + 1; ix[k + 4] = a + M + 1; ix[k + 5] = a + M; k += 6
		var arr := []; arr.resize(Mesh.ARRAY_MAX); var a0 := r0 * M; var a1 := (r1 + 1) * M
		arr[Mesh.ARRAY_VERTEX] = V.slice(a0, a1); arr[Mesh.ARRAY_NORMAL] = N.slice(a0, a1); arr[Mesh.ARRAY_TEX_UV] = UVs.slice(a0, a1); arr[Mesh.ARRAY_TEX_UV2] = U2.slice(a0, a1); arr[Mesh.ARRAY_COLOR] = C.slice(a0, a1); arr[Mesh.ARRAY_INDEX] = ix
		var mi := _mesh(arr, mat); mi.visibility_range_end = 620.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

func _mesh(arr: Array, m: Material) -> MeshInstance3D:
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = m; add_child(mi); return mi

func _air() -> void:   # light you can see, and the snow falling through it
	var no := world.tex("noise.png")
	for h in shafts:
		var fy := track.floor_y(h.x); var top := roof(h.x) + 11.0; var cn := CylinderMesh.new(); cn.top_radius = h.z * 0.62; cn.bottom_radius = h.z * 1.25; cn.height = top; cn.radial_segments = 28; cn.rings = 6; cn.cap_top = false; cn.cap_bottom = false
		var mi := MeshInstance3D.new(); mi.mesh = cn; mi.material_override = world.shader("cave_air", {"noise": no, "strength": 0.5}); mi.position = Vector3(track.center(h.x) + h.y, fy + top * 0.5, -h.x); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.sorting_offset = 40.0; add_child(mi)
		_flakes(420, Vector3(h.z * 2.4, top - 2.0, h.z * 2.4), Vector3(0.3, -2.2, 0.2), Vector3(track.center(h.x) + h.y, fy, -h.x))
	var q := QuadMesh.new(); var hf := track.half(s1); q.size = Vector2(hf * 2.0 + 34.0, 40.0)
	var gl := MeshInstance3D.new(); gl.mesh = q; gl.material_override = world.shader("cave_air", {"noise": no, "kind": 1, "strength": 1.0, "tint": Vector3(1.1, 1.25, 1.35)}); gl.position = Vector3(track.center(s1), track.floor_y(s1) + 9.0, -s1 - 3.0); gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gl)
	_flakes(900, Vector3(track.half(s0) * 2.0 + 6.0, 15.0, 34.0), Vector3(1.0, -1.1, -7.0), Vector3(track.center(s0 + 12.0), track.floor_y(s0 + 12.0), -s0 - 12.0))
	_flakes(900, Vector3(track.half(s1) * 2.0 + 6.0, 15.0, 34.0), Vector3(-1.0, -1.1, 6.0), Vector3(track.center(s1 - 14.0), track.floor_y(s1 - 14.0), -s1 + 14.0))
func _flakes(n: int, box: Vector3, go: Vector3, at: Vector3) -> void:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	for i in n:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf()); var r := Vector2(rng.randf(), rng.randf())
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(p); u.append(c); w.append(r)
		for k in [0, 1, 2, 0, 2, 3]: ix.append(i * 4 + k)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_TEX_UV2] = w; arr[Mesh.ARRAY_INDEX] = ix
	var mi := _mesh(arr, world.shader("cave_snow", {"box": box, "go": go})); mi.position = at; mi.custom_aabb = AABB(Vector3(-box.x, -2, -box.z), Vector3(box.x * 2, box.y + 4, box.z * 2)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 200.0; mi.sorting_offset = 60.0

func _scatter(mesh: Mesh, m: Material, xf: Array[Transform3D], snow := 0.0) -> void:   # each with the light of the place where it is
	var by := {}
	for t in xf: by.get_or_add(int(-t.origin.z / 45.0), []).append(t)
	for k in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = by[k].size(); var o: Vector3 = by[k][0].origin
		for i in by[k].size():
			var t: Transform3D = by[k][i]; var l := floor_light(-t.origin.z, t.origin.x, t.origin.y); mm.set_instance_color(i, Color(l.x, l.y, snow)); t.origin -= o; mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; mi.position = o; mi.visibility_range_end = 190.0; add_child(mi)

func _icicles() -> void:   # only where water runs: along the torn edge of the mouths, and a few clusters on ridges above the ledges
	var xf: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]; var rows := _v.size() / _m
	var hang := func(i: int, big: float) -> void:
		var n := _n[i]; if n.y > -0.45: return
		var p := _v[i] - n * 0.5 + Vector3(rng.randf_range(-0.25, 0.25), 0.1, rng.randf_range(-0.3, 0.3)); var s := -p.z; var y := p.y - track.floor_y(s)
		var L := big * lerpf(0.35, 1.0, pow(rng.randf(), 2.0)) * 2.6 + 0.8
		if absf(p.x - track.center(s)) < track.half(s) + 0.5: L = minf(L, y - FLOOR_CLEAR + 0.2)
		if L < 0.85: return
		var wd := rng.randf_range(0.10, 0.17) * sqrt(L) * 1.5; xf[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(wd, L, wd)), p))
	for r in [LIP.size() - 1, LIP.size(), rows - 6, rows - 7]:
		for q in range(12, _m - 12):
			if world._nz(q * 0.31, r * 0.5 + 2.0) > -0.05:
				for k in 2: if rng.randf() < 0.55: hang.call(r * _m + q, 0.35 + 0.65 * absf(world._nz(q * 0.19, 5.0)))
	for h in shafts:   # meltwater runs down from the open sky
		var r := LIP.size() + int((h.x - s0) / ROW); var n := int(h.z * 2.6 / ROW)
		for i in range(r - n, r + n):
			for q in range(20, _m - 20):
				var p := _v[clampi(i, 0, rows - 1) * _m + q]; var d := Vector2(p.x - track.center(h.x) - h.y, -p.z - h.x).length() / h.z
				if d > 1.0 and d < 1.7 and rng.randf() < 0.13: hang.call(i * _m + q, 0.9 * (1.9 - d))
	for i in 3: _scatter(_icicle(i), world.mats.ice, xf[i])

static func _icicle(k: int) -> ArrayMesh:   # hangs from the origin, one metre long; swells and thins the way they grow
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const A := 7; const B := 9
	for b in B:
		var v := b / float(B - 1); var r := pow(1.0 - v, 0.8) * (1.0 + 0.9 * exp(-v * 14.0)) * (1.0 + 0.16 * sin(v * (17.0 + k * 4.0) + k)) + 0.03 * (1.0 - v)
		for a in A + 1: var t := a / float(A) * TAU; var rr := r * (1.0 + 0.18 * sin(t * 2.0 + k)); st.add_vertex(Vector3(cos(t) * rr + sin(v * 3.0 + k) * 0.25 * v, -v, sin(t) * rr + sin(v * 2.0 + k * 2.0) * 0.25 * v))
	for b in B - 1:
		for a in A:
			var i := b * (A + 1) + a
			for q in [i, i + 1, i + A + 1, i + 1, i + A + 2, i + A + 1]: st.add_index(q)
	st.generate_normals(); return st.commit()

func _rubble() -> void:   # blocks that came down from the roof, on the ledges and along the foot of the walls
	var xf: Array = [[] as Array[Transform3D], [] as Array[Transform3D]]; var rows := _v.size() / _m
	for k in int((s1 - s0) / 14.0):
		var r := LIP.size() + rng.randi_range(4, rows - LIP.size() - 12); var side := rng.randi() % 2; var big := rng.randf_range(0.35, 1.0)
		for j in rng.randi_range(5, 16):
			var q := rng.randi_range(6, 15); var i := clampi(r + rng.randi_range(-9, 9), LIP.size(), rows - 7) * _m + (q if side == 0 else _m - 1 - q)
			if _n[i].y < 0.55: continue
			var z := big * lerpf(0.12, 0.75, pow(rng.randf(), 2.2)); xf[rng.randi() % 2].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * z), _v[i] + _n[i] * (z * 0.12 - 0.3) + Vector3(0, 0.0, rng.randf_range(-0.3, 0.3))))
	for i in 2: _scatter(_block(i), world.mats.ice, xf[i], 1.0)

static func _block(k: int) -> ArrayMesh:   # a lump split along flat planes
	var g := RandomNumberGenerator.new(); g.seed = 40 + k; var cuts := []
	for i in 13: cuts.append([Vector3(g.randfn(), g.randfn(), g.randfn()).normalized(), g.randf_range(0.30, 0.62)])
	var sp := SphereMesh.new(); sp.radius = 1.0; sp.height = 2.0; sp.radial_segments = 12; sp.rings = 7; var arr := sp.get_mesh_arrays(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	for i in arr[Mesh.ARRAY_INDEX]:
		var p: Vector3 = arr[Mesh.ARRAY_VERTEX][i]
		for c in cuts:
			var d: float = p.dot(c[0]) - c[1]
			if d > 0.0: p -= c[0] * d
		st.add_vertex(p)
	st.generate_normals(); return st.commit()

## an ice pillar, floor to roof. Same outline as ever where you can touch it: 1.25 m at the foot, 0.55 m at the waist
static func pillar(w: World, o: Dictionary) -> void:
	var cave: IceCave = null; var away := 1e9
	for c in w.caves: var d := maxf(0.0, maxf(c.s0 - o.s, o.s - c.s1)); if d < away: away = d; cave = c
	var roofed: bool = cave != null and o.s > cave.s0 + 5.0 and o.s < cave.s1 - 5.0; var base := w.pos(o.s, o.x)
	var meet: float = (cave._ceiling(o.s, o.x - w.track.center(o.s)).x if roofed else 13.0) + w.track.floor_y(o.s) - base.y; var top := meet + (1.2 if roofed else 0.0)
	var A := 26; var B := 40; var V := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray(); var ix := PackedInt32Array()
	for b in B + 1:
		var f := b / float(B); var y := lerpf(-0.4, top, f - 0.12 * sin(f * TAU)); var tip := 1.0 if roofed else 1.0 - pow(clampf((y - 5.6) / (top - 5.6), 0.0, 1.0), 1.6)
		var spread := exp(minf(y - meet, 0.8) / 1.1) if roofed else 0.0   # a short fillet, so that it grows out of the roof
		var r := tip * lerpf(1.25, 0.55, smoothstep(-0.4, 5.6, y)) + (0.55 * smoothstep(5.0, meet, y) if roofed else 0.0) + 1.4 * spread + 0.5 * exp(-maxf(y, 0.0) * 5.0)
		for a in A + 1:
			var t := a / float(A) * TAU; var rr := r * (1.0 + 0.05 * sin(t * 3.0 + y * 0.5) + 0.03 * sin(t * 5.0 - y * 0.8 + o.x)) + 0.11
			var up := cave._ceiling(o.s + cos(t) * rr, o.x + sin(t) * rr - w.track.center(o.s + cos(t) * rr)).y if spread > 0.02 else 0.4
			V.append(Vector3(sin(t) * rr, y, -cos(t) * rr)); N.append(Vector3(sin(t), 0.12 - 1.6 * spread, -cos(t)).normalized()); U.append(Vector2(-y, a / float(A) * 10.0)); U2.append(Vector2(maxf(y, 0.0) + 1.0, 0.0 if away < 30.0 else 1.0)); C.append(Color(lerpf(0.76, up, smoothstep(0.02, 0.7, spread)), smoothstep(0.02, 0.6, spread), 0.0, 0.9 * exp(-maxf(y, 0.0) * 2.5)))
			if b < B and a < A: var i := b * (A + 1) + a; ix.append_array([i, i + 1, i + A + 1, i + 1, i + A + 2, i + A + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TEX_UV2] = U2; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var key := "pillar%d" % w.caves.find(cave)
	if not w.mats.has(key):
		w.mats[key] = w.shader("cave", {"noise": w.tex("noise.png"), "cup": w.tex("scallop.jpg"), "snow_n": w.tex("snow_n.jpg"), "deep": 0.22, "tight": 2.0, "frost": 0.6, "flow": Vector3(0.02, -1.0, 0.02), "hole_n": cave.holes.size() if cave else 0})
		if cave: var full := cave.holes.duplicate(); full.resize(8); w.mats[key].set_shader_parameter("holes", full)
	var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = w.mats[key]; mi.position = base; w.add_child(mi)
