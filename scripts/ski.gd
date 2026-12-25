class_name Ski
extends Node3D
## Something to ride: one ski, or a snowboard, with its binding. The binding stays open: the bean floats above it and nothing ties the two together.
## The origin is under the binding, forward is -z, the base is at about y = 0. All of it is built here once, in metres, and bent, painted and lit by shaders/ski.gdshader: one mesh, one material.

enum { DECK, STEEL, WALL, BASE, DARK, ACCENT, METAL, RUBBER, PALE }       ## materials, the shader knows them by these numbers
enum { CUTS, SPEARS, CONTOURS, BLOCKS, STRIPES, SUN }                     ## graphics, the same
const SOLE := 0.018; const TOP := 0.048                                   ## base and topsheet under the foot
## The outline. A style in Gear.ITEMS only names what it wants to be different.
const FORM := {
	"tip": -1.30, "nose": -1.03, "heel": 0.97, "tail": 1.05,   ## where the ends are, and where their rounding begins
	"wide": Vector3(0.1235, 0.0815, 0.108),                    ## half width at the nose, the waist and the heel
	"round": Vector4(2.3, 0.54, 3.4, 0.42),                    ## the curve of both ends
	"camber": 0.012,                                           ## how far the middle is off the snow
	"rise": Vector3(-0.80, 0.158, 2.4),                        ## the tip lifts: from where, how high, how suddenly
	"kick": Vector3(0.80, 0.030, 2.0),                         ## the same for the tail
	"ridge": 0.0055,                                           ## raised middle
	"fork": 0.0,                                               ## how deep the tail is cut in
}
## The look: every line is a uniform of the shader. Styles and paints both set some of these.
const LOOK := {
	"tint": Color(1.0, 0.33, 0.05),        ## the main colour, also on the small parts of the binding
	"deck": Color(0.045, 0.050, 0.060),    ## the rest of the topsheet
	"line": Color(0.90, 0.92, 0.95),       ## the thin lines
	"base": Color(0.020, 0.022, 0.026),    ## what the snow sees
	"trim": Color(0.46, 0.48, 0.51),       ## the light parts of the binding
	"graphic": CUTS,
	"cut": Vector2(-0.64, 0.38),           ## CUTS: where the tip colour ends and the tail colour begins
	"slant": 0.9,                          ## how slanted those cuts are, 0 is straight across
	"echo": 3.0,                           ## how many thin lines follow each cut
	"wood": 0.0,                           ## the middle: 0 carbon, 1 stained wood
	"dust": 0.5,                           ## how much snow lies on it
}
static var _made := {}
var side := 1.0                            ## -1 the left ski, 1 the right one, 0 a snowboard
var mat := ShaderMaterial.new(); var tail := Node3D.new(); var nose := Node3D.new(); var model := MeshInstance3D.new(); var half := 0.08

static func make(side_: float) -> Ski:
	var s := Ski.new(); s.side = side_; s.mat.shader = preload("res://shaders/ski.gdshader"); s.mat.set_shader_parameter("worn", preload("res://assets/tex/ski.jpg")); s.mat.set_shader_parameter("board", 1.0 if side_ == 0.0 else 0.0)
	s.model.material_override = s.mat; s.add_child(s.model); s.add_child(s.tail); s.add_child(s.nose); return s
## style: the outline and the graphic. paint: the colours
func wear(style: Dictionary, paint := {}) -> void:
	for k in LOOK: mat.set_shader_parameter(k, paint.get(k, style.get(k, LOOK[k])))
	var f := FORM.merged(style.get("form", {}), true); var key := "%d %s" % [side, f]
	if not _made.has(key): _made[key] = _build(side, f)
	model.mesh = _made[key]; model.custom_aabb = AABB(Vector3(-0.35, -0.4, f.tip - 0.1), Vector3(0.7, 1.1, f.tail - f.tip + 0.2)); half = f.wide.y
	mat.set_shader_parameter("ends", Vector2(f.tip, f.tail)); tail.position = Vector3(0, 0.05, f.tail - 0.05); nose.position = Vector3(0, 0.05, f.tip + 0.15)

# ---- what it is made of. f: a whole FORM
static func _half(f: Dictionary, z: float) -> float:
	var w: Vector3 = f.wide; var r: Vector4 = f.round
	if z < f.nose: return w.x * pow(maxf(0.0, 1.0 - pow((f.nose - z) / (f.nose - f.tip), r.x)), r.y)
	if z > f.heel: return w.z * pow(maxf(0.0, 1.0 - pow((z - f.heel) / (f.tail - f.heel), r.z)), r.w)
	var u: float = (0.05 - z) / (0.05 - f.nose) if z < 0.05 else (z - 0.05) / (f.heel - 0.05); return w.y + ((w.x if z < 0.05 else w.z) - w.y) * u * u * (1.4 - 0.4 * u * u * u * u)
