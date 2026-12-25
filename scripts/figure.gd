class_name Figure
## The shapes the rider can have. Each stands on y = 0, is about as big as the bean, and has enough rows of points to bend and squash like it.
## make() -> {"mesh", "height", "round": radius of its underside, "foot": half width of a flat underside, "up": hovers that much higher than the bean}

const SEG := 48
static var _made := {}

static func make(id: String) -> Dictionary:
	if not _made.has(id): _made[id] = _build(id)
	return _made[id]
static func _build(id: String) -> Dictionary:
	match id:
		"box": return {"mesh": _box(0.275, 0.62, 0.065), "height": 0.62, "round": 0.0, "foot": 0.24, "up": 0.03}
		"ball": return {"mesh": _lathe(_arc(Vector2(0, 0.35), 0.35, -PI / 2, PI / 2, 28)), "height": 0.70, "round": 0.35, "foot": 0.0, "up": 0.0}
		"can": return {"mesh": _lathe(_rows(_soft([[0, 0], [0.265, 0], [0.265, 0.80], [0, 0.80]], [0.0, 0.05, 0.05, 0.0]))), "height": 0.80, "round": 0.0, "foot": 0.22, "up": 0.02}
		"cone": return {"mesh": _lathe(_cone(0.345, 1.08, 0.055)), "height": 0.96, "round": 0.0, "foot": 0.27, "up": 0.02}
		"gem": return {"mesh": _facets(_gem()), "height": 0.86, "round": 0.10, "foot": 0.0, "up": -0.02}
		"star": return {"mesh": _facets(_star(0.49, 0.235, 0.165)), "height": 0.89, "round": 0.0, "foot": 0.24, "up": 0.02}
		"ring": return {"mesh": _ring(0.295, 0.125), "height": 0.84, "round": 0.42, "foot": 0.0, "up": 0.0}
		"snowman": return {"mesh": _lathe(_stack([[0.29, 0.29], [0.62, 0.215], [0.88, 0.150]])), "height": 1.03, "round": 0.29, "foot": 0.0, "up": 0.0}
	var cap := CapsuleMesh.new(); cap.radius = 0.29; cap.height = 0.98; cap.radial_segments = SEG; cap.rings = 24
	var st := SurfaceTool.new(); st.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.49, 0))); return {"mesh": st.commit(), "height": 0.98, "round": 0.29, "foot": 0.0, "up": 0.0}      # the bean

