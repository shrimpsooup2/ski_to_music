class_name World
extends Node3D
## Builds the realistic half of the game from a Track: terrain, forest, cave, props, sky and light.

signal progress(f: float)

const FACE := {   # cross-section outside the piste edge: [distance out, height], same point count for each type
	Track.FOREST: [[0.0,0.0],[0.5,0.25],[1.0,0.55],[1.6,0.8],[2.4,1.0],[3.4,1.2],[5.0,1.5],[8.0,2.2],[14.0,4.0],[24.0,7.5],[42.0,14.0],[75.0,25.0],[130.0,40.0]],
	Track.CANYON: [[0.0,0.0],[0.25,0.9],[0.5,2.6],[0.8,4.8],[1.5,6.6],[1.8,9.0],[2.3,11.5],[3.6,13.6],[6.5,15.5],[14.0,18.0],[32.0,23.0],[70.0,31.0],[130.0,42.0]],
	Track.CAVE: [[0.0,0.0],[0.5,0.1],[1.0,-0.2],[2.0,-0.9],[4.0,-1.0],[7.0,-0.7],[11.5,1.0],[15.0,9.0],[18.0,19.0],[26.0,25.0],[42.0,29.0],[75.0,34.0],[130.0,42.0]],   # only what is behind the ice, see ice_cave.gd
	Track.RIDGE: [[0.0,0.0],[0.5,-0.4],[1.1,-2.2],[2.0,-6.0],[3.2,-12.0],[5.0,-21.0],[8.0,-34.0],[13.0,-52.0],[22.0,-78.0],[36.0,-110.0],[60.0,-150.0],[95.0,-190.0],[140.0,-230.0]],
}
const LIFT := Mountains.LIFT
const FLOOR := [-1.0, -0.94, -0.87, -0.78, -0.67, -0.55, -0.44, -0.33, -0.22, -0.11, 0.0, 0.11, 0.22, 0.33, 0.44, 0.55, 0.67, 0.78, 0.87, 0.94, 1.0]
const SIGNS := ["", "", "duck", "", "", ""]   # one of them is not taking this seriously


var track: Track
var rng := RandomNumberGenerator.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var backdrop := Node3D.new()
var props := {}                 ## obstacle index -> node, for things that get smashed
var mats := {}
var sky_mat: ShaderMaterial; var clouds := CloudSea.new(); var mountains := Mountains.new(); var weather := Weather.new(); var terrain_mat: ShaderMaterial
var sky_now := {}
var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
var things := Things.new()
var flash := 0.0          ## lightning, 0..1, set by weather
var _tex := {}
var caves: Array[IceCave] = []
var _pair := ["", ""]

func tex(n: String) -> Texture2D:
	if not _tex.has(n): _tex[n] = load("res://assets/tex/" + n)
	return _tex[n]
func shader(n: String, p := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % n)
	for k in p: m.set_shader_parameter(k, p[k])
	return m

func pos(s: float, x: float, up := 0.0) -> Vector3: return Vector3(x, track.surface(s, x) + up, -s)

