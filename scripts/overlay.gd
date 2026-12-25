class_name Overlay
extends Node2D
## Screen-space accents: focus lines when you fall, a glint when you're exactly on the beat, a crack of light on a perfect slam.

var lines := 0.0; var focus := Vector2(640, 360); var cam: Camera3D; var accent := Color.WHITE; var items: Array[Dictionary] = []; var clock := 0.0; var _r := RandomNumberGenerator.new()
func glint(at: Vector3, size: float, life := 0.14) -> void: items.append({"k": "glint", "at": at, "size": size, "t": 0.0, "life": life, "rot": randf_range(-0.05, 0.05)})
## strokes thrown out from a point of contact, lying on the snow (flat = 0.4) or facing you (flat = 1)
func strike(at: Vector3, size: float, life := 0.17, flat := 0.42) -> void: items.append({"k": "strike", "at": at, "size": size, "t": 0.0, "life": life, "rot": randf() * TAU, "flat": flat})
func slit(at: Vector3, side: float) -> void: items.append({"k": "slit", "at": at, "size": 1.0, "t": 0.0, "life": 0.14, "rot": side})
func tick(dt: float, move: Vector3) -> void:
	clock += dt
	for e in items: e.t += dt; e.at += move
	items = items.filter(func(e): return e.t < e.life); queue_redraw()
func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	if absf((b - a).cross(c - a)) > 0.6: draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col]), PackedVector2Array())
func _spike(c: Vector2, d: Vector2, l: float, w: float, col: Color) -> void: var o := Vector2(-d.y, d.x) * w; _tri(c + o, c + d * l, c - o, col)

func _draw() -> void:
	if not cam: return
	var V := get_viewport_rect().size
	if lines > 0.03:
		_r.seed = int(clock * 24.0) * 7919; var R := V.length() * 0.6
		for i in int(26 + lines * 74):
			var a := _r.randf() * TAU; var d := Vector2(cos(a), sin(a)); var inner := R * lerpf(1.05, 0.50, lines) * _r.randf_range(0.85, 1.35); var w := pow(_r.randf(), 2.5) * 7.0 * lines + 0.7; var o := Vector2(-d.y, d.x) * w
			_tri(focus + d * inner, focus + d * R * 1.5 + o, focus + d * R * 1.5 - o, Color(1, 1, 1, 0.85) if i % 3 else Color(0.02, 0.04, 0.10, 0.55))
	for e in items:
		if cam.is_position_behind(e.at): continue
		var c := cam.unproject_position(e.at); var u: float = e.t / e.life; var k: float = V.y * 0.30 * e.size
		match e.k:
			"glint":
				var g := (1.0 - pow(1.0 - minf(1.0, u * 5.0), 2.0)) * (1.0 - pow(u, 1.6))
				for q in [[0.0, 1.7], [PI * 0.5, 0.42], [PI, 1.7], [PI * 1.5, 0.42]]:
					var d := Vector2.from_angle(q[0] + e.rot); _spike(c, d, k * q[1] * g, k * 0.050 * g, Color(accent, 0.55)); _spike(c, d, k * q[1] * 0.8 * g, k * 0.020 * g, Color.WHITE)
				draw_circle(c, k * 0.055 * g, Color.WHITE)
			"strike":
				_r.seed = int(e.rot * 1000.0)
				for b in 22:
					var a: float = e.rot + (b + _r.randf_range(-0.4, 0.4)) * TAU / 22.0; var d := Vector2(cos(a), sin(a) * e.flat); var l := k * lerpf(0.45, 1.75, pow(_r.randf(), 1.8)); var w := k * _r.randf_range(0.012, 0.045)
					var head := 1.0 - pow(1.0 - minf(1.0, u * 2.4), 3.0); var tail := pow(clampf(u * 1.25 - 0.1, 0.0, 1.0), 0.8); var p0 := c + d * lerpf(k * 0.10, l, tail); var p1 := c + d * lerpf(k * 0.12, l, head); var o := Vector2(-d.y, d.x).normalized() * w * (1.0 - u) * (0.5 + absf(d.x) * 0.5)
					var m := p0.lerp(p1, 0.30); _tri(p0, m + o * 1.7, m - o * 1.7, Color(accent, 0.55)); _tri(m + o * 1.7, p1, m - o * 1.7, Color(accent, 0.55)); _tri(p0, m + o, m - o, Color.WHITE); _tri(m + o, p1, m - o, Color.WHITE)
			"slit": var x: float = c.x + e.rot * V.y * 0.10; var h := V.y * 0.34 * (1.0 - u * u); var w := 5.0 * (1.0 - u); draw_primitive(PackedVector2Array([Vector2(x, c.y - h), Vector2(x + w, c.y), Vector2(x, c.y + h * 0.4), Vector2(x - w, c.y)]), PackedColorArray([Color.WHITE]), PackedVector2Array()) if w > 0.3 else null
