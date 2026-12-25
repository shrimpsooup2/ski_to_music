class_name Weather
extends Node3D
## Falling snow, wind, mist, glitter and lightning. Child of World. Driven by the current mood (moods.gd) and the song.

const SNOW_BOX := Vector3(64, 34, 92); const ICE_BOX := Vector3(38, 18, 50); const BANKS := 14; const ROWS := 48; const GAP := 2.4
const LOOP := 168.0          # banks of mist come round again after this many metres
const BLOW := Vector3(0.96, 0.0, 0.28)   # where the wind goes
var world: World
var calm := 1.0           ## 1 full lightning, lower for "soft flashes"
var push := 0.0              # how far the wind has carried things, metres
var air := Vector3.ZERO      # the same, as a place, with the falling added
var t := 0.0
var snow: MeshInstance3D; var ice: MeshInstance3D; var bank: MeshInstance3D; var drift: MeshInstance3D
var row_at := PackedInt32Array(); var row_a: Array[Vector4] = []; var row_b: Array[Vector4] = []
var strike := Vector4.ZERO   # lightning: direction, seed, brightness of the fork, height
var last_bar := -1; var again := -1.0; var again_amp := 0.0; var since := 9.0

func _ready() -> void:
	world.sky_mat.set_shader_parameter("puff", load("res://assets/tex/cloud_n.jpg"))
	snow = _add(_flakes(8000, 5), "weather_flake", {"box": SNOW_BOX}); ice = _add(_flakes(1500, 9), "weather_flake", {"box": ICE_BOX, "glint": 1.0, "size": 0.0105, "shutter": 0.004, "focus": 0.0, "strength": 1.0})
	var q := PackedVector3Array(); var ix := PackedInt32Array()
	for i in BANKS:
		for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]: q.append(Vector3(c.x, c.y, i))
		for k in [0, 1, 2, 0, 2, 3]: ix.append(i * 4 + k)
	bank = _add(_mesh(q, ix), "weather_bank"); q = PackedVector3Array(); ix = PackedInt32Array()
	for l in 2:
		var o := q.size()
		for r in ROWS:
			for c in 9:
				q.append(Vector3(c / 4.0 - 1.0, l, r))
				if c < 8: var a := o + r * 9 + c; var b := o + (r + 1) % ROWS * 9 + c; ix.append_array([a, a + 1, b, a + 1, b + 1, b])
	drift = _add(_mesh(q, ix), "weather_drift"); row_at.resize(ROWS); row_at.fill(-1); row_a.resize(ROWS); row_b.resize(ROWS)

func _mesh(v: PackedVector3Array, ix: PackedInt32Array, uv := PackedVector2Array(), uv2 := PackedVector2Array()) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
	if uv: a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0); return m
func _flakes(n: int, sd: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new(); g.seed = sd; var v := PackedVector3Array(); var u := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	for i in n:
		var p := Vector3(g.randf(), g.randf(), g.randf()); var r := Vector2(g.randf(), g.randf())
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]: v.append(p); u.append(c); w.append(r)
		for k in [0, 1, 2, 0, 2, 3]: ix.append(i * 4 + k)
	return _mesh(v, ix, u, w)
func _add(m: ArrayMesh, sh: String, p := {}) -> MeshInstance3D:
	var mt := world.shader(sh, p); mt.set_shader_parameter("noise", world.tex("noise.png"))
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mt; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; add_child(mi); return mi
func _put(mi: MeshInstance3D, p: Dictionary) -> void:
	for k in p: (mi.material_override as ShaderMaterial).set_shader_parameter(k, p[k])
static func _h(a: float) -> float: return fposmod(sin(a * 127.1 + 11.7) * 43758.5453, 1.0)

## called every frame while playing.  o: blended mood  cam: the camera  vel: how fast the skier is moving (world units)
## lit, shade: colour of sunlit and shaded airborne snow   beat: song position   energy: 0..1 how hard the song is hitting   on: false in the ice cave
func tick(dt: float, o: Dictionary, cam: Camera3D, vel: Vector3, lit: Color, shade: Color, beat: float, energy: float, on: float) -> void:
	t += dt; var gust := 0.72 + 0.20 * sin(t * 0.83) + 0.14 * sin(t * 2.17 + 1.0) + 0.10 * energy; var wind: float = o.wind * gust; var speed := 1.0 + wind * 15.0
	push += dt * speed; var fall := lerpf(1.3, 3.2, o.wind); var move := BLOW * speed + Vector3(0, -fall, 0); air += move * dt
	var c := cam.global_position; var f := -cam.global_basis.z; f.y = 0.0; f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var sd := (o.sun as Vector3).normalized(); lit = lit.lerp(Color(lit.v, lit.v, lit.v), 0.25); var bright := Color(lit.r * 1.7, lit.g * 1.7, lit.b * 1.7)
	_box(snow, SNOW_BOX, c + f * 33.0 + Vector3(0, 4, 0), move - vel, o.snow * on, {"amount": pow(o.snow, 1.2), "size": lerpf(0.020, 0.030, o.snow), "strength": lerpf(0.9, 2.3, o.snow), "focus": lerpf(0.4, 0.62, o.snow), "lit": bright, "shade": lit, "sun_dir": sd})
	_box(ice, ICE_BOX, c + f * 17.0 + Vector3(0, 2, 0), move * 0.35 - vel, o.dust * on, {"amount": o.dust, "lit": bright, "shade": shade, "sun_dir": sd})
	bank.position = c + f * 80.0; drift.position = c + f * 60.0   # these two place themselves; this only says what is drawn over what
	_banks(o, c, on, lit, shade, sd); _drift(wind, c, on, lit, shade); _lightning(dt, o, beat, on)
	var m := world.sky_mat
	for k in ["blue", "aurora", "stars", "burn"]: m.set_shader_parameter(k, o[k])
	m.set_shader_parameter("sun_dir", sd); m.set_shader_parameter("sun_c", o.sun_c); m.set_shader_parameter("drift", Vector2(-push * 0.00035, push * 0.0001)); m.set_shader_parameter("bolt", strike)
	world.clouds.mat.set_shader_parameter("aurora", o.aurora * (1.0 - o.cover))