func build(tr: Track) -> void:
	track = tr; rng.seed = 11; caves = IceCave.find(self)
	var no := tex("noise.png")
	terrain_mat = shader("terrain", {"noise": no, "snow_n": tex("snow_n.jpg"), "rock_a": tex("rock.jpg"), "rock_n": tex("rock_n.jpg"), "cup": tex("scallop.jpg")})
	mats.rock = shader("rock", {"noise": no, "rock_a": tex("crag.jpg"), "rock_n": tex("crag_n.jpg")})
	mats.tree = shader("tree", {"tex": tex("branch.png"), "bark": tex("bark.jpg")})
	mats.ice = shader("ice", {"noise": no})
	mats.pad = shader("pad")
	mats.snow = _std(Color(0.92, 0.95, 1.0), 0.8)
	mats.wood = _std(Color(1, 1, 1), 0.9); mats.wood.albedo_texture = tex("bark.jpg"); mats.wood.uv1_scale = Vector3(1, 6, 1)
	mats.black = _std(Color(0.04, 0.04, 0.05), 0.5); mats.steel = _std(Color(0.33, 0.35, 0.38), 0.45); mats.steel.metallic = 0.7; mats.net = shader("net"); mats.netpole = _std(Color(0.85, 0.75, 0.10), 0.5); mats.orange = _std(Color(1.0, 0.36, 0.05), 0.6)
	mats.dye = _std(Color(0.05, 0.22, 0.75, 0.75), 0.9); mats.dye.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mats.dye.cull_mode = BaseMaterial3D.CULL_DISABLED
	_atmosphere()
	var t0 := Time.get_ticks_msec(); await _terrain(); var t1 := Time.get_ticks_msec()
	for c in caves: add_child(c); c.build()
	await _step(0.62)
	_forest(); await _step(0.86); var t2 := Time.get_ticks_msec()
	_props(); await _step(1.0)
	print_verbose("built: terrain %d ms, forest %d ms, props %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])

func _step(f: float) -> void:
	progress.emit(f); await get_tree().process_frame

func _std(c: Color, r: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic_specular = 0.25; return m

# ------------------------------------------------------------------ terrain
var _fn: FastNoiseLite
var _ridges := []
func _nz(a: float, b: float) -> float:   # smooth noise, roughly -1..1
	if not _fn: _fn = FastNoiseLite.new(); _fn.seed = 3; _fn.noise_type = FastNoiseLite.TYPE_VALUE; _fn.frequency = 1.0; _fn.fractal_type = FastNoiseLite.FRACTAL_NONE
	return _fn.get_noise_2d(a, b)

## 1 on the exposed ridge, easing to 0 a couple of hundred metres away: nearby land falls off into the clouds
func exposed(s: float) -> float:
	if _ridges.is_empty():
		var on := false; var q := 0.0
		while q < track.length:
			var w := track.weight(Track.RIDGE, q) > 0.5
			if w and not on: _ridges.append([q, q])
			if w: _ridges[-1][1] = q
			on = w; q += 2.0
	var d := 1e9
	for r in _ridges: d = minf(d, maxf(0.0, maxf(r[0] - s, s - r[1])))
	return smoothstep(260.0, 10.0, d)
func _shoulder(y: float, d: float, ex: float) -> float:
	return lerpf(y, -d * 0.95 - 4.0 + _fn.get_noise_2d(d * 0.06, ex * 5.0) * 6.0, ex * smoothstep(9.0, 30.0, d)) if ex > 0.01 and d > 9.0 else y

## What the land is made of d metres outside the edge: forest, canyon, cave, ridge. Next to a ridge the far parts are still ridge, so the hill comes out of the clouds like the bow of a ship
func _made(s: float, d: float) -> Array:
	var w := [track.weight(0, s), track.weight(1, s), track.weight(2, s), track.weight(3, s)]
	if w[3] > 0.999 or d < 1.0: return w
	var r := maxf(w[3], maxf(track.weight(3, s - d * 1.1), track.weight(3, s + d * 1.1))); var k: float = (1.0 - r) / (1.0 - w[3])
	return [w[0] * k, w[1] * k, w[2] * k, r]
func outside(s: float, side: float, d: float) -> Vector2:   ## (extra x, height above piste) d metres outside the edge
	var y := 0.0; var made := _made(s, d)
	for k in 4:
		var w: float = made[k]
		if w < 0.001: continue
		var f: Array = FACE[k]; var h: float = f[-1][1]
		for i in range(1, f.size()):
			if d < f[i][0]: h = lerpf(f[i-1][1], f[i][1], (d - f[i-1][0]) / maxf(0.01, f[i][0] - f[i-1][0])); break
		y += w * h
	return Vector2(d, track.eased(s) * smoothstep(1.5, 16.0, d) + _shoulder(y + _nz(s * 0.045, d * 0.05 + side * 7.0) * minf(d, 40.0) * 0.11, d, exposed(s)))

func in_sun(p: Vector3, sun: Vector3) -> bool:   ## can this spot see the sun past the walls of the valley?
	if track.weight(Track.CAVE, -p.z) > 0.6: return false
	var d := 2.0
	while d < 110.0:
		var q := p + sun * d; var s := clampf(-q.z, 0.0, track.length - 1.0); var o := q.x - track.center(s); var out := absf(o) - track.half(s)
		if q.y < track.floor_y(s) + (outside(s, signf(o), out).y if out > 0.0 else 0.0): return false
		d *= 1.32
	return true

## Where the columns of the piste go, as parts of the half width. They close up on the sides of a hole and the slope of a raised road, so that those stay sharp
var _cut := Vector2i.ZERO
func _columns(s: float, w: float) -> Array:
	var a: float; var b: float; var hi := track.hole_at(s); var pins := []; var last := FLOOR.size() - 1
	if s < 0.0: return FLOOR
	if hi >= 0:
		var h: Dictionary = track.holes[hi]; var e := track.hole_edges(h, s); a = e.x; b = e.y; var i := -1; var j := last + 1; var sharp := 0.10 / w
		if h.a > -0.99: i = 0; while i < last - 5 and FLOOR[i + 1] <= h.a: i += 1
		if h.b < 0.99: j = last; while j > 5 and FLOOR[j - 1] >= h.b: j -= 1
		if j - i < 5: j = mini(last, i + 5); i = mini(i, j - 5)
		_cut = Vector2i(i, j)
		if i >= 0: pins.append_array([[i, a], [i + 1, minf(a + sharp, (a + b) * 0.5)], [i + 2, minf(a + sharp * 2.0, (a + b) * 0.5)]])
		if j <= last: pins.append_array([[j - 2, maxf(b - sharp * 2.0, (a + b) * 0.5)], [j - 1, maxf(b - sharp, (a + b) * 0.5)], [j, b]])
	elif track._at(track.deck[0], s) > 0.0:
		var g: float = track.deck[2][int(s / Track.STEP)]; var x: float = track.deck[1][int(s / Track.STEP)]; a = x - Track.SIDE * (0.8 if g > 0.0 else 0.3) / w; b = x + Track.SIDE * (0.3 if g > 0.0 else 0.8) / w
		var i := 0; while i < last - 4 and FLOOR[i + 1] <= a: i += 1
		pins = [[i, a], [i + 3, b]]
	if pins.is_empty(): return FLOOR
	if pins[0][0] > 0: pins.push_front([0, -1.0])
	if pins[-1][0] < last: pins.push_back([last, 1.0])
	var out := []; out.resize(last + 1); var k := 0
	for i in last + 1:
		while k < pins.size() - 2 and i > pins[k + 1][0]: k += 1
		if i < pins[0][0]: out[i] = pins[0][1]; continue
		if i > pins[-1][0]: out[i] = pins[-1][1]; continue
		var f0: float = FLOOR[pins[k][0]]; var f1: float = FLOOR[pins[k + 1][0]]; out[i] = lerpf(pins[k][1], pins[k + 1][1], clampf((FLOOR[i] - f0) / (f1 - f0), 0.0, 1.0))
	return out

func _terrain() -> void:
	# rows line up exactly with ramp lips and crevasse edges so they stay razor sharp
	var rows: Array[float] = []
	var s := 0.0
	s = -90.0
	while s < track.length - 1.0: rows.append(s); s += 1.4
	for k in track.kickers: rows.append(k.s - 0.05); rows.append(k.s + 0.22)
	for g in track.gaps: rows.append_array([g.s - 0.12, g.s + 0.04, g.s + 0.12, g.s1 - 0.12, g.s1 - 0.04, g.s1 + 0.12])
	for k in track.kickers: if k.has("ledge"): rows.append_array([k.s, k.s + Track.STEP])
	for h in track.holes:
		rows.append_array([h.s - 0.04, h.s + 0.04, h.s1 - 0.04, h.s1 + 0.04])
		if not h.sheer: for i in range(1, int(h.ease / 0.4)): rows.append_array([h.s + i * 0.4, h.s1 - i * 0.4])      # the ends curve quickly
	rows.sort()
	var pts: int = FACE[0].size(); var cols := FLOOR.size() + (pts - 1) * 2
	var P := PackedVector3Array(); P.resize(rows.size() * cols)
	var C := PackedColorArray(); C.resize(P.size()); var UVs := PackedVector2Array(); UVs.resize(P.size())
	var L := PackedVector2Array(); L.resize(P.size())   # light in the caves; in a crevasse x is how much still reaches down there
	for r in rows.size():
		s = rows[r]; var cave: IceCave = null
		for q in caves: if s > q.s0 - 60.0 and s < q.s1 + 40.0: cave = q
		var c := track.center(s); var w := track.half(s); var deep := 0.0
		var sink := 0.0      # in a ridge the ground does not end in a wall, it drops off steeper and steeper
		for g in track.gaps: if s > g.s and s < g.s1: var e := minf(s - g.s, g.s1 - s); sink = minf(150.0, 1.0 + e * 1.8 + e * e * 0.16); deep = 48.0 if s > g.s + 0.08 and s < g.s1 - 0.08 else 0.7   # a snow lip, then sheer ice
		var wt := _made(s, 0.0); var core: float = wt[3]
		var ez := exposed(s); var ease := track.eased(s)
		var at := _columns(s, w); var hi := track.hole_at(s) if s > 0.0 else -1; var h0 := -9; var h1 := -9; var pit := 0.0      # h0, h1: the columns on the two sides of a crevasse that takes only part of the piste
		if hi >= 0 and deep == 0.0: h0 = _cut.x; h1 = _cut.y; var he := track.hole_edges(track.holes[hi], s); pit = 48.0 * smoothstep(0.0, 0.25, (he.y - he.x) * w) if s > track.holes[hi].s and s < track.holes[hi].s1 else 0.0
		for q in cols:
			var i := r * cols + q; var x: float; var y: float; var groom := 0.0; var down := 0.0
			var fi := q - (pts - 1)
			if fi >= 0 and fi < FLOOR.size():
				x = c + at[fi] * w; y = track.surface(s, x) - (lerpf(deep, sink, core) + core * minf(sink * 0.22, 5.0) * _nz(s * 0.33, fi * 1.3) if deep > 0.7 else deep)
				groom = smoothstep(1.0, 0.86, absf(FLOOR[fi])) * smoothstep(1.3, 0.5, absf(track.tilt(s, x))) if deep == 0.0 else 0.0
				if fi > h0 and fi < h1: down = pit if fi > h0 + 1 and fi < h1 - 1 else minf(pit, 0.7); y -= down; groom = 0.0
			else:
				var side := -1.0 if fi < 0 else 1.0
				var j := -fi if fi < 0 else fi - FLOOR.size() + 1
				var ex := 0.0; y = 0.0; wt = _made(s, FACE[Track.FOREST][j][0])
				for k in 4: ex += wt[k] * FACE[k][j][0]; y += wt[k] * FACE[k][j][1]
				var rough: float = (wt[1] + wt[2] * 0.5 + wt[3] * 0.8) * clampf(j * 0.35, 0.0, 1.0) * (1.0 - smoothstep(6.0, 9.0, j))
				ex += maxf(0.0, rough * (0.75 * _nz(s * 0.31, j * 1.7 + side * 9.0) + 0.55 * _nz(s * 0.9, j * 2.9 + side * 5.0) + 0.55)) * (1.0 + j * 0.12)
				y += rough * _nz(s * 0.23, j * 0.9 + side * 13.0) * 0.7 + _nz(s * 0.045, ex * 0.05 + side * 7.0) * minf(ex, 40.0) * 0.11 + wt[3] * smoothstep(4.0, 30.0, ex) * (_nz(s * 0.028, j * 0.8 + side * 3.0) * 20.0 + _nz(s * 0.09, j * 1.3) * 7.0)
				if wt[3] < 0.95: y = _shoulder(y, ex, ez * (1.0 - wt[3]))
				x = c + side * (w + ex)
				y += track.surface(s, c + side * w) + ease * smoothstep(1.5, 16.0, ex)
				if pit > 0.0 and j < 3 and (h0 < 0 if fi < 0 else h1 > FLOOR.size() - 1): down = pit * (1.0 - j / 3.0); y -= down
				if deep > 0.0: y -= lerpf(deep * maxf(0.0, 1.0 - j / 3.0), sink + minf(sink * 0.22, 5.0) * _nz(s * 0.33, j * 1.3 + side * 20.0), core)      # a gap in a ridge goes all the way down into the clouds
			P[i] = Vector3(x, y, -s); UVs[i] = Vector2(x - c, s)
			L[i] = cave.floor_light(s, x, y) if cave else Vector2.ZERO; var ice: float = wt[2]
			if deep > 0.0:   # crevasse: ice up to a little above the lip, then whatever the walls are made of
				var over := maxi(0, maxi(-fi, fi - FLOOR.size() + 1)); L[i].x = 1.0 - deep * maxf(0.0, 1.0 - over / 3.0) / 48.0; ice = maxf(ice, (1.0 - smoothstep(2.0, 5.5, over)) * (1.0 - wt[3]))      # a ridge is rock all the way down
			if fi >= 0 and fi < FLOOR.size() and s > 0.0 and track._at(track.deck[0], s) > 0.4: var bare := smoothstep(0.7, 1.3, absf(track.tilt(s, x))); if bare > 0.0: ice = maxf(ice, bare); L[i].x = lerpf(L[i].x, 1.0, bare)      # the side of a raised road is cut ice
			if pit > 0.0 and fi >= h0 and fi <= h1 or down > 0.0: L[i].x = 1.0 - down / 48.0; ice = 1.0
			C[i] = Color(groom, wt[1], ice, wt[3])
		if r % 500 == 499: await _step(0.45 * r / rows.size())
	var N := PackedVector3Array(); N.resize(P.size())
	for r in rows.size():
		for q in cols:
			var a := P[mini(r + 1, rows.size() - 1) * cols + q] - P[maxi(r - 1, 0) * cols + q]
			var b := P[r * cols + mini(q + 1, cols - 1)] - P[r * cols + maxi(q - 1, 0)]
			N[r * cols + q] = b.cross(a).normalized()
	await _step(0.5)
	var step := 90
	for r0 in range(0, rows.size() - 1, step):
		var r1 := mini(r0 + step, rows.size() - 1)
		var ix := PackedInt32Array()
		for r in r1 - r0:
			for q in cols - 1:
				var a := r * cols + q
				ix.append_array([a, a + cols, a + 1, a + 1, a + cols, a + cols + 1])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = P.slice(r0 * cols, (r1 + 1) * cols); arr[Mesh.ARRAY_NORMAL] = N.slice(r0 * cols, (r1 + 1) * cols)
		arr[Mesh.ARRAY_COLOR] = C.slice(r0 * cols, (r1 + 1) * cols); arr[Mesh.ARRAY_TEX_UV] = UVs.slice(r0 * cols, (r1 + 1) * cols); arr[Mesh.ARRAY_TEX_UV2] = L.slice(r0 * cols, (r1 + 1) * cols); arr[Mesh.ARRAY_INDEX] = ix
		_mesh(arr, terrain_mat).visibility_range_end = 1400.0   # the air hides everything past that

func _mesh(arr: Array, mat: Material, shadow := true) -> MeshInstance3D:
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = m
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); return mi

func _multi(mesh: Mesh, mat: Material, xf: Array, vis_end: float, shadow := true, vis_begin := 0.0, only_shadow := false, chunk := 110.0) -> void:
	if xf.is_empty(): return
	var by := {}
	for t in xf:
		var k := int(-t.origin.z / chunk)
		if not by.has(k): by[k] = []
		by[k].append(t)
	for k in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = by[k].size()
		var o: Vector3 = by[k][0].origin
		for i in by[k].size(): var t: Transform3D = by[k][i]; t.origin -= o; mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = o
		if vis_end > 0: mi.visibility_range_end = vis_end
		if vis_begin > 0: mi.visibility_range_begin = vis_begin
		if only_shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ------------------------------------------------------------------ forest
func conifer(sd: int, whorls: int, per: int, lite := false) -> ArrayMesh:   # lite: same tree in a fifth of the triangles, for far away and for shadows
	var r := RandomNumberGenerator.new(); r.seed = sd
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v := func(p: Vector3, uv: Vector2, n: Vector3, bark: float, lit: float) -> void:
		st.set_color(Color(bark, lit, 0)); st.set_uv(uv); st.set_normal(n); st.add_vertex(p)
	for i in 6:   # trunk, unit height tree
		var a := i / 6.0 * TAU; var b := (i + 1) / 6.0 * TAU
		var pa := Vector3(cos(a), 0, sin(a)); var pb := Vector3(cos(b), 0, sin(b)); var tip := Vector3(0, 0.95, 0)
		v.call(pa * 0.022 - Vector3(0, 0.12, 0), Vector2(i / 3.0, 0), pa, 1.0, 1.0); v.call(tip, Vector2(i / 3.0, 1), pa, 1.0, 1.0); v.call(pb * 0.022 - Vector3(0, 0.12, 0), Vector2((i + 1) / 3.0, 0), pb, 1.0, 1.0)
	for w in whorls:
		var f := w / float(whorls - 1)
		var y := lerpf(0.09, 0.965, pow(f, 0.92)); var L := lerpf(0.285, 0.045, pow(f, 0.80))
		for k in per if f < 0.85 else 4:
			var ang := (k + r.randf_range(-0.25, 0.25)) / per * TAU + w * 2.4; var len := L * r.randf_range(0.78, 1.12)
			var out := Vector3(cos(ang), 0, sin(ang)); var side := Vector3(-out.z, 0, out.x)
			var rise := lerpf(-0.10, 0.75, f * f); var wd := len * (0.74 if lite else 0.50); var y0 := y + r.randf_range(-0.012, 0.012)
			var a := Vector3(0, y0, 0); var m := a + out * len * 0.55 + Vector3(0, (rise * 0.55 - 0.02) * len, 0); var e := a + out * len + Vector3(0, (rise - 0.34) * len, 0)
			for sg in [-1.0, 1.0]:   # folded down along the stem so it reads from the side too
				var fold: Vector3 = side * sg * wd + Vector3(0, -wd * 0.62, 0)
				var n: Vector3 = (Vector3.UP * 0.9 + out * 0.55 + side * sg * 0.35).normalized()
				var q := [[a, 0.0, 0.5, 0.25], [a + fold * 0.7, 0.0, 0.5 + sg * 0.5, 0.2], [m, 0.55, 0.5, 0.75], [m + fold, 0.55, 0.5 + sg * 0.5, 0.65], [e, 1.0, 0.5, 1.0], [e + fold * 0.55, 1.0, 0.5 + sg * 0.5, 1.0]]
				for t in ([[0, 1, 4], [4, 1, 5]] if lite else [[0, 1, 2], [2, 1, 3], [2, 3, 4], [4, 3, 5]]):
					for c in t: v.call(q[c][0], Vector2(q[c][1], q[c][2]), n, 0.0, q[c][3])
	st.index(); return st.commit()

func _tree_at(s: float, side: float, d: float, h: float) -> Transform3D:
	var o := outside(s, side, d); var x: float = track.center(s) + side * (track.half(s) + o.x)
	var y: float = track.surface(s, track.center(s) + side * track.half(s)) + o.y
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * rng.randf_range(0.9, 1.15), h, h * rng.randf_range(0.9, 1.15))), Vector3(x, y - 0.25, -s))