static func _under(f: Dictionary, z: float) -> float:
	var a: Vector3 = f.rise; var b: Vector3 = f.kick
	return SOLE - f.camber * minf(1.0, z * z / 0.81) + a.y * pow(maxf(0.0, (a.x - z) / (a.x - f.tip)), a.z) + b.y * pow(maxf(0.0, (z - b.x) / (f.tail - b.x)), b.z)
static func _thick(f: Dictionary, z: float) -> float: return lerpf(TOP - SOLE, 0.0125, smoothstep(0.28, -0.938 * f.tip if z < 0.0 else 0.952 * f.tail, absf(z)))
static func _spine(f: Dictionary, z: float) -> float: return f.ridge * smoothstep(0.46, 0.60, absf(z)) * (1.0 - smoothstep(0.84, 1.18, -z)) * (1.0 - smoothstep(0.62, 0.94, z))

static func _body(s: Shape, f: Dictionary) -> void:
	var zs := PackedFloat32Array()
	for i in 13: var a := i / 13.0; zs.append(lerpf(f.nose, f.tip, 1.0 - a * a))
	for i in 28: zs.append(lerpf(f.nose, f.heel, i / 27.0))
	for i in 11: var a := 1.0 - (i + 1) / 11.0; zs.append(lerpf(f.heel, f.tail, 1.0 - a * a))
	var N := zs.size(); var rings := []; var wide := PackedFloat32Array()
	for i in N:
		var z := zs[i]; var w := _half(f, z); var i0 := maxi(0, i - 1); var i1 := mini(N - 1, i + 1); var d := Vector2(_half(f, zs[i1]) - _half(f, zs[i0]), zs[i1] - zs[i0]).normalized(); var out := Vector2(d.y, -d.x)
		if i == 0 or i == N - 1: out = Vector2(0, signf(z)); w = 0.0      # both sides meet
		var at := func(in_: float, y: float, up: bool) -> Vector3:   # so far in from the rim, that high over the base (or over the topsheet)
			var q := Vector2(maxf(0.0, w - out.x * in_), z - out.y * in_); return Vector3(q.x, _under(f, q.y) + (_thick(f, q.y) if up else 0.0) + y, q.y)
		var rim: Vector3 = at.call(0.011, 0.0, true); var low: Vector3 = at.call(0.009, 0.0, false); var mid := _spine(f, z)
		var h := _thick(f, z) - 0.0108         # sidewall, with one sheet of metal in it
		var r := PackedVector3Array([Vector3(0, low.y, low.z), low, at.call(0.0, 0.0, false), at.call(0.0, 0.0042, false), at.call(0.0014, 0.0046, false), at.call(0.0026, h * 0.56 + 0.0046, false), at.call(0.0028, h * 0.68 + 0.0046, false), at.call(0.0038, -0.0062, true), rim,
			Vector3(minf(rim.x, w * 0.60), rim.y, rim.z), Vector3(minf(rim.x, w * 0.46), rim.y + mid, rim.z), Vector3(0, rim.y + mid * 1.1, rim.z)])
		if f.fork > 0.0:      # the middle of the tail pulled forward
			var deep: float = f.fork * smoothstep(f.tail - f.fork * 2.2, f.tail, z)
			for k in r.size(): r[k].z -= deep * maxf(0.0, 1.0 - r[k].x / f.wide.z)
		for k in range(10, 0, -1): r.append(r[k] * Vector3(-1, 1, 1))
		rings.append(r); wide.append(w)
	s.skin(rings, PackedInt32Array([BASE, STEEL, STEEL, WALL, WALL, STEEL, WALL, DECK, DECK, DECK, DECK, DECK, DECK, DECK, DECK, WALL, STEEL, WALL, WALL, STEEL, STEEL, BASE]), false, wide)

# ---- the binding. Heights are above the topsheet
static func _at(x: float, y: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, TOP + y, z))
static func _poly(p: Array, r: Variant, n := 3) -> PackedVector2Array:      # one half of an outline (x, z) from end to end, the other half is its mirror image
	var o := PackedVector2Array()
	for q in p: o.append(Vector2(q[0], q[1]))
	for i in range(p.size() - 1, -1, -1): o.append(Vector2(-p[i][0], p[i][1]))
	return Shape.soft(o, r, n)
