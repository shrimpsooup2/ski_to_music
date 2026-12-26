class_name Touch
extends CanvasLayer
## Playing with two thumbs. Fingers become the same input bits as keys, so SkiSim knows nothing about any of this.
## Left thumb: drag sideways to turn, further out turns harder. Right thumb: tap to jump. In the air swipe down or sideways to slam, up to jump again, hold to float.
## The switch: a finger turns `on` true, a key turns it off again. Menus, hints and marks follow it.

## distances in css pixels (160 to an inch, about the same on every phone), times in seconds
const DEAD := 7.0;      const FAR := 32.0;      const LEASH := 42.0         ## left thumb: starts to turn, turns harder, and from here on the middle comes along, so that turning back is always near
const FAR_AIR := 74.0;  const LEASH_AIR := 84.0                              ## in the air "harder" also falls faster, that takes a push of its own
const FLICK := 17.0;    const FLICK_T := 0.10                                ## right thumb: this far in this time is a swipe
const HOLD := 0.14;     const HOLD_JUMP := 0.25                              ## resting this long floats. Longer for the finger that jumped, a slow tap is still a tap
const CALM := 0.15;     const ROLL := 0.12                                   ## a finger rests this long before its next swipe. A jump that is this young ignores swipes
const FINGER := 44.0                                                         ## what a finger can hit

static var on := false; static var phone := false          ## phone: there is nothing but fingers
static var css := 1.0                                      ## css pixels in one unit of the picture
static var it: Touch

class Finger:
	var left := false; var from := Vector2.ZERO; var at := Vector2.ZERO
	var way := 0; var hard := false                        ## left: where it points
	var path: Array = []; var still := 0.0; var jumped := false; var spent := false; var done := false      ## right: [time, place] of the last moment, since when it rests, was it a jump, is this swipe over, no floating any more

var app: App; var fingers := {}; var moves: Array[int] = []; var clock := 0.0; var paper := Control.new(); var marks: Array[Dictionary] = []; var turned := 9.0; var tall := false; var late := false; var was := false; var room: Object

func _init() -> void: layer = 5; it = self
func _ready() -> void:
	app = get_parent(); paper.set_anchors_preset(Control.PRESET_FULL_RECT); paper.mouse_filter = Control.MOUSE_FILTER_IGNORE; paper.draw.connect(_paint); add_child(paper)
	phone = "touch" in OS.get_cmdline_user_args() or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"); on = phone
	if OS.has_feature("web"): room = JavaScriptBridge.get_interface("ski_room")      # the page measures the notch
	if phone: var th := Thrift.new(); th.app = app; th.room = room; add_child(th)
	get_window().size_changed.connect(fit); fit()
func _exit_tree() -> void:
	if it == self: it = null; on = false; Ui.M = Ui.MARGIN; get_window().content_scale_factor = 1.0

# ------------------------------------------------------------------ what the game asks for
## The moves since the last frame, each a single step with nothing else pressed. A tap must not slam sideways only because the left thumb is turning. Only a jump takes its side along, off a rail that decides where you go.
static func play(sim: SkiSim, until: float) -> void:
	if it == null: return
	while it.moves.size() and sim.alive and sim.t + SkiSim.DT <= until:
		var k: int = it.moves.pop_front(); if k == SkiSim.SPACE and sim.grounded: k |= bits() & (SkiSim.L | SkiSim.R)
		sim._prev = 0; sim.step(k)
static func bits() -> int:
	if it == null or it.fingers.is_empty(): return 0
	var k := 0; var g := it.app.game; var air := g != null and g.sim != null and not g.sim.grounded
	for f: Finger in it.fingers.values():
		if f.left: it._aim(f, air); k |= (0 if f.way == 0 else (SkiSim.R if f.way > 0 else SkiSim.L)) | (SkiSim.SHIFT if f.hard else 0)
		elif air and not f.done and it.clock - f.still > (HOLD_JUMP if f.jumped else HOLD): k |= SkiSim.SHIFT | SkiSim.D
	return k
## The keys in the hints of a level, as what fingers do. Capitals are the part that counts, as there.
static func words(keys: String) -> String:
	if not on: return keys
	var k := keys.split(" ")
	if "SPACE" in k and "A" in k and "D" in k: return "DRAG and TAP"      # jump to a side
	if "SPACE" in k: return "SWIPE DOWN on the right" if "W" in k else ("SWIPE UP on the right" if "S" in k else ("SWIPE LEFT" if "A" in k else ("SWIPE RIGHT" if "D" in k else "TAP on the right")))
	if "SHIFT" in k: return "drag FURTHER OUT" if "A" in k or "D" in k else ("HOLD on the right" if "S" in k else "SWIPE DOWN on the right")
	return "drag your LEFT THUMB" if "A" in k or "D" in k else keys