func _forest() -> void:
	var near := [[], [], []]; var far := [[], []]; var stones := [[], [], []]
	var s := -80.0
	while s < track.length - 8.0:
		var fo := track.weight(Track.FOREST, s); var pl := maxf(track.weight(Track.CANYON, s), track.weight(Track.CAVE, s)); var ri := track.weight(Track.RIDGE, s)
		for side: float in [-1.0, 1.0]:
			if fo > 0.7:
				if rng.randf() < 0.85: near[rng.randi() % 3].append(_tree_at(s + rng.randf() * 3.0, side, rng.randf_range(1.5, 3.4), rng.randf_range(6.5, 11.5)))
				if rng.randf() < 0.8: near[rng.randi() % 3].append(_tree_at(s + rng.randf() * 3.0, side, rng.randf_range(4.0, 9.0), rng.randf_range(8.0, 14.0)))
				for i in 3: far[rng.randi() % 2].append(_tree_at(s + rng.randf() * 3.5, side, 9.0 + pow(rng.randf(), 1.5) * 75.0, rng.randf_range(8.0, 16.0)))
				if exposed(s) > 0.05: for i in 5: far[rng.randi() % 2].append(_tree_at(s + rng.randf() * 3.5, side, rng.randf_range(60.0, 128.0), rng.randf_range(8.0, 17.0)))      # these flanks you see from far away, across the clouds
				if rng.randf() < 0.14: stones[rng.randi() % 3].append(_stone(s, side, rng.randf_range(1.6, 4.0), rng.randf_range(0.6, 1.5)))
			elif pl > 0.7:
				if rng.randf() < 0.5 and track.weight(Track.CAVE, s) < 0.3: near[rng.randi() % 3].append(_tree_at(s + rng.randf() * 3.0, side, rng.randf_range(5.5, 14.0), rng.randf_range(6.0, 11.0)))
				var tr := _tree_at(s + rng.randf() * 3.5, side, 12.0 + pow(rng.randf(), 1.5) * 60.0, rng.randf_range(7.0, 14.0)); var to := rng.randi() % 2
				if track.weight(Track.CAVE, s) < 0.3: far[to].append(tr)   # nothing grows on a glacier
				if rng.randf() < 0.10 and track.weight(Track.CAVE, s) < 0.1: stones[rng.randi() % 3].append(_stone(s, side, rng.randf_range(0.7, 1.2), rng.randf_range(0.5, 1.1)))
			elif ri > 0.7 and rng.randf() < 0.22 and not track.in_gap(s + 3.0) and not track.in_gap(s - 3.0): stones[rng.randi() % 3].append(_stone(s, side, rng.randf_range(0.8, 3.0), rng.randf_range(0.9, 2.4)))
		s += 3.6
	for k in track.kickers: if k.has("ledge"):      # bands of rock where the mountain breaks off
		var hd := track.floor_y(k.s) - track.floor_y(k.s + 0.5)
		for side: float in [-1.0, 1.0]:
			for i in 7: var d := rng.randf_range(0.3, 1.2) + i * 1.5; var rad := rng.randf_range(0.8, 1.3) * clampf(hd * 0.42, 0.9, 3.0); var q := _stone(k.s + 0.7, side, d + rad * 0.45, rad); q.origin.y = track.surface(k.s, track.center(k.s) + side * track.half(k.s)) + outside(k.s, side, d).y - rad * rng.randf_range(0.25, 0.7); stones[rng.randi() % 3].append(q)
			for i in 5: var rad := rng.randf_range(0.5, 0.8) * clampf(hd * 0.4, 0.8, 2.2); var u := side * track.half(k.s) * rng.randf_range(0.05, 1.0); stones[rng.randi() % 3].append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)).scaled(Vector3(1.3, 0.8, 0.7) * rad), Vector3(track.center(k.s) + u, track.surface(k.s, track.center(k.s) + u) - rad * 0.75 - 0.12, -k.s - rad * 0.25)))      # and under the lip, where you only see them from below or in passing
	for i in 3:
		var lite := conifer(i + 1, 12, 5, true)
		_multi(conifer(i + 1, 21, 6), mats.tree, near[i], 95.0, false, 0.0, false, 40.0); _multi(lite, mats.tree, near[i], 340.0, false, 95.0, false, 40.0); _multi(lite, mats.tree, near[i], 130.0, true, 0.0, true, 40.0)
	for i in 2: _multi(conifer(i + 9, 11, 5, true), mats.tree, far[i], 480.0, false)
	for i in 3: _multi(rock_mesh(i), mats.rock, stones[i], 260.0)

