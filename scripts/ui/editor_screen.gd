class_name EditorScreen
extends Screen
## Where the level editor goes. It already opens a level as a Draft, shows every lane of it, moves the world along with the cursor and rides from any beat.
## Still to build: the tools that change things. They call the Draft (put, take, add, remove, undo, save); app.ride(draft.level, beat, "editor") builds the world again by itself when the course has changed.

const LANES := {"sections": "parts", "walls": "walls", "speed": "speed", "grade": "steepness", "width": "width", "center": "path", "events": "things"}
const VIEW := 64.0; const H := 30.0          ## beats across the screen, height of a lane
var draft: Draft; var beat := 0.0; var shown := 0.0

func build() -> void: draft = Draft.copy(app.game.level); beat = args.get("beat", 0.0); shown = beat; app.game.look(beat)
func cancel() -> void: app.game.rest(); app.back()
func _input(e: InputEvent) -> void:
	var way := 1.0 if e.is_action_pressed("ui_right", true) else (-1.0 if e.is_action_pressed("ui_left", true) else 0.0)
	if way == 0.0 and not e.is_action_pressed("ui_accept"): return
	get_viewport().set_input_as_handled()
	if way != 0.0: beat = clampf(beat + way * (16.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0), 0.0, draft.level.data.end_beat); args.beat = beat; app.game.look(beat)
	else: app.ride(app.game.level, beat, "editor")
var _grip := Vector2.INF; var _from := 0.0; var _by := 0      ## fingers: drag the song along, tap to ride
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and (e.pressed or e.index == _by):
		if e.pressed: _grip = e.position; _from = beat; _by = e.index
		elif _grip.is_finite() and absf(e.position.x - _grip.x) < 14.0: app.ride(app.game.level, beat, "editor")
		if not e.pressed: _grip = Vector2.INF
	elif e is InputEventScreenDrag and e.index == _by and _grip.is_finite():
		var b := clampf(roundf(_from + (_grip.x - e.position.x) * VIEW / (size.x - Ui.M * 2.0 - 110.0)), 0.0, draft.level.data.end_beat)
		if b != beat: beat = b; args.beat = beat; app.game.look(beat)
func _process(dt: float) -> void: super(dt); shown = lerpf(shown, beat, 1.0 - exp(-18.0 * dt))
func paint() -> void:
	var d := draft.level.data; var top := size.y - Ui.M - 34.0 - LANES.size() * H; var x0 := Ui.M + 110.0; var w := size.x - Ui.M - x0; var f := Ui.font(); var from := shown - VIEW * 0.25; var px := w / VIEW
	Ui.shade(self, Rect2(0, 0, size.x, 150), 0.6, 0.0); Ui.shade(self, Rect2(0, top - 90, size.x, 90), 0.0, 0.82); draw_rect(Rect2(-20, top, size.x + 40, size.y - top), Color(Ui.INK, 0.82))
	Ui.text(self, f, Vector2(Ui.M, Ui.M + 18), draft.level.title(), 38); Ui.text(self, f, Vector2(size.x - Ui.M, Ui.M + 14), "view only, the tools come later", 17, 0.65, 1.0)
	Ui.text(self, f, Vector2(Ui.M, size.y - Ui.M + 6), "beat %d" % int(beat), 17, 1.0); Ui.text(self, f, Vector2(size.x - Ui.M, size.y - Ui.M + 6), "drag to move     tap to ride from here" if Touch.on else "a d move     shift faster     space ride from here     esc back", 15, 0.6, 1.0)
	for b in range(maxi(0, ceili(from / 4.0) * 4), int(from + VIEW) + 1, 4): var x := x0 + (b - from) * px; if x <= x0 + w: draw_rect(Rect2(x, top, 1, LANES.size() * H), Color(1, 1, 1, 0.16 if b % 16 == 0 else 0.06))
	var row := 0
	for k: String in LANES:
		var y := top + row * H; Ui.text(self, f, Vector2(Ui.M, y + 20), LANES[k], 15, 0.65); row += 1; var a: Array = d[k]
		if k == "events":
			for e in a: var x: float = x0 + (e.b - from) * px; if x >= x0 and x <= x0 + w: draw_rect(Rect2(x - 1.5, y + 7, 3, 16), Color(1, 1, 1, 0.9))
		elif k in ["sections", "walls"]:
			for i in a.size():
				var b0: float = a[i].b if k == "sections" else a[i][0]; var b1: float = d.last_beat if i + 1 == a.size() else (a[i + 1].b if k == "sections" else a[i + 1][0]); var xa := maxf(x0, x0 + (b0 - from) * px); var xb := minf(x0 + w, x0 + (b1 - from) * px)
				if xb <= xa: continue
				var word: String = a[i].sky if k == "sections" else a[i][1]; draw_rect(Rect2(xa, y + 5, xb - xa - 2, H - 10), Color(Game.ACCENT[word], 0.55) if k == "sections" else Color(1, 1, 1, 0.13)); if Ui.width(f, word, 13) < xb - xa - 14: Ui.text(self, f, Vector2(xa + 7, y + 19.5), word, 13, 0.9)
		else:
			var lo := 1e9; var hi := -1e9; var pts := PackedVector2Array()
			for q in a: lo = minf(lo, q[1]); hi = maxf(hi, q[1])
			for i in 129: var v := Track._keys(a, from + VIEW * i / 128.0, k != "speed"); pts.append(Vector2(x0 + w * i / 128.0, y + H - 6 - (H - 12) * (v - lo) / maxf(0.001, hi - lo)))
			draw_polyline(pts, Color(1, 1, 1, 0.75), 1.5, true)
	draw_rect(Rect2(x0 + (shown - from) * px - 1, top - 6, 2, LANES.size() * H + 6), Color(1.0, 0.45, 0.15))