## A phone held upright: the rider in the middle of the picture, above the menu, and a wider view. Lying down, the customize page has them further to the right, clear of the dots
static func aim(shot: Array, rider: Vector3, near: float) -> Array:
	if it == null or not on: return shot
	if not it._tall(): return [shot[0], shot[0] + (shot[1] - shot[0]).rotated(Vector3.UP, 0.17 * near)]
	var d: Vector3 = rider + Vector3(0, 0.9, 0) - shot[0]; var far := Vector2(d.x, d.z).length(); return [shot[0], shot[0] + Vector3(d.x, far * tan(atan2(d.y, far) - 0.09), d.z)]
static func lens(fov: float) -> float: return minf(fov * 1.18, 108.0) if it != null and on and it._tall() else fov
static func row(h: float) -> float: return maxf(h, minf(FINGER / css, 72.0)) if on else h      ## how tall a line of a menu has to be

# ------------------------------------------------------------------ fingers
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _switch(true); _down(e.index, e.position)
		else: _up(e.index, e.position, e.canceled)
	elif e is InputEventScreenDrag: _drag(e.index, e.position)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode not in [KEY_NONE, KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE]: _switch(false)
	if late and e is InputEventScreenTouch and not e.pressed: late = false; fit.call_deferred()
func _switch(to: bool) -> void:
	if on == to: return
	on = to; fingers.clear(); moves.clear()
	if to and app.screen: late = true      # the page changes its size when the finger is up again, not under it
	else: fit.call_deferred()

func _down(i: int, p: Vector2) -> void:
	var g := app.game
	if g == null or app.busy or (g.use_bot and app.screen == null): return
	if app.screen:
		if _has_back() and _back_at().has_point(p): app.screen.cancel(); get_viewport().set_input_as_handled()
		return
	if g.mode not in ["play", "dead"]: return
	if g.mode == "play" and _pause_at().has_point(p): g.pause(); return
	var f := Finger.new(); f.from = p; f.at = p; f.still = clock; f.path = [[clock, p]]
	f.left = p.x < paper.size.x * 0.5 and not fingers.values().any(func(q): return q.left)      # a second finger over there is a right thumb that reached too far
	fingers[i] = f
	if g.mode == "dead":
		f.spent = true; f.done = true
		if g.dead_t > 0.35: g._respawn()
	elif not f.left: f.jumped = g.sim.grounded; moves.append(SkiSim.SPACE); marks.append({"at": p, "to": Vector2.ZERO, "t": 0.0})
func _drag(i: int, p: Vector2) -> void:
	if not fingers.has(i): return
	var f: Finger = fingers[i]; f.at = p
	if f.left: return
	_trim(f); f.path.append([clock, p])
	var d: Vector2 = (p - f.path[0][1]) * css
	if f.spent or d.length() < FLICK: return
	f.spent = true; f.path = [[clock, p]]; f.still = clock; var sim := app.game.sim
	if app.game.mode != "play" or sim.grounded or (sim.jumped and not sim.double_used and sim.air_t < ROLL): return      # a tap that slid is no swipe
	var a := rad_to_deg(d.angle()); var k := SkiSim.L      # down is 90. Down gets the widest part, a thumb never swipes straight
	if a > 48.0 and a < 132.0: k = SkiSim.U; f.done = true
	elif a < -35.0 and a > -145.0: k = SkiSim.D
	else: k = SkiSim.R if d.x > 0.0 else SkiSim.L; f.done = true
	moves.append(SkiSim.SPACE | k); marks.append({"at": p, "to": d.normalized(), "t": 0.0})
func _up(i: int, p: Vector2, lost: bool) -> void:
	if not lost: _drag(i, p)                                       # a quick swipe may have moved only just now
	fingers.erase(i)
func _trim(f: Finger) -> void: while f.path.size() > 1 and f.path[1][0] <= clock - FLICK_T: f.path.pop_front()
## which way the left thumb points. The zones have a little play, so that a finger on the border does not flicker
func _aim(f: Finger, air: bool) -> void:
	var d := (f.at.x - f.from.x) * css; var leash := LEASH_AIR if air else LEASH; var far := FAR_AIR if air else FAR
	if absf(d) > leash: d = signf(d) * leash; f.from.x = f.at.x - d / css
	f.way = 0 if absf(d) < (DEAD * 0.6 if f.way == int(signf(d)) else DEAD) else int(signf(d)); f.hard = f.way != 0 and absf(d) > (far - 5.0 if f.hard else far)

func _process(dt: float) -> void:
	clock += dt; turned += dt
	if room != null and int(clock * 2.0) != int((clock - dt) * 2.0): fit()      # the bars of a browser come and go
	for q in marks: q.t += dt
	marks = marks.filter(func(q): return q.t < 0.3)
	if app.screen and fingers.size():      # a page came up under them. The first finger down is the mouse of the menus, so let go of it
		for i in fingers: var e := InputEventScreenTouch.new(); e.index = i; e.position = fingers[i].at * css; e.canceled = true; Input.parse_input_event(e)
		fingers.clear(); moves.clear()
	for f: Finger in fingers.values():
		if f.left: continue
		_trim(f)
		if f.spent and clock - f.still > CALM and (f.at - f.path[0][1]).length() * css < 5.0: f.spent = false
	paper.visible = on; if on: paper.queue_redraw()