func rock_mesh(i: int) -> Mesh: return load("res://assets/models/%s.obj" % ["moon_rock_02", "moon_rock_03", "moon_rock_05", "rock_09"][i])

func _stone(s: float, side: float, d: float, r: float) -> Transform3D:
	var o := outside(s, side, d)
	return Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))).scaled(Vector3.ONE * r), Vector3(track.center(s) + side * (track.half(s) + d + r * 0.4), track.surface(s, track.center(s) + side * track.half(s)) + o.y + r * 0.1, -s))

# ------------------------------------------------------------------ things on the course
func _part(parent: Node3D, mesh: Mesh, mat: Material, p := Vector3.ZERO, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.material_override = mat; m.position = p; m.scale = sc; m.rotation = rot; parent.add_child(m); return m
func _node(s: float, x: float, up := 0.0) -> Node3D:
	var nd := Node3D.new(); nd.position = pos(s, x, up); add_child(nd); return nd
func _cyl(r0: float, r1: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r0; c.height = h; c.radial_segments = seg; c.rings = 2; return c

func _strip(s0: float, s1: float, mat: Material, up: float, inset := 0.4) -> void:   # a carpet that hugs the snow
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rn := maxi(1, int((s1 - s0) / 1.0)); const A := 21
	for r in rn + 1:
		var s := lerpf(s0, s1, r / float(rn)); var w := track.half(s) - inset
		for a in A:
			var x := track.center(s) + lerpf(-w, w, a / float(A - 1))
			st.set_uv(Vector2(a / float(A - 1), r / float(rn))); st.set_normal(Vector3.UP); st.add_vertex(pos(s, x, up))
	for r in rn: for a in A - 1:
		var i := r * A + a
		for k in [i, i + A, i + 1, i + 1, i + A, i + A + 1]: st.add_index(k)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func _rim(h: Dictionary) -> void:      # blue dye along both sides of a crevasse
	for z in 2:
		if (h.a if z == 0 else -h.b) < -0.99: continue
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rn := maxi(2, int((h.s1 - h.s) / 0.4)); var sg := -1.0 if z == 0 else 1.0
		for i in rn + 1:
			var s := lerpf(h.s + 0.1, h.s1 - 0.1, i / float(rn)); var x := track.center(s) + track.hole_edges(h, s)[z] * track.half(s)
			var bend := (track.hole_edges(h, s + 0.2)[z] - track.hole_edges(h, s - 0.2)[z]) * track.half(s) / 0.4; var out := Vector2(sg, -sg * bend).normalized()      # square to the edge, so the line keeps its width where it curves
			for a: float in [0.10, 0.42]: st.set_normal(Vector3.UP); st.set_uv(Vector2(a, s)); st.add_vertex(pos(s + out.y * a, x + out.x * a, 0.035))
		for i in rn: for k in [0, 2, 1, 1, 2, 3]: st.add_index(i * 2 + k)
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mats.dye; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

func snowman(big := 1.0) -> Node3D:
	var m := Node3D.new(); var sp := SphereMesh.new(); sp.radius = 0.5; sp.height = 1.0; sp.radial_segments = 20; sp.rings = 12
	_part(m, sp, mats.snow, Vector3(0, 0.42, 0), Vector3(1.25, 1.1, 1.25) * big); _part(m, sp, mats.snow, Vector3(0, 1.15, 0) * big, Vector3(0.92, 0.85, 0.92) * big); _part(m, sp, mats.snow, Vector3(0, 1.72, 0) * big, Vector3(0.66, 0.64, 0.66) * big)
	for e in [-1, 1]:
		_part(m, sp, mats.black, Vector3(e * 0.12, 1.80, 0.29) * big, Vector3.ONE * rng.randf_range(0.07, 0.13) * big)
		_part(m, _cyl(0.025, 0.012, 0.75, 5), mats.wood, Vector3(e * 0.68, 1.36, 0) * big, Vector3.ONE * big, Vector3(0, 0, -e * rng.randf_range(0.5, 1.2)))
	_part(m, _cyl(0.055, 0.0, 0.42, 8), mats.orange, Vector3(0, 1.70, 0.48) * big, Vector3.ONE * big, Vector3(PI / 2, 0, 0))
	for i in 5: var a := lerpf(-0.8, 0.8, i / 4.0); _part(m, sp, mats.black, Vector3(sin(a) * 0.17, 1.60 - cos(a) * 0.035, 0.30) * big, Vector3.ONE * 0.045 * big)
	if rng.randf() < 0.6: _part(m, _cyl(0.27, 0.27, 0.04, 14), mats.black, Vector3(0, 2.0, 0) * big, Vector3.ONE * big); _part(m, _cyl(0.17, 0.19, 0.32, 14), mats.black, Vector3(0, 2.16, 0) * big, Vector3.ONE * big)
	return m

func _banner(s: float, clear: float, text: String, col: Color, tall := 7.0) -> void:   # race banner on two posts. down arrows = go under
	var w := track.half(s) + 1.0; var nd := _node(s, track.center(s)); nd.position.y = track.floor_y(s) + track._at(track.kick, s)
	var vp := SubViewport.new(); vp.size = Vector2i(1536, int(1536 * tall / (w * 2.0))); vp.render_target_update_mode = SubViewport.UPDATE_ONCE; vp.disable_3d = true; var V := Vector2(vp.size)
	var bg := ColorRect.new(); bg.color = col; bg.size = V; vp.add_child(bg)
	for y in [0.0, V.y - 18.0]: var hem := ColorRect.new(); hem.color = Color(1, 1, 1, 0.92); hem.position = Vector2(0, y); hem.size = Vector2(V.x, 18); vp.add_child(hem)
	if text != "":
		var lb := Label.new(); var f := FontVariation.new(); f.base_font = preload("res://assets/fonts/Outfit.ttf"); f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}; f.spacing_glyph = -4
		lb.text = text; lb.add_theme_font_override("font", f); lb.add_theme_font_size_override("font_size", int(V.y * 0.52)); lb.add_theme_color_override("font_color", Color.WHITE); lb.size = V; lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; vp.add_child(lb)
	else:
		for i in 3:
			var c := Vector2(V.x * (0.5 + (i - 1) * 0.27), V.y * 0.5); var k := V.y * 0.17; var ln := Line2D.new(); ln.points = PackedVector2Array([c + Vector2(-k * 1.25, -k * 0.62), c + Vector2(0, k * 0.62), c + Vector2(k * 1.25, -k * 0.62)]); ln.width = V.y * 0.085; ln.default_color = Color.WHITE; ln.joint_mode = Line2D.LINE_JOINT_SHARP; ln.antialiased = true; vp.add_child(ln)
	nd.add_child(vp)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const A := 28; const B := 6   # cloth under tension: sags between the ties, ripples a little
	for r in B + 1: for a in A + 1:
		var u := a / float(A); var v := r / float(B); st.set_uv(Vector2(u, v)); st.add_vertex(Vector3((u - 0.5) * w * 2.0, clear + tall * (1.0 - v) - sin(u * PI) * 0.22 * (1.0 - v * 0.4), sin(u * 19.0 + v * 2.0) * 0.07 * sin(u * PI) + sin(u * PI) * v * 0.35))
	for r in B: for a in A:
		var i := r * (A + 1) + a
		for k in [i, i + 1, i + A + 1, i + 1, i + A + 2, i + A + 1]: st.add_index(k)
	st.generate_normals(); var mt := StandardMaterial3D.new(); mt.albedo_texture = vp.get_texture(); mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.roughness = 0.75; mt.backlight_enabled = true; mt.backlight = Color(0.35, 0.35, 0.35); mt.emission_enabled = true; mt.emission_texture = vp.get_texture(); mt.emission_energy_multiplier = 0.05; mats["cloth%d" % mats.size()] = mt
	_part(nd, st.commit(), mt)
	for e in [-1, 1]: _part(nd, _cyl(0.11, 0.09, clear + tall + 1.2, 12), mats.steel, Vector3(e * (w + 0.1), (clear + tall) / 2, 0)); _part(nd, _cyl(0.02, 0.02, clear + tall + 2.5, 5), mats.steel, Vector3(e * (w + 1.6), (clear + tall) * 0.48, 0.9), Vector3.ONE, Vector3(-0.12, 0, e * 0.25))

func _props() -> void:
	var sphere := SphereMesh.new(); sphere.radius = 1.0; sphere.height = 2.0; sphere.radial_segments = 12; sphere.rings = 8
	# piste markers: one pair per beat, so the course itself ticks past in time
	var poles := []; var tips := [[], []]; var pole := _cyl(0.035, 0.03, 1.9, 6); var tip := _cyl(0.05, 0.045, 0.45, 6)
	for b in range(1, int(track.data.last_beat) - 14):
		var s := track.dist(b)
		if track.in_gap(s): continue
		for e in [-1.0, 1.0]:
			var x: float = track.center(s) + e * (track.half(s) + 0.15); var p := pos(s, x)
			var ti := Basis(Vector3.BACK, -e * 0.06); poles.append(Transform3D(ti, p + Vector3(0, 0.8, 0))); tips[0 if b % 4 else 1].append(Transform3D(ti.scaled(Vector3.ONE * (1.0 if b % 4 else 1.7)), p + Vector3(e * 0.05, 1.7, 0)))
	_multi(pole, mats.black, poles, 200.0, false)
	for i in 2:
		var m := _std([Color(1.0, 0.30, 0.04), Color(0.05, 0.55, 1.0)][i], 0.5); m.emission_enabled = true; m.emission = m.albedo_color; m.emission_energy_multiplier = 1.0; mats["tip%d" % i] = m
		_multi(tip, m, tips[i], 260.0, false)
	for k in track.kickers: _strip(k.s - 0.65, k.s - 0.06, mats.dye, 0.035, 0.1); if not k.has("ledge"): _strip(k.s - k.len * 0.62, k.s - k.len * 0.62 + 0.35, mats.dye, 0.035, 0.1)
	for h in track.holes: _rim(h)
	for g in track.gaps: _strip(g.s - 0.8, g.s - 0.14, mats.dye, 0.035, 0.1); _strip(g.s1 + 0.14, g.s1 + 0.5, mats.dye, 0.035, 0.1)
	var stones := [[], [], [], []]; var sign_i := 0
	for o in track.obstacles:
		match o.t:
			"rock":
				var i := rng.randi() % 3
				stones[i].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.35, 1.75, 1.35)), pos(o.s, o.x, 0.45)))
			"fin":
				var z: float = o.s
				while z < o.s1 + 0.5: stones[2].append(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3) + PI * (rng.randi() % 2)).scaled(Vector3(0.95, 3.6 + rng.randf() * 1.3, 1.9)), pos(z, o.x, 1.7))); z += 2.1
			"tree":
				var m := _part(_node(o.s, o.x, -0.2), conifer(3, 21, 6), mats.tree); m.scale = Vector3(7.0, 10.5, 7.0)
			"pillar":
				IceCave.pillar(self, o)
			"log":
				var w := track.half(o.s) + 2.5; var nd := _node(o.s, track.center(o.s), 0.42)
				_part(nd, _cyl(0.5, 0.42, w * 2, 12), mats.wood, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2)); _part(nd, _cyl(0.42, 0.36, w * 1.7, 10), mats.snow, Vector3(0, 0.15, 0), Vector3(1, 1, 0.8), Vector3(0, 0, PI / 2))
				for i in 5: _part(nd, _cyl(0.07, 0.03, rng.randf_range(0.5, 1.0), 5), mats.wood, Vector3(rng.randf_range(-w, w) * 0.8, 0.1, 0.45), Vector3.ONE, Vector3(1.2, rng.randf_range(-0.5, 0.5), 0))
			"arch": _banner(o.s, o.clear, SIGNS[mini(sign_i, SIGNS.size() - 1)], Color(0.50, 0.055, 0.06)); sign_i += 1
			"finish":
				_banner(o.s, 5.0, "finish", Color(0.03, 0.05, 0.09), 3.6)
				var sm := snowman(1.1); var z: float = o.s + 34.0; sm.position = pos(z, track.center(z) + track.half(z) * 0.55); sm.rotation.y = -0.5; add_child(sm)   # the entire crowd
			"snowman": var sm := snowman(); sm.position = pos(o.s, o.x); sm.rotation.y = rng.randf_range(-0.4, 0.4); add_child(sm); props[o.i] = sm
			"pad": _strip(o.s - 1.0, o.s + 13.0, mats.pad, 0.07)
			"gate":
				var red := int(roundf(o.b)) % 2 == 0 if o.b > 100 else int(o.b / 4) % 2 == 1; var c := _std(Color(0.72, 0.05, 0.06) if red else Color(0.03, 0.16, 0.62), 0.6)
				for e in [-1.0, 1.0]:
					var nd := _node(o.s, track.center(o.s) + e * minf(track.half(o.s) - 1.0, 9.0)); var q := BoxMesh.new(); q.size = Vector3(0.75, 0.50, 0.02); _part(nd, q, c, Vector3(0, 1.45, 0))
					for f in [-0.375, 0.375]: _part(nd, _cyl(0.017, 0.015, 1.95, 8), c, Vector3(f, 0.85, 0))
	for i in 4: _multi(rock_mesh(i), mats.rock, stones[i], 0.0)
	add_child(things); things.build(self)
	_nets()