func _box(mi: MeshInstance3D, box: Vector3, at: Vector3, rush: Vector3, amt: float, p: Dictionary) -> void:
	mi.visible = amt > 0.01; if not mi.visible: return
	mi.position = at; var a := air - at; p.shift = Vector3(fposmod(a.x, box.x), fposmod(a.y, box.y), fposmod(a.z, box.z)); p.rush = rush; _put(mi, p)

func _banks(o: Dictionary, c: Vector3, on: float, lit: Color, shade: Color, sd: Vector3) -> void:
	var gusts: float = o.snow * o.wind; bank.visible = on > 0.02 and (o.mist > 0.02 or gusts > 0.02); if not bank.visible: return
	var tr := world.track; var spot: Array[Vector4] = []; var form: Array[Vector4] = []; var s0 := -c.z
	for i in BANKS:
		var off := (i + 0.5) * LOOP / BANKS; var turn := ceilf((s0 + 6.0 - off) / LOOP); var s := turn * LOOP + off; var h := _h(i * 3.1 + turn * 17.3); var g := _h(i * 7.7 + turn * 5.9)
		var driven := i % 3 == 1; var x := tr.center(s); var y := tr.floor_y(s); var amt: float; var w: float; var tall: float
		if driven: w = 46.0 + 30.0 * h; tall = 15.0 + 9.0 * g; x += (h - 0.5) * 60.0; y -= 2.0; amt = 1.25 * gusts
		else:
			w = 34.0 + 36.0 * g; tall = 5.0 + 7.0 * h; amt = 1.0 * o.mist; var side := 1.0 if i % 2 == 0 else -1.0
			if i % 4 == 0: tall = 3.5 + 2.0 * h; amt *= 0.55; w = 70.0; y -= 0.6       # some of it lies right across the run, low
			else: var d := -3.0 + 11.0 * h; y += minf(world.outside(s, side, maxf(d, 0.0)).y, 9.0) - 1.0; x += (tr.half(s) + d) * side
		spot.append(Vector4(x, y, -s, amt * on)); form.append(Vector4(w, tall, 1.0 if driven else 0.0, h * 3.0))
	_put(bank, {"spot": spot, "form": form, "lit": lit.lerp(o.fog, 0.35) * 1.25, "shade": shade.lerp(o.fog, 0.65) * 1.08, "push": push, "sun_dir": sd})

func _drift(wind: float, c: Vector3, on: float, lit: Color, shade: Color) -> void:
	var amt := smoothstep(0.12, 0.85, wind) * on; drift.visible = amt > 0.02; if not drift.visible: return
	var tr := world.track; var r0 := int(maxf(0.0, -c.z / GAP)); var fresh := false
	for i in ROWS:   # only the rows that have just come into view are measured again
		var r := r0 + posmod(i - r0, ROWS); if row_at[i] == r and row_a[i] != Vector4.ZERO: continue
		var s := r * GAP; var x := tr.center(s); var w := tr.half(s); var y := tr.surface(s, x); var tilt := (tr.surface(s, x + w * 0.5) - tr.surface(s, x - w * 0.5)) / w; fresh = true; row_at[i] = r
		row_a[i] = Vector4(x, y, -s, w); row_b[i] = Vector4(tilt, tr.surface(s, x + w) - y - tilt * w, 0.0 if tr.in_gap(s) or tr.in_gap(s + GAP) or tr.in_gap(s - GAP) else 1.0, 0)
	if fresh: _put(drift, {"row_a": row_a, "row_b": row_b, "last": (r0 + ROWS - 1) % ROWS})
	_put(drift, {"push": push, "wind": amt, "lit": lit, "shade": shade})

## one strike at the most every 8 beats, on the beat. Now and then a weaker one answers it. Never more than two flashes in a second.
func _lightning(dt: float, o: Dictionary, beat: float, on: float) -> void:
	since += dt; world.flash = world.flash * exp(-dt * 6.5) if world.flash > 0.004 else 0.0; strike.z = strike.z * exp(-dt * 7.5) if strike.z > 0.004 else 0.0
	var bar := int(floorf(beat / 8.0)); var h := _h(bar * 1.7)
	if o.bolt > 0.05 and on > 0.5 and bar != last_bar and beat - bar * 8.0 < 0.5 and since > 1.5:
		last_bar = bar; since = 0.0
		if h < 0.25 + 0.7 * o.bolt:
			var amp := calm * (0.55 + 0.45 * _h(bar * 5.3)) * lerpf(0.5, 1.0, o.bolt); world.flash = amp; strike = Vector4(lerpf(-0.75, 0.75, _h(bar * 2.9)), _h(bar * 9.1), amp if _h(bar * 4.3) < 0.62 else 0.0, 0.24 + 0.12 * h)
			again = 0.45 if _h(bar * 6.1) < 0.4 else -1.0; again_amp = amp * 0.45
	if again > 0.0:
		again -= dt
		if again <= 0.0: world.flash = maxf(world.flash, again_amp)

func clear() -> void:   ## after a jump to a checkpoint
	world.flash = 0.0; strike = Vector4.ZERO; last_bar = -1; again = -1.0; since = 9.0; row_at.fill(-1)