func _notification(w: int) -> void:      # a phone that shows something else
	if w == NOTIFICATION_WM_WINDOW_FOCUS_OUT and phone and app and app.game and app.game.mode == "play" and not app.game.use_bot: app.game.pause()

# ------------------------------------------------------------------ the picture
## Everything is bigger under fingers: one unit of the picture gets the size in which a line of a menu can be hit and read, and margins keep clear of the notch.
func fit() -> void:
	var w := get_window(); var px := Vector2(w.size) / maxf(0.5, DisplayServer.screen_get_scale(w.current_screen)); var base := minf(px.x / 1280.0, px.y / 720.0); var f := 1.0; var m := Ui.MARGIN
	if on: f = maxf(1.0, (minf(px.x / 600.0, 0.86) if px.x < px.y else minf(minf(px.y / 440.0, px.x / 780.0), 0.86)) / base)
	var k := w.content_scale_factor / f; css = base * f
	if on: m = maxf(m, (maxf(maxf(_room("left"), _room("right")), _room("top")) + 8.0) / css)
	if _tall() != tall: tall = _tall(); turned = 0.0
	if is_equal_approx(k, 1.0) and is_equal_approx(m, Ui.M) and on == was: return
	was = on; w.content_scale_factor = f; Ui.M = m
	for q: Finger in fingers.values(): q.from *= k; q.at *= k; q.path = q.path.map(func(o): return [o[0], o[1] * k])
	if app.screen and not app.busy and not app.screen.working(): app.redo.call_deferred(app.trail[-1].args)
func _room(side: String) -> float: return float(room[side]) if room != null else 0.0
func _tall() -> bool: return paper.size.x < paper.size.y
func _corner() -> Vector2: return Vector2(paper.size.x - _room("right") / css, _room("top") / css)      # top right, inside the notch
func _pause_at() -> Rect2: var c := _corner(); return Rect2(c.x - 76.0, 0, paper.size.x - c.x + 76.0, c.y + 76.0)
func _back_at() -> Rect2: return Rect2(0, 0, Ui.M - 2.0, Ui.M + 48.0)
func _has_back() -> bool: return app.screen is LevelsScreen or app.screen is EditorScreen or app.screen is MakeScreen      # the others have a line for it, or no way to see it in a long list
func _turn(at: Vector2, a: float) -> void:
	var w := Ui.width(Ui.font(), "turn your phone", 21); var sb := StyleBoxFlat.new(); sb.bg_color = Color(Ui.INK, 0.5 * a); sb.set_corner_radius_all(22); sb.anti_aliasing_size = 1.0
	paper.draw_style_box(sb, Rect2(at.x - w * 0.5 - 22, at.y - 22, w + 44, 44)); Ui.text(paper, Ui.font(), at + Vector2(0, 7), "turn your phone", 21, 0.9 * a, 0.5)
func _paint() -> void:
	var g := app.game; var W := paper.size.x
	if g == null or app.busy: return
	if app.screen:
		if _has_back(): var c := Vector2(Ui.M - 27.0, Ui.M + 10.0); paper.draw_polyline(PackedVector2Array([c + Vector2(5, -10), c + Vector2(-5, 0), c + Vector2(5, 10)]), Color(1, 1, 1, 0.8), 2.0, true)
		if _tall() and (app.screen is TitleScreen or app.screen is PauseScreen): _turn(Vector2(W * 0.5, paper.size.y * 0.16), 1.0)
		return
	if g.mode == "play" and not g.use_bot:
		var c := _corner() + Vector2(-36, 34)
		for x: float in [-4.5, 4.5]: paper.draw_line(c + Vector2(x, -8), c + Vector2(x, 8), Color(1, 1, 1, 0.55), 2.5, true)
		if _tall() and turned < 5.0: _turn(Vector2(W * 0.5, paper.size.y * 0.16), minf(1.0, 5.0 - turned))
	for f: Finger in fingers.values():      # where the middle of the left thumb is, and how far it is out
		if f.left: var r := 30.0 / css; paper.draw_arc(f.from, r, 0, TAU, 40, Color(1, 1, 1, 0.16), 1.5, true); paper.draw_circle(Vector2(f.at.x, f.from.y), 4.0 / css, Color(1, 1, 1, 0.34 if f.hard else 0.22), true, -1.0, true)
	for q in marks:
		var u: float = q.t / 0.3; var e := 1.0 - pow(1.0 - u, 3.0); var a := 0.30 * (1.0 - u)
		if q.to == Vector2.ZERO: paper.draw_arc(q.at, (14.0 + 22.0 * e) / css, 0, TAU, 40, Color(1, 1, 1, a), 1.5, true)
		else: paper.draw_line(q.at + q.to * 40.0 * maxf(0.0, u * 1.6 - 0.6) / css, q.at + q.to * 52.0 * e / css, Color(1, 1, 1, a * 1.5), 2.0, true)