func _nets() -> void:   # orange B-net on the outside of the bends, like a real race hill
	for side: float in [-1.0, 1.0]:
		var run := []; var s := 40.0
		while s < track.dist(track.end_beat):
			var bend := (track.center_slope(s + 14.0) - track.center_slope(s - 14.0)) * side
			var ok := track.weight(Track.FOREST, s) > 0.85 and not track.in_gap(s) and bend < -0.10
			if ok: run.append(s)
			if (not ok or run.size() > 60) and run.size() > 0:
				if run.size() > 7: _net(run, side)
				run = []
			s += 1.2
func _net(run: Array, side: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var posts := []
	for i in run.size():
		var s: float = run[i]; var p := pos(s, track.center(s) + side * (track.half(s) + 0.9)); var sag := sin(i * 0.9) * 0.05
		st.set_uv(Vector2(s, 0)); st.add_vertex(p + Vector3(side * 0.05, 1.75 + sag, 0)); st.set_uv(Vector2(s, 1.75)); st.add_vertex(p + Vector3(0, -0.1, 0))
		if i % 3 == 0: posts.append(Transform3D(Basis(Vector3.BACK, -side * 0.10), p + Vector3(side * 0.05, 0.85, 0)))
	for i in run.size() - 1: for k in [0, 1, 2, 1, 3, 2]: st.add_index(i * 2 + k)
	st.generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mats.net; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); _multi(_cyl(0.022, 0.02, 2.0, 6), mats.netpole, posts, 170.0, false)

