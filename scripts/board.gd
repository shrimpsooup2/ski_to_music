class_name Board
## The bindings of a snowboard: two trays with highbacks and straps, across the board, toes to the right. The board itself is Ski with side 0.
## Everything is modelled along -z, the way a boot points, and turned into place at the end.

const STANCE := 0.300                                     ## how far each is from the middle
const ANGLE := [deg_to_rad(15.0), deg_to_rad(-9.0)]       ## front foot, back foot
const SIZE := 1.20; const Y := Ski.TOP

static func _poly(p: Array, r: float, n := 3) -> PackedVector2Array: return Ski._poly(p, r, n)
static func bindings(s: Shape) -> void:
	for e in 2: var z := STANCE * (-1.0 if e == 0 else 1.0); s.pivot = z; _one(s, Transform3D(Basis(Vector3.UP, -PI / 2 + ANGLE[e]).scaled(Vector3(SIZE, 1.12, SIZE)), Vector3(0, Y, z)))
	s.pivot = 0.0

static func _one(s: Shape, xf: Transform3D) -> void:
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	s.plate(_poly([[0.050, -0.150], [0.062, -0.090], [0.058, 0.060], [0.050, 0.124]], 0.022, 4), at.call(0, -0.003, 0), 0.017, 0.003, Ski.DARK)      # tray
	s.plate(_poly([[0.043, -0.158], [0.043, -0.062]], 0.014), at.call(0, 0.0135, 0), 0.007, 0.0025, Ski.RUBBER); s.plate(_poly([[0.037, 0.058], [0.037, 0.112]], 0.014), at.call(0, 0.0135, 0), 0.007, 0.0025, Ski.RUBBER)
	for i in 5: s.plate(_poly([[0.034, -0.150 + i * 0.018], [0.034, -0.143 + i * 0.018]], 0.0, 1), at.call(0, 0.0200, 0), 0.0020, 0.0008, Ski.DARK)
	s.disc(at.call(0, 0.0135, 0), 0.049, 0.0030, Ski.METAL, 28, 0.0012)
	for i in 4: var a := PI / 4 + i * PI / 2; s.disc(at.call(cos(a) * 0.028, 0.0160, sin(a) * 0.028), 0.0068, 0.0025, Ski.DARK, 10, 0.001)
	for e: float in [1.0, -1.0]:      # side rails, high at the heel
		var o := PackedVector2Array()
		for q in [[-0.082, 0.004], [-0.070, 0.026], [-0.020, 0.032], [0.034, 0.056], [0.086, 0.062], [0.122, 0.052], [0.126, 0.004]]: o.append(Vector2(q[0], q[1]))
		s.plate(Shape.soft(o, 0.010), xf * Transform3D(Basis(Vector3.BACK, Vector3.RIGHT * e, Vector3.UP), Vector3(0.0585 * e, 0, 0)), 0.0095, 0.003, Ski.ACCENT, true)
		s.disc(xf * Transform3D(Basis(Vector3.UP, Vector3.RIGHT * e, Vector3.FORWARD * e), Vector3(0.067 * e, 0.044, 0.088)), 0.010, 0.005, Ski.METAL, 14, 0.0015)
	var hoop := []
	for i in 13: var a := PI * i / 12.0; hoop.append(xf * Vector3(cos(a) * 0.063, 0.046 + 0.004 * sin(a), 0.098 + 0.056 * sin(a)))
	s.tube(hoop, 0.0072, Ski.METAL, 8)
	_back(s, xf, 0.0, 1.16, 0.050, 0.196, 0.0085, Ski.DARK); _back(s, xf, 0.0085, 0.34, 0.098, 0.176, 0.0030, Ski.ACCENT)
	_strap(s, xf, 0.030, 0.034, 0.066, 0.040, 0.112, 0.034, 0.0065, Ski.DARK, 0.0, PI); _strap(s, xf, 0.030, 0.034, 0.066, 0.040, 0.112, 0.050, 0.0125, Ski.PALE, 0.62, PI - 0.62)     # over the instep, with its pad
	_strap(s, xf, -0.104, -0.006, 0.061, 0.014, 0.070, 0.026, 0.0060, Ski.DARK, 0.0, PI); _strap(s, xf, -0.104, -0.006, 0.061, 0.014, 0.070, 0.036, 0.0110, Ski.PALE, 0.80, PI - 0.80)      # over the toes
	for q in [[0.030, 0.084, 0.062], [-0.104, 0.048, 0.060]]: s.hull([[q[0] - 0.013, q[1] - 0.010, q[1] + 0.012, 0.0075, 0.0055, 0.003], [q[0] + 0.013, q[1] - 0.010, q[1] + 0.012, 0.0075, 0.0055, 0.003]], Ski.METAL, xf * Transform3D(Basis(Vector3.BACK, 0.45), Vector3(q[2] + 0.030 * float(q[0] > 0.0) * 0.2, 0.012, 0)))

## A curved shell behind the calf. off: that far outside the shell, arc: how far round it goes, y0 to y1, so thick
static func _back(s: Shape, xf: Transform3D, off: float, arc: float, y0: float, y1: float, thick: float, mat: int) -> void:
	var rings := []; const K := 11; const N := 7
	for i in N + 1:
		var u := i / float(N); var y := lerpf(y0, y1, u); var v := (y - 0.050) / 0.146; var a1 := arc * (lerpf(1.0, 0.80, v) - 0.34 * pow(maxf(0.0, u - 0.72) / 0.28, 2.0)); var r := 0.058 + 0.006 * v + off; var z := 0.088 + 0.034 * v; var ring := PackedVector3Array()
		if i in [0, N]: a1 *= 0.94
		for side in 2: for k in K + 1:
			var a := lerpf(-a1, a1, (k if side == 0 else K - k) / float(K)); var q := r + (thick if side == 0 else 0.0) * (0.45 if k in [0, K] else 1.0); ring.append(xf * Vector3(sin(a) * q, y, z + cos(a) * q))
		rings.append(ring)
	s.skin(rings, mat)
## A band from one side rail to the other
static func _strap(s: Shape, xf: Transform3D, z: float, lean: float, half: float, y0: float, y1: float, wide: float, thick: float, mat: int, from: float, to: float) -> void:
	var rings := []; const N := 14; var at := func(a: float) -> Vector3: return Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.80) * half, y0 + pow(sin(a), 0.80) * (y1 - y0), z + lean * sin(a))
	var o := Shape.soft(PackedVector2Array([Vector2(-wide * 0.5, 0), Vector2(wide * 0.5, 0), Vector2(wide * 0.5, thick), Vector2(-wide * 0.5, thick)]), minf(thick * 0.45, 0.004), 2)
	for i in N + 1:
		var a := clampf(lerpf(from, to, i / float(N)), 0.001, PI - 0.001); var p: Vector3 = at.call(a); var d: Vector3 = at.call(minf(a + 0.02, PI - 0.0005)) - at.call(maxf(a - 0.02, 0.0005)); var up := Vector3(d.y, -d.x, 0).normalized(); var r := PackedVector3Array()
		if up.y < 0.0 or (absf(up.y) < 0.05 and up.x * p.x < 0.0): up = -up
		for q in o: r.append(xf * (p + Vector3(0, 0, q.x) + up * (q.y - 0.001)))
		rings.append(r)
	s.skin(rings, mat)