static func _flank(p: Array, r: float, x0: float, x1: float, s: Shape, bevel: float, mat_: int) -> void:   # a side view (z, height), cut out of a sheet from x0 to x1
	var o := PackedVector2Array()
	for q in p: o.append(Vector2(q[0], q[1]))
	s.plate(Shape.soft(o, r), Transform3D(Basis(Vector3.BACK, Vector3.RIGHT * signf(x1 - x0), Vector3.UP), Vector3(x0, TOP, 0)), absf(x1 - x0), bevel, mat_, true)

static func _toe(s: Shape) -> void:
	s.pivot = -0.29; var on := Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0))
	s.plate(_poly([[0.036, -0.440], [0.053, -0.345], [0.053, -0.160]], 0.022), _at(0, -0.004, 0), 0.015, 0.003, DARK)
	s.plate(_poly([[0.040, -0.222], [0.040, -0.172]], 0.006, 2), _at(0, 0.011, 0), 0.006, 0.0015, PALE)
	s.hull([[-0.230, 0.011, 0.064, 0.040, 0.029, 0.012], [-0.258, 0.010, 0.080, 0.050, 0.034, 0.014], [-0.300, 0.010, 0.079, 0.055, 0.033, 0.016], [-0.345, 0.010, 0.059, 0.049, 0.027, 0.014], [-0.390, 0.010, 0.035, 0.037, 0.021, 0.010], [-0.420, 0.010, 0.022, 0.024, 0.015, 0.005]], DARK, on)
	s.hull([[-0.246, 0.060, 0.083, 0.029, 0.021, 0.007], [-0.272, 0.066, 0.089, 0.033, 0.024, 0.008], [-0.308, 0.060, 0.084, 0.031, 0.022, 0.008], [-0.350, 0.042, 0.063, 0.024, 0.016, 0.007], [-0.380, 0.030, 0.047, 0.016, 0.010, 0.005]], PALE, on)
	for e in [1.0, -1.0]:
		s.side *= e
		var wing := PackedVector2Array()
		for q in [[0.030, -0.292], [0.056, -0.272], [0.071, -0.230], [0.071, -0.184], [0.063, -0.178], [0.057, -0.216], [0.044, -0.240], [0.028, -0.250]]: wing.append(Vector2(q[0], q[1]))
		s.plate(Shape.soft(wing, 0.010, 2), _at(0, 0.024, 0), 0.030, 0.005, DARK, true)
		_flank([[-0.262, 0.018], [-0.300, 0.018], [-0.352, 0.030], [-0.322, 0.044], [-0.278, 0.050]], 0.007, 0.040, 0.0555, s, 0.003, ACCENT)
		s.disc(_at(0.030, 0.010, -0.398), 0.0065, 0.003, METAL, 10, 0.001)
		s.side *= e
	s.disc(Transform3D(Basis(Vector3.RIGHT, -0.44), Vector3(0, TOP + 0.0705, -0.331)), 0.0115, 0.004, METAL, 16, 0.0015, DARK)