# ------------------------------------------------------------------ sky and light
func _atmosphere() -> void:
	var web := OS.has_feature("web")
	sun.shadow_enabled = true; sun.directional_shadow_max_distance = 110.0; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if web else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2; sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.4; add_child(sun)
	env.background_mode = Environment.BG_COLOR; env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX   # rolls off highlights like film, so sunlit snow keeps its texture
	env.fog_enabled = true; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.12
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_strength = 0.95; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.05; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if false else Environment.GLOW_BLEND_MODE_ADDITIVE
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true; env.ssao_radius = 1.6; env.ssao_intensity = 1.6; env.ssao_light_affect = 0.15
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); add_child(backdrop)
	sky_mat = shader("sky", {"noise": tex("noise.png")});
	var dome := SphereMesh.new(); dome.radius = 3800.0; dome.height = 7600.0; dome.radial_segments = 48; dome.rings = 32
	var d := _part(backdrop, dome, sky_mat); d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.sorting_offset = -4000.0
	backdrop.add_child(clouds)
	backdrop.add_child(mountains); weather.world = self; add_child(weather)

func sky_at(beat: float) -> Dictionary:
	var se: Array = track.data.sections; var i := 0
	while i < se.size() - 1 and se[i + 1].b <= beat: i += 1
	var a: Dictionary = Moods.SKY[se[i].sky]; var u := 0.0; var b := a
	if i < se.size() - 1 and se[i + 1].sky != se[i].sky:
		b = Moods.SKY[se[i + 1].sky]; var lead: float = se[i + 1].get("lead", 2.5 if "cave" in [se[i].sky, se[i + 1].sky] else 6.0)
		u = smoothstep(float(se[i + 1].b) - lead, float(se[i + 1].b), beat)
	var o := {"a": a, "b": b, "u": u, "a_name": se[i].sky, "b_name": se[mini(i + 1, se.size() - 1)].sky if u > 0.0 else se[i].sky}
	for k in a: if k not in ["tex", "rot"]: o[k] = a[k].slerp(b[k], u) if a[k] is Vector3 and false else lerp(a[k], b[k], u)
	return o