# ---- outlines (radius, height) from the bottom to the top, turned around the middle
static func _arc(c: Vector2, r: float, a0: float, a1: float, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n + 1: var a := lerpf(a0, a1, i / float(n)); o.append(c + Vector2(maxf(0.0, cos(a)), sin(a)) * r)
	return o
static func _soft(p: Array, r: Array) -> PackedVector2Array:      # corners rounded
	var v := PackedVector2Array()
	for q in p: v.append(Vector2(q[0], q[1]))
	return Shape.soft(v, r, 6)
static func _rows(v: PackedVector2Array) -> PackedVector2Array:   # long sides cut up, so that they can bend
	var o := PackedVector2Array([v[0]])
	for i in range(1, v.size()):
		var n := int(v[i].distance_to(v[i - 1]) / 0.05)
		for k in n + 1: o.append(v[i - 1].lerp(v[i], (k + 1.0) / (n + 1.0)))
	return o
static func _cone(R: float, H: float, r: float) -> PackedVector2Array:      # r: how round the point is
	var a := atan(R / H); var top := _arc(Vector2(0, H - r / sin(a)), r, a, PI / 2, 8); var o := _soft([[0, 0], [R, 0], [top[0].x, top[0].y]], [0.0, 0.075, 0.0]); o.append_array(top.slice(1)); return _rows(o)
static func _stack(balls: Array) -> PackedVector2Array:           # balls on top of each other, melted together a little
	var top: float = balls[-1][0] + balls[-1][1]; var o := PackedVector2Array(); const N := 72
	for i in N + 1:
		var y := top * (0.5 - 0.5 * cos(PI * i / N)); var sum := 0.0
		for b in balls: sum += pow(maxf(0.0, b[1] * b[1] - (y - b[0]) * (y - b[0])), 5.0)
		o.append(Vector2(pow(sum, 0.1), y))
	return o
static func _lathe(p: PackedVector2Array) -> ArrayMesh:
	var s := Shape.new(); var rings := []
	for q in p:
		var r := PackedVector3Array()
		for k in SEG: var a := TAU * k / SEG; r.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
		rings.append(r)
	s.skin(rings, 0, false); return s.mesh()
static func _box(w: float, h: float, r: float) -> ArrayMesh:
	var s := Shape.new(); var rings := []; var rows := []         # [height, how far the rounding has pulled the sides in]
	for i in 7: var a := PI / 2 * i / 6.0; rows.append([r - r * cos(a), r - r * sin(a)])
	for i in range(1, 12): rows.append([lerpf(r, h - r, i / 12.0), 0.0])
	for i in 7: var a := PI / 2 * i / 6.0; rows.append([h - r + r * sin(a), r - r * cos(a)])
	for q in rows:
		var o := PackedVector3Array(); var c := maxf(0.0005, r - float(q[1]))
		for k in 4: for j in 7: var a := PI / 2 * (k + j / 6.0); var at := Vector2(1, 1).rotated(PI / 2 * k) * (w - r) + Vector2.from_angle(a) * c; o.append(Vector3(at.x, q[0], at.y))
		rings.append(o)
	s.skin(rings, 0); return s.mesh()
static func _ring(R: float, r: float) -> ArrayMesh:               # stands up, you look through it
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const A := 56; const B := 24
	for i in A + 1: for j in B + 1:
		var a := TAU * i / A; var b := TAU * j / B; var out := Vector3(cos(a), sin(a), 0); var n := out * cos(b) + Vector3(0, 0, sin(b)); st.set_normal(n); st.add_vertex(out * R + n * r + Vector3(0, R + r, 0))
	for i in A: for j in B: var q := i * (B + 1) + j; for k in [q, q + 1, q + B + 1, q + 1, q + B + 2, q + B + 1]: st.add_index(k)
	return st.commit()

# ---- cut shapes: flat faces with hard edges. Triangles, any way round
static func _gem() -> Array:
	var t := []; const N := 8; var at := func(r: float, y: float, k: float) -> Vector3: return Vector3(cos(TAU * k / N) * r, y, sin(TAU * k / N) * r)
	for k in N:
		var g0: Vector3 = at.call(0.365, 0.54, k); var g1: Vector3 = at.call(0.365, 0.54, k + 1); var gm: Vector3 = at.call(0.365, 0.54, k + 0.5); var tip := Vector3(0, 0.0, 0); var low0: Vector3 = at.call(0.20, 0.27, k + 0.5); var low1: Vector3 = at.call(0.20, 0.27, k - 0.5)
		t.append([g0, gm, low0]); t.append([gm, g1, low0]); t.append([g0, low0, low1]); t.append([low1, low0, tip])
		var up0: Vector3 = at.call(0.315, 0.735, k + 0.5); var up1: Vector3 = at.call(0.315, 0.735, k - 0.5); var c0: Vector3 = at.call(0.205, 0.86, k); var c1: Vector3 = at.call(0.205, 0.86, k + 1)
		t.append([g0, gm, up0]); t.append([gm, g1, up0]); t.append([g0, up0, up1]); t.append([up1, up0, c0]); t.append([up0, c0, c1]); t.append([c0, c1, Vector3(0, 0.86, 0)])
	return t
static func _star(R: float, r: float, deep: float) -> Array:
	var t := []; var c := Vector3(0, R * cos(PI / 5), 0); const RIM := 0.030
	for k in 10:
		var a := PI / 2 + PI * k / 5; var b := a + PI / 5; var p := c + Vector3(cos(a), sin(a), 0) * (R if k % 2 == 0 else r); var q := c + Vector3(cos(b), sin(b), 0) * (r if k % 2 == 0 else R); var z := Vector3(0, 0, RIM)
		for e: float in [1.0, -1.0]: t.append([p + z * e, q + z * e, c + Vector3(0, 0, deep * e)])
		t.append([p + z, q + z, p - z]); t.append([q + z, q - z, p - z])
	return t
static func _facets(t: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var mid := Vector3.ZERO; const N := 4
	for f in t: mid += (f[0] + f[1] + f[2]) / (3.0 * t.size())
	for f in t:
		var a: Vector3 = f[0]; var b: Vector3 = f[1]; var c: Vector3 = f[2]; var n := (c - a).cross(b - a).normalized()
		if n.dot((a + b + c) / 3.0 - mid) < 0.0: var h := b; b = c; c = h; n = -n
		st.set_normal(n); var at := func(i: int, j: int) -> Vector3: return a + (b - a) * (i / float(N)) + (c - a) * (j / float(N))
		for i in N: for j in N - i:      # cut small, so that it can bend
			for q in [[i, j], [i + 1, j], [i, j + 1]]: st.add_vertex(at.call(q[0], q[1]))
			if i + j < N - 1: for q in [[i + 1, j], [i + 1, j + 1], [i, j + 1]]: st.add_vertex(at.call(q[0], q[1]))
	return st.commit()