static func _heel(s: Shape) -> void:
	s.pivot = 0.30; var on := Transform3D(Basis.IDENTITY, Vector3(0, TOP, 0))
	s.plate(_poly([[0.047, 0.150], [0.047, 0.445], [0.031, 0.505]], 0.018), _at(0, -0.004, 0), 0.016, 0.003, DARK)
	s.plate(_poly([[0.0135, 0.385], [0.0135, 0.494]], 0.004, 1), _at(0, 0.0115, 0), 0.002, 0.0005, METAL)
	for i in 6: s.plate(_poly([[0.0075, 0.4305 + i * 0.0105], [0.0075, 0.4350 + i * 0.0105]], 0.0, 1), _at(0, 0.0125, 0), 0.0014, 0.0003, DARK)
	_flank([[0.226, 0.008], [0.222, 0.040], [0.230, 0.076], [0.262, 0.100], [0.306, 0.104], [0.350, 0.080], [0.392, 0.040], [0.404, 0.008]], 0.014, -0.039, 0.039, s, 0.006, DARK)
	s.hull([[0.258, 0.040, 0.084, 0.044, 0.037, 0.012], [0.226, 0.040, 0.082, 0.052, 0.045, 0.014], [0.198, 0.044, 0.070, 0.048, 0.043, 0.010]], DARK, on)
	s.hull([[0.236, 0.084, 0.101, 0.022, 0.016, 0.006], [0.280, 0.093, 0.118, 0.029, 0.022, 0.009], [0.335, 0.097, 0.121, 0.029, 0.022, 0.009], [0.395, 0.102, 0.120, 0.030, 0.025, 0.007], [0.436, 0.109, 0.124, 0.037, 0.034, 0.006], [0.452, 0.112, 0.126, 0.039, 0.036, 0.006]], PALE, on)
	s.hull([[0.448, 0.1105, 0.1275, 0.0405, 0.0375, 0.006], [0.470, 0.116, 0.1325, 0.0395, 0.0365, 0.006], [0.486, 0.122, 0.135, 0.033, 0.031, 0.005]], ACCENT, on)
	s.plate(_poly([[0.013, 0.314], [0.017, 0.390]], 0.008, 2), _at(0, 0.1195, 0), 0.0022, 0.0008, DARK)
	s.tube([Vector3(0, TOP + 0.044, 0.36), Vector3(0, TOP + 0.044, 0.418)], 0.0155, METAL, 12); s.disc(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, TOP + 0.044, 0.418)), 0.011, 0.004, DARK, 12, 0.001)
	for e in [1.0, -1.0]:
		s.side *= e
		_flank([[0.262, 0.014], [0.248, 0.052], [0.286, 0.060], [0.330, 0.046], [0.372, 0.014]], 0.007, 0.036, 0.0445, s, 0.0025, ACCENT)
		var pin := Transform3D(Basis(Vector3.UP, Vector3.RIGHT, Vector3.FORWARD), Vector3(0.037, TOP + 0.076, 0.300)); s.disc(pin, 0.0165, 0.010, METAL, 18, 0.002); s.disc(pin.translated(Vector3(0.009, 0, 0)), 0.0075, 0.003, DARK, 10, 0.001)
		# the brake, its arms folded along the ski
		s.tube([Vector3(0.036, TOP + 0.018, 0.135), Vector3(0.072, TOP + 0.018, 0.140), Vector3(0.088, TOP + 0.017, 0.156), Vector3(0.0935, TOP + 0.015, 0.185), Vector3(0.0945, TOP + 0.009, 0.345)], 0.0046, METAL, 8)
		s.hull([[0.318, 0.001, 0.017, 0.0070, 0.0055, 0.003], [0.350, -0.002, 0.022, 0.0085, 0.0065, 0.004], [0.395, -0.004, 0.026, 0.0085, 0.0065, 0.004], [0.420, 0.004, 0.030, 0.0065, 0.0050, 0.003]], DARK, on.translated(Vector3(0.0945, 0, 0)), 2, 0.002)
		s.side *= e
	s.plate(_poly([[0.041, 0.118], [0.041, 0.205]], 0.008, 2), _at(0, 0.011, 0), 0.007, 0.002, PALE)

static func _plate(s: Shape) -> void:      # what is left open between the two: nothing holds the bean, it floats above this
	s.pivot = 0.0
	s.plate(_poly([[0.050, -0.172], [0.046, -0.060], [0.046, 0.030], [0.050, 0.150]], 0.012), _at(0, -0.004, 0), 0.0165, 0.002, METAL)
	for q in [[-0.158, -0.082], [0.040, 0.110]]:      # ribbed pads
		s.plate(_poly([[0.036, q[0]], [0.036, q[1]]], 0.008), _at(0, 0.0120, 0), 0.0050, 0.0012, RUBBER)
		for i in 5: var z: float = lerpf(q[0] + 0.012, q[1] - 0.012, i / 4.0); s.plate(_poly([[0.029, z - 0.0028], [0.029, z + 0.0028]], 0.0, 1), _at(0, 0.0165, 0), 0.0022, 0.0009, DARK)
	s.plate(_poly([[0.007, -0.062], [0.007, 0.020]], 0.0065, 3), _at(0, 0.0122, 0), 0.0008, 0.0003, DARK)
	for e in [1.0, -1.0]:
		s.side *= e; s.plate(Shape.soft(PackedVector2Array([Vector2(0.019, -0.058), Vector2(0.033, -0.050), Vector2(0.033, 0.008), Vector2(0.019, 0.016)]), 0.005, 2), _at(0, 0.0122, 0), 0.0008, 0.0003, DARK)
		for z in [-0.071, 0.029]: s.disc(_at(0.033, 0.0120, z), 0.0055, 0.0025, METAL, 10, 0.001, DARK)
		s.side *= e

static func _build(side_: float, f: Dictionary) -> ArrayMesh:
	var s := Shape.new(); s.side = side_ if side_ != 0.0 else 1.0; _body(s, f); s.shade = Vector2(TOP - 0.01, TOP + 0.075)
	if side_ == 0.0: Board.bindings(s)
	else: _toe(s); _plate(s); _heel(s)
	return s.mesh()
