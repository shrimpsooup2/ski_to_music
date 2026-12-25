class_name Figure
## The shapes the rider can have. All of them are plain and have the proportions of the bean: as tall, about as wide, edges only a little rounded. Keep new ones that way.
## Each stands on y = 0 and has enough rows of points to bend and squash.
## make() -> {"mesh", "height", "round": radius of its underside, "foot": half width of a flat underside, "up": hovers that much higher than the bean}

const SEG := 48
const TALL := 0.98; const WIDE := 0.58      ## the bean
static var _made := {}

static func make(id: String) -> Dictionary:
	if not _made.has(id): _made[id] = _build(id); _made[id].height = _made[id].mesh.get_aabb().end.y
	return _made[id]
static func _build(id: String) -> Dictionary:
	match id:
		"box": return {"mesh": _box(0.52, TALL * 0.96, 0.055), "round": 0.0, "foot": 0.20, "up": 0.02}
		"can": return {"mesh": _lathe(_rows(_soft([[0, 0], [0.275, 0], [0.275, TALL * 0.97], [0, TALL * 0.97]], [0.0, 0.075, 0.075, 0.0]))), "round": 0.0, "foot": 0.20, "up": 0.02}
		"cone": return {"mesh": _lathe(_cone(0.325, 1.20, 0.075)), "round": 0.0, "foot": 0.27, "up": 0.02}
		"egg": return {"mesh": _lathe(_egg(0.65, 0.93, 0.095)), "round": 0.36, "foot": 0.0, "up": 0.0}
	var cap := CapsuleMesh.new(); cap.radius = WIDE * 0.5; cap.height = TALL; cap.radial_segments = SEG; cap.rings = 24
	var st := SurfaceTool.new(); st.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(0, TALL * 0.5, 0))); return {"mesh": st.commit(), "round": WIDE * 0.5, "foot": 0.0, "up": 0.0}      # the bean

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
	var a := atan(R / H); var top := _arc(Vector2(0, H - r / sin(a)), r, a, PI / 2, 8); var o := _soft([[0, 0], [R, 0], [top[0].x, top[0].y]], [0.0, 0.040, 0.0]); o.append_array(top.slice(1)); return _rows(o)
static func _egg(wide: float, h: float, low: float) -> PackedVector2Array:      # the curve of a real egg (Huegelschaeffer). low: how far below the middle it is widest
	var o := PackedVector2Array(); const N := 56
	for i in N + 1: var x := -h * 0.5 * cos(PI * i / N); o.append(Vector2(wide * 0.5 * sqrt(maxf(0.0, (h * h - 4.0 * x * x) / (h * h + 8.0 * low * x + 4.0 * low * low))), x + h * 0.5))
	return o
static func _lathe(p: PackedVector2Array) -> ArrayMesh:
	var s := Shape.new(); var rings := []
	for q in p:
		var r := PackedVector3Array()
		for k in SEG: var a := TAU * k / SEG; r.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
		rings.append(r)
	s.skin(rings, 0, false); return s.mesh()
static func _box(wide: float, h: float, r: float) -> ArrayMesh:      # r: how round the edges are
	var s := Shape.new(); var rings := []; var rows := []         # [height, how far the rounding has pulled the sides in]
	for i in 9: var a := PI / 2 * i / 8.0; rows.append([r - r * cos(a), r - r * sin(a)])
	for i in range(1, 18): rows.append([lerpf(r, h - r, i / 18.0), 0.0])
	for i in 9: var a := PI / 2 * i / 8.0; rows.append([h - r + r * sin(a), r - r * cos(a)])
	for q in rows:
		var o := PackedVector3Array(); var c := maxf(0.0005, r - float(q[1]))
		for k in 4: for j in 9: var at := Vector2(1, 1).rotated(PI / 2 * k) * (wide * 0.5 - r) + Vector2.from_angle(PI / 2 * (k + j / 8.0)) * c; o.append(Vector3(at.x, q[0], at.y))
		rings.append(o)
	s.skin(rings, 0); return s.mesh()