func update(beat: float, cam: Vector3, s: float, pulse: float, k := 1.0) -> void:   # k: 1 normal, towards 0 the whole world drops into the dark
	var o := sky_at(beat); sky_now = o
	var pr := [o.a.tex, o.b.tex]
	if pr != _pair:
		_pair = pr
		sky_mat.set_shader_parameter("sky_a", tex("sky_%s.jpg" % pr[0])); sky_mat.set_shader_parameter("sky_b", tex("sky_%s.jpg" % pr[1]))
	sky_mat.set_shader_parameter("rot_a", o.a.rot); sky_mat.set_shader_parameter("rot_b", o.b.rot); sky_mat.set_shader_parameter("mixing", o.u)
	sky_mat.set_shader_parameter("gain", o.gain); sky_mat.set_shader_parameter("dark", k); sky_mat.set_shader_parameter("cover", o.cover); sky_mat.set_shader_parameter("flash", flash); sky_mat.set_shader_parameter("night", o.night)
	var hz: Color = o.fog * k
	sky_mat.set_shader_parameter("horizon", hz)
	clouds.light(hz.lerp(o.sun_c * k, 0.35) * lerpf(1.08, 0.9, o.night), hz.lerp(o.amb * k, 0.55) * lerpf(0.85, 0.7, o.night), hz, (o.sun as Vector3).normalized(), o.night)
	mountains.light(o, hz, k)
	terrain_mat.set_shader_parameter("glow", o.glow * k); var hv: Color = (o.amb * o.amb_e + o.sun_c * (o.sun_e * 0.12) + Color(0.16, 0.24, 0.26) * track.weight(Track.CAVE, s)) * k; terrain_mat.set_shader_parameter("heaven", Vector3(hv.r, hv.g, hv.b))
	sun.light_color = o.sun_c; sun.light_energy = o.sun_e * k
	sun.basis = Basis.looking_at(-(o.sun as Vector3).normalized(), Vector3.UP)
	env.ambient_light_color = o.amb; env.ambient_light_energy = o.amb_e * k + flash * 1.5
	var dk := track.weight(Track.CAVE, s) * (0.0 if compat else 1.0); env.ambient_light_energy *= lerpf(1.0, 0.45, dk)   # see depth() in cave_ice.gdshaderinc
	env.fog_light_color = hz * lerpf(1.0, 0.35, dk); env.fog_density = o.fog_d; env.background_color = hz; env.tonemap_exposure = o.expo * 1.30
	backdrop.position = Vector3(cam.x, track.floor_y(s) + 8.0, cam.z)
	for i in 2: mats["tip%d" % i].emission_energy_multiplier = lerpf(0.25, 1.6, o.night) + pulse * lerpf(0.5, 1.6, o.night)
