class_name Item
extends Button
## One line of a menu. Mouse and keyboard share one highlight: pointing at a line selects it.
## With `turns` on, left and right change its value, and so do clicks on the arrows. `dots` shows all there is to choose from.

signal turned(way: int)
signal picked(index: int)      ## a dot was clicked
var title := ""; var value := ""; var piste := ""; var px := 26; var turns := false; var faint := false      ## faint: there, but nothing to see yet
var on := 0.0; var wide := 340.0; var span := 90.0; var dots := PackedColorArray(); var at := 0      ## span: between the two arrows
var gap := 19.0; var sliding := false                      ## between two dots. sliding: a finger on the dots, it picks what is under it

static func make(s: String, act := Callable(), size_px := 26, w := 340.0) -> Item:
	var i := Item.new(); i.title = s; i.px = size_px; i.wide = w; i.custom_minimum_size = Vector2(w, roundf(size_px * 1.62)); if act.is_valid(): i.pressed.connect(act, CONNECT_DEFERRED if Touch.on else 0)      # a tap in a list that scrolls goes on to the list, so the page can not be gone yet
	return i
func with(v: String, can_turn := false) -> Item: value = v; turns = can_turn; return self
func _ready() -> void:
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]: add_theme_stylebox_override(s, StyleBoxEmpty.new())
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; if not Touch.on: mouse_entered.connect(grab_focus)      # a finger points at nothing until it is down
	if Touch.on and focus_mode != FOCUS_NONE:
		custom_minimum_size.y = Touch.row(custom_minimum_size.y); if get_parent().get_parent() is ScrollContainer: mouse_filter = MOUSE_FILTER_PASS
func set_value(v: String) -> void: value = v; queue_redraw()
func choices(c: PackedColorArray, index: int) -> void:
	dots = c; at = index
	if Touch.on and c.size(): gap = minf(25.0, (get_viewport_rect().size.x - Ui.M * 2.0 - wide - 28.0) / c.size()); if gap < 17.0: dots = PackedColorArray()
	custom_minimum_size.x = wide + (28.0 + dots.size() * gap if dots.size() else 0.0); queue_redraw()
func _process(dt: float) -> void:
	var to := 1.0 if has_focus() else 0.0
	if on != to: on = move_toward(on, to, dt * (11.0 if to > on else 6.0)); queue_redraw()
func _gui_input(e: InputEvent) -> void:
	if not turns: return
	var way := 0
	if e.is_action_pressed("ui_left", true): way = -1
	elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("ui_accept"): way = 1
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if e.position.x > wide + 14.0 and dots.size(): sliding = true; _pick(e.position.x); accept_event(); return
		way = -1 if e.position.x < wide - 6.0 - span * 0.73 and e.position.x > wide * 0.4 else 1
	elif e is InputEventMouseButton: sliding = false
	elif sliding and Touch.on and e is InputEventMouseMotion: _pick(e.position.x); accept_event()
	if way: turned.emit(way); accept_event()
func _pick(x: float) -> void: var k := clampi(int((x - wide - 28.0 + gap * 0.58) / gap), 0, dots.size() - 1); if k != at: picked.emit(k)
func _draw() -> void:
	var e := 1.0 - pow(1.0 - on, 3.0); var y := size.y * 0.5; var x := 16.0 * e; var base := y + px * 0.35; var a := lerpf(0.42 if faint else 0.66, 1.0, e)
	draw_rect(Rect2(0, y - px * 0.36 * e, 3, px * 0.72 * e), Color(1, 1, 1, e))
	if piste != "": Ui.dot(self, Vector2(x + 7, y), piste, lerpf(0.8, 1.0, e)); x += 28.0
	var small := roundi(px * 0.74); var right := size.x if dots.is_empty() else wide
	var room := right - x - (0.0 if value == "" else (span + 16.0 if turns else Ui.width(Ui.font(), value, small) + 16.0))
	Ui.text(self, Ui.font(), Vector2(x, base), Ui.fit(Ui.font(), title, px, room), px, a)
	if value == "": return
	if Touch.on: e = maxf(e, 0.8)      # what can be tapped has to be there
	if e > 0.0: for i in dots.size():
		var c := Vector2(wide + 28.0 + i * gap, y); var mine := i == at; draw_circle(c, 6.0 if mine else 5.0, Color(dots[i], e * (1.0 if mine else 0.85)), true, -1.0, true)
		if mine: draw_circle(c, 9.5, Color(1, 1, 1, e * 0.95), false, 1.5, true)
		elif dots[i].get_luminance() < 0.12: draw_circle(c, 5.0, Color(1, 1, 1, e * 0.45), false, 1.0, true)
	if turns:
		for w: float in [right - 6.0, right - 6.0 - span]: var d := 5.0 if w > right - 10.0 else -5.0; draw_polyline(PackedVector2Array([Vector2(w - d * 0.5, y - 5), Vector2(w + d * 0.5, y), Vector2(w - d * 0.5, y + 5)]), Color(1, 1, 1, a * 0.8), 1.5, true)
		Ui.text(self, Ui.font(), Vector2(right - 6.0 - span * 0.5, y + small * 0.35), value, small, a, 0.5)
	else: Ui.text(self, Ui.font(), Vector2(right, y + small * 0.35), value, small, 1.0 if focus_mode == FOCUS_NONE else a * 0.8, 1.0)
