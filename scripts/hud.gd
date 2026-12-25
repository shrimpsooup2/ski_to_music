class_name Hud
extends Control
## What you see while riding: a segmented line for the song, a hint the first time you need a move, and nothing else. Menus live in scripts/ui.

const INK := Ui.INK; var M: float: get = _m
var light: FontVariation; var reg: FontVariation; var semi: FontVariation
var title := ""
var mode := "load"; var load_f := 0.0; var progress := 0.0; var marks: Array = []; var tip := {}; var _shown := {}; var tip_a := 0.0
var msg := ""; var joke := false; var t := 0.0; var fade := 0.0; var pulse := 0.0; var note := ""; var note_a := 0.0; var bare := false; var credit := PackedStringArray(); var credit_t := 9.0

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; light = Ui.font(300, -1); reg = Ui.font(400, 0); semi = Ui.font(600, 0)
func tick(dt: float) -> void:
	position = Vector2.ZERO; size = get_viewport_rect().size; t += dt; note_a = maxf(0.0, note_a - dt); credit_t += dt
	if not tip.is_empty(): _shown = tip
	tip_a = move_toward(tip_a, 0.0 if tip.is_empty() else 1.0, dt * 7.0); queue_redraw()
func _m() -> float: return Ui.M
func say(s: String) -> void: note = s; note_a = 1.4
func open(artist: String) -> void: credit = [title, artist]; credit_t = 0.0      ## whose song this is, for the first few seconds of a ride
func show_mode(m: String) -> void: mode = m; t = 0.0

func _w(f: Font, s: String, px: int) -> float: return Ui.width(f, s, px)
func _t(f: Font, x: float, y: float, s: String, px: int, a := 1.0, align := 0.0) -> void: Ui.text(self, f, Vector2(x, y), s, px, a, align)
func _in(t0: float, d := 0.45) -> float: return 1.0 - pow(1.0 - clampf((t - t0) / d, 0.0, 1.0), 3.0)

func _draw() -> void:
	var W := size.x; var H := size.y
	if bare: return
	match mode:
		"load":
			draw_rect(Rect2(Vector2.ZERO, size), INK); _t(reg, M, H - M - 14, title, 22, 0.9); draw_rect(Rect2(M, H - M, W - M * 2, 1), Color(1, 1, 1, 0.14)); draw_rect(Rect2(M, H - M, (W - M * 2) * load_f, 1), Color.WHITE)
		"play", "dead", "pause": _line(W)
	if mode == "play" and tip_a > 0.01 and not _shown.is_empty(): _hint(Vector2(W * 0.5, H - 92), _shown.keys, _shown.text, tip_a)
	if mode == "play" and credit_t < 5.2:
		var a := smoothstep(0.5, 1.3, credit_t) * (1.0 - smoothstep(4.2, 5.2, credit_t)); _t(light, M, H - M, credit[0], 46, a); _t(reg, M + 2, H - M - 52, credit[1], 17, a * 0.8)
	if mode == "dead":
		var a := _in(0.12, 0.25)
		if joke: _t(reg, W * 0.5, H * 0.30, msg, 72 if msg.length() < 5 else 34, a, 0.5)
		else: _t(light, W * 0.5, H * 0.30 + 22, msg, 108, a, 0.5)
	if note_a > 0.0: _pill(Vector2(W * 0.5, H - 92), [[reg, note, 1.0]], minf(1.0, note_a * 4.0))
	if fade > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(INK, fade))

func _line(W: float) -> void:   # one segment per section of the song
	var x0 := W * 0.5 - 210.0; const L := 420.0; const G := 4.0; var n := marks.size()
	for i in n:
		var a: float = marks[i]; var b: float = marks[i + 1] if i + 1 < n else 1.0; var x := x0 + L * a; var w := L * (b - a) - G; var u := clampf((progress - a) / (b - a), 0.0, 1.0)
		draw_rect(Rect2(x - 1, 27, w + 2, 5), Color(INK, 0.16)); draw_rect(Rect2(x, 28, w, 3), Color(1, 1, 1, 0.38))
		if u > 0.0: draw_rect(Rect2(x, 28, w * u, 3), Color.WHITE)

func _pill(at: Vector2, parts: Array, a: float) -> void:
	const PX := 19; const G := 9.0; var w := -G; if Touch.on and mode == "play": at.y += 176.0 - size.y      # up in the sky, a phone is too low to have it under the rider
	for q in parts: w += _w(q[0], q[1], PX) + G
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(INK, 0.74 * a); sb.set_corner_radius_all(22); sb.anti_aliasing_size = 1.0; draw_style_box(sb, Rect2(at.x - w * 0.5 - 22, at.y - 22, w + 44, 44)); var x := at.x - w * 0.5
	for q in parts: _t(q[0], x, at.y + 6.5, q[1], PX, q[2] * a); x += _w(q[0], q[1], PX) + G
func _hint(at: Vector2, keys: String, text: String, a: float) -> void:   # words in capitals in the level file are keys
	var parts := []
	for k in Touch.words(keys).split(" "): parts.append([semi, k.to_lower(), 1.0] if k == k.to_upper() else [reg, k, 0.6])
	parts.append([reg, " " + text, 0.75]); _pill(at + Vector2(0, (1.0 - a) * 8.0), parts, a)
