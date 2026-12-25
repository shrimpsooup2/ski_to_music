class_name Hud
extends Control
## Quiet, lowercase, one typeface. A segmented line for the song, a hint the first time you need a move, and nothing else.

const INK := Color(0.035, 0.045, 0.065); const M := 56.0
var light: FontVariation; var reg: FontVariation; var semi: FontVariation
var song := ""   # "artist, title"
var mode := "load"; var load_f := 0.0; var progress := 0.0; var marks: Array = []; var tip := {}; var _shown := {}; var tip_a := 0.0
var msg := ""; var joke := false; var t := 0.0; var stats: Array = []; var fade := 0.0; var pulse := 0.0; var note := ""; var note_a := 0.0; var bare := false

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; light = _font(300, -1); reg = _font(400, 0); semi = _font(600, 0)
func _font(w: int, track: int) -> FontVariation:
	var v := FontVariation.new(); v.base_font = preload("res://assets/fonts/Outfit.ttf"); v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}; v.spacing_glyph = track; return v
func tick(dt: float) -> void:
	position = Vector2.ZERO; size = get_viewport_rect().size; t += dt; note_a = maxf(0.0, note_a - dt)
	if not tip.is_empty(): _shown = tip
	tip_a = move_toward(tip_a, 0.0 if tip.is_empty() else 1.0, dt * 7.0); queue_redraw()
func say(s: String) -> void: note = s; note_a = 1.4
func show_mode(m: String) -> void: mode = m; t = 0.0

func _w(f: Font, s: String, px: int) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
func _t(f: Font, x: float, y: float, s: String, px: int, a := 1.0, align := 0.0) -> void: draw_string(f, Vector2(x - _w(f, s, px) * align, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, a))
func _in(t0: float, d := 0.45) -> float: return 1.0 - pow(1.0 - clampf((t - t0) / d, 0.0, 1.0), 3.0)
func _shade(r: Rect2, a0: float, a1: float, across := false) -> void:   # soft gradient so white type reads on snow without outlines
	var p := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]; var c := [a0, a1, a1, a0] if across else [a0, a0, a1, a1]
	draw_polygon(PackedVector2Array(p), PackedColorArray(c.map(func(v): return Color(INK, v))))

func _draw() -> void:
	var W := size.x; var H := size.y
	if bare: return
	match mode:
		"load":
			draw_rect(Rect2(Vector2.ZERO, size), INK); _t(reg, M, H - M - 14, "ski to music", 22, 0.9); draw_rect(Rect2(M, H - M, W - M * 2, 1), Color(1, 1, 1, 0.14)); draw_rect(Rect2(M, H - M, (W - M * 2) * load_f, 1), Color.WHITE)
		"title":
			_shade(Rect2(0, H * 0.45, W, H * 0.55), 0.0, 0.62); var a := _in(0.15, 0.9)
			_t(reg, M - 4, H - M - 46 + (1.0 - a) * 14.0, "ski to music", 84, a); _t(reg, M, H - M, "space to start", 20, a * (0.72 + 0.28 * pulse)); _t(reg, W - M, H - M, "esc pause     m mute     f soften flashes", 15, a * 0.55, 1.0); _t(reg, W - M, H - M - 26, song, 15, a * 0.85, 1.0)
		"play", "dead", "pause": _line(W)
	if mode == "play" and tip_a > 0.01 and not _shown.is_empty(): _hint(Vector2(W * 0.5, H - 92), _shown.keys, _shown.text, tip_a)
	if mode == "dead":
		var a := _in(0.12, 0.25)
		if joke: _t(reg, W * 0.5, H * 0.30, msg, 72 if msg.length() < 5 else 34, a, 0.5)
		else: _t(light, W * 0.5, H * 0.30 + 22, msg, 108, a, 0.5)
	if mode == "pause":
		draw_rect(Rect2(Vector2.ZERO, size), Color(INK, 0.66 * _in(0.0, 0.2))); _t(reg, M - 3, H - M - 40, "paused", 64); _t(reg, M, H - M, "esc resume     r restart     m mute     f soften flashes", 18, 0.7)
	if mode == "win":
		_shade(Rect2(0, 0, W * 0.62, H), 0.72 * _in(0.2, 0.8), 0.0, true); var y := H - M - 60 - stats.size() * 40.0
		_t(reg, M - 3, y - 26, "run complete", 64, _in(0.4))
		for i in stats.size():
			var a := _in(0.7 + i * 0.12); var yy := y + 26 + i * 40.0; draw_rect(Rect2(M, yy - 27, 320 * a, 1), Color(1, 1, 1, 0.16)); _t(reg, M, yy, stats[i][0], 19, a * 0.65); _t(semi, M + 320, yy, stats[i][1], 19, a, 1.0)
		_t(reg, M, H - M, "space to ride again", 20, _in(1.4) * 0.9)
	if note_a > 0.0 and mode != "title": _pill(Vector2(W * 0.5, H - 92), [[reg, note, 1.0]], minf(1.0, note_a * 4.0))
	if fade > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(INK, fade))

func _line(W: float) -> void:   # one segment per section of the song
	var x0 := W * 0.5 - 210.0; const L := 420.0; const G := 4.0; var n := marks.size()
	for i in n:
		var a: float = marks[i]; var b: float = marks[i + 1] if i + 1 < n else 1.0; var x := x0 + L * a; var w := L * (b - a) - G; var u := clampf((progress - a) / (b - a), 0.0, 1.0)
		draw_rect(Rect2(x - 1, 27, w + 2, 5), Color(INK, 0.16)); draw_rect(Rect2(x, 28, w, 3), Color(1, 1, 1, 0.38))
		if u > 0.0: draw_rect(Rect2(x, 28, w * u, 3), Color.WHITE)

func _pill(at: Vector2, parts: Array, a: float) -> void:
	const PX := 19; const G := 9.0; var w := -G
	for q in parts: w += _w(q[0], q[1], PX) + G
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, 0.74 * a); sb.set_corner_radius_all(22); sb.anti_aliasing_size = 1.0; draw_style_box(sb, Rect2(at.x - w * 0.5 - 22, at.y - 22, w + 44, 44)); var x := at.x - w * 0.5
	for q in parts: _t(q[0], x, at.y + 6.5, q[1], PX, q[2] * a); x += _w(q[0], q[1], PX) + G
func _hint(at: Vector2, keys: String, text: String, a: float) -> void:   # words in capitals in the level file are keys
	var parts := []
	for k in keys.split(" "): parts.append([semi, k.to_lower(), 1.0] if k == k.to_upper() else [reg, k, 0.6])
	parts.append([reg, " " + text, 0.75]); _pill(at + Vector2(0, (1.0 - a) * 8.0), parts, a)
