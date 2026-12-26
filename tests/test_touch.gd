extends SceneTree
## godot --headless -s tests/test_touch.gd [-- level=first_tracks]    the finger controls, with real touch events, and whole levels ridden with two thumbs
const ROOT := "user://test_touch"; const PHONE := Vector2i(844, 390)
var bad := 0; var app: App; var t: Touch; var _last := {}
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func _init() -> void: _run()

func wipe(p: String) -> void:
	for d in DirAccess.get_directories_at(p): wipe(p.path_join(d))
	for f in DirAccess.get_files_at(p): DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)
func page() -> String: return "" if app.screen == null else app.trail[-1].name
func wait(secs: float) -> void:
	var end := t.clock + secs; while t.clock < end: await process_frame
func frames(n := 2) -> void: for i in n: await process_frame
## places are in css pixels of the phone, as a browser reports them
func send(e: InputEvent) -> void: Input.parse_input_event(e)
func down(i: int, p: Vector2) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = true; _last[i] = p; send(e)
func up(i: int, p: Vector2, lost := false) -> void: var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.canceled = lost; send(e)
func drag(i: int, p: Vector2) -> void: var e := InputEventScreenDrag.new(); e.index = i; e.position = p; e.relative = p - _last.get(i, p); _last[i] = p; send(e)
func slide(i: int, from: Vector2, to: Vector2, secs := 0.05) -> void:
	var t0 := t.clock
	while t.clock - t0 < secs: drag(i, from.lerp(to, (t.clock - t0) / secs)); await process_frame
	drag(i, to); await process_frame
func tap(p: Vector2) -> void: down(9, p); await wait(0.05); up(9, p); await frames(3)
func on_screen(c: Control, at := Vector2(0.3, 0.5)) -> Vector2: return (c.get_global_rect().position + c.size * at) * Touch.css
func line(title: String) -> Item: return app.screen.items().filter(func(i): return i.title == title and i.is_visible_in_tree())[0]
const L := Vector2(180, 250); const R := Vector2(660, 250)

func _run() -> void:
	await process_frame; Library.root = ROOT; if DirAccess.dir_exists_absolute(ROOT): wipe(ROOT)
	Profile.data = Profile.FRESH.duplicate(true); Profile.data.last = "main/first_tracks"; Profile.save(); root.size = PHONE
	app = load("res://main.tscn").instantiate(); root.add_child(app); t = Touch.it
	while app.screen == null: await process_frame
	await frames(); await _switching(); await _menus(); await _making(); await _riding(); await _hints(); await _rails(); _speed(); await _thumbs()
	app.queue_free(); await frames(3); ok("the window is as it was", is_equal_approx(root.content_scale_factor, 1.0) and Ui.M == Ui.MARGIN and Touch.it == null)
	wipe(ROOT); print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)

func _switching() -> void:
	ok("nothing for fingers until there is one", not Touch.on and not t.paper.visible and is_equal_approx(root.content_scale_factor, 1.0)); var small := line("play").size.y * Touch.css
	await tap(Vector2(700, 60)); await frames(); ok("a touch turns it on", Touch.on and t.paper.visible and page() == "title"); ok("and makes room for fingers (%.0f, was %.0f)" % [line("play").size.y * Touch.css, small], line("play").size.y * Touch.css >= 38.0)
	var e := InputEventKey.new(); e.physical_keycode = KEY_S; e.keycode = KEY_S; e.pressed = true; send(e); await frames(3); ok("a key turns it off again", not Touch.on and is_equal_approx(root.content_scale_factor, 1.0) and is_equal_approx(line("play").size.y * Touch.css, small))
	await tap(Vector2(700, 60)); await frames()
	for s: Vector2i in [Vector2i(844, 390), Vector2i(844, 330), Vector2i(667, 375), Vector2i(568, 320), Vector2i(932, 430), Vector2i(1024, 768), Vector2i(390, 844), Vector2i(360, 640), Vector2i(768, 1024)]:
		root.size = s; await frames(4); var out := []
		for q in [["title"], ["gear"], ["settings"], ["levels"], ["pause"], ["editor"], ["make", {"dir": ProjectSettings.globalize_path(ROOT)}], ["make", {"dir": "", "song": "a song with a rather long name, the kind a download has.mp3", "was": 0}]]:
			app.go(q[0], q[1] if q.size() > 1 else {}); await frames(4); var room := app.screen.get_viewport_rect()
			for c: Control in app.screen.find_children("*", "Control", true, false): if (c is Item or c is Label) and c.is_visible_in_tree() and not c.get_parent().get_parent() is ScrollContainer and c.size.x > 0.0 and not (c is Label and c.text == ""): if not room.grow(0.5).encloses(c.get_global_rect()): out.append("%s: %s" % [q[0], c.title if c is Item else c.text])
			for i in app.screen.items(): if i.size.y * Touch.css < 31.0: out.append("%s: %s is %.0f high" % [q[0], i.title, i.size.y * Touch.css])
			app.game.near = false; app.trail.pop_back()
		app.game.rest(); ok("%d x %d: everything fits %s" % [s.x, s.y, out], out.is_empty())
	root.size = PHONE; app.trail = [{"name": "title", "args": {}}]; app.go("title"); app.trail.pop_front(); await frames(4)

func _menus() -> void:
	await tap(on_screen(line("customize"))); ok("a tap opens customize", page() == "gear"); await wait(0.25)
	var arrow := func(t_: String, x: float) -> Vector2: var i := line(t_); return on_screen(i, Vector2((i.wide - x) / i.size.x, 0.5))
	await tap(arrow.call("shape", 8.0)); ok("the right arrow takes the next shape", Gear.worn("shape").id == "box"); await tap(arrow.call("shape", 134.0)); ok("the left arrow goes back", Gear.worn("shape").id == "bean")
	var c := line("color"); var dot := func(k: int) -> Vector2: return on_screen(c, Vector2((c.wide + 28.0 + k * c.gap) / c.size.x, 0.5))
	ok("dots are there and apart (%.0f)" % (c.gap * Touch.css), c.dots.size() == Gear.ITEMS.body.size() and c.gap * Touch.css > 15.0); await tap(dot.call(5)); ok("a dot picks its color", Gear.worn("body").id == Gear.ITEMS.body[5].id)
	down(9, dot.call(2)); await frames(); drag(9, dot.call(8)); await frames(); ok("sliding over the dots too", Gear.worn("body").id == Gear.ITEMS.body[8].id); up(9, dot.call(8)); await frames()
	await tap(on_screen(line("back"))); ok("and back", page() == "title"); await wait(0.25)
	await tap(on_screen(line("settings"))); ok("settings open", page() == "settings"); await wait(0.25); await tap(arrow.call("music", 94.0)); ok("an arrow turns the music down", is_equal_approx(Profile.setting("music"), 0.9)); await tap(arrow.call("music", 8.0)); await tap(on_screen(line("back"))); await wait(0.25)
	await tap(on_screen(line("play"))); await frames(4)
	if page() != "levels": while app.busy or app.game.mode != "play": await process_frame      # the very first time it may start right away
	if app.screen == null: app.game.pause(); await frames(4); await tap(on_screen(line("leave"))); await frames(4)
	ok("a list of levels", page() == "levels"); await wait(0.25)
	var scroll: ScrollContainer = app.screen.find_children("*", "ScrollContainer", true, false)[0]; var rows: Control = app.screen.rows; rows.add_child(Ui.space(900.0)); await frames()
	Input.emulate_touch_from_mouse = true      # without a screen this is how a list knows about fingers
	var p := on_screen(app.screen.items()[1]); down(9, p); await frames(); await slide(9, p, p - Vector2(0, 90), 0.1); up(9, p - Vector2(0, 90)); await frames(3); ok("the list scrolls under a finger (%d), and that starts nothing" % scroll.scroll_vertical, scroll.scroll_vertical > 30 and page() == "levels" and app.game.mode == "title" and not app.busy); Input.emulate_touch_from_mouse = false
	await tap(Vector2(24, 50)); ok("the arrow in the corner goes back", page() == "title"); await wait(0.25)
	await tap(on_screen(line("editor"))); await wait(0.25); down(9, Vector2(500, 200)); await frames(); drag(9, Vector2(400, 200)); await frames(); up(9, Vector2(400, 200)); await frames(); ok("the editor follows a finger", page() == "editor" and app.screen.beat > 4.0)
	await tap(Vector2(500, 120)); ok("a tap rides from there", app.game.mode == "play" and app.home == "editor"); app.game.pause(); await frames(3); app.leave(); await frames(3); await tap(Vector2(24, 50)); ok("and out again", page() == "title")

func _making() -> void:
	var dir := ProjectSettings.globalize_path(ROOT); app.go("make", {"dir": dir}); await wait(0.25)
	await tap(Vector2(24, 50)); ok("the arrow in the corner leaves the folders", page() == "title"); await wait(0.25)
	app.go("make", {"dir": dir, "song": dir.path_join("a.mp3"), "was": 0}); await wait(0.25)
	var screen: MakeScreen = app.screen; var held := Semaphore.new()      # a map that takes as long as we like
	screen.maker = Maker.new(); screen.job = Thread.new(); screen.job.start(func() -> Dictionary: held.wait(); return {"ok": false, "why": "stopped"})
	var k := InputEventKey.new(); k.physical_keycode = KEY_S; k.keycode = KEY_S; k.pressed = true; send(k); await frames(4); await tap(Vector2(700, 60)); await frames(4)
	# If this fails: a touch or a key builds the page again, and the map being made is thrown away
	ok("a map in the making survives a key and a finger", app.screen == screen and screen.job != null and Touch.on)
	held.post(); while app.screen == screen: await process_frame
	await wait(0.25); app.trail = [{"name": "title", "args": {}}]; app._show(app.trail[0]); await wait(0.25)

## On the open slope of first tracks, where nothing is in the way. Obstacles do not count here
func ride(airborne := 0.0) -> void:
	for i in 10: up(i, Vector2.ZERO, true)
	await frames(); app.game.start(3.0); app.game.sim.ghost_until = 1e9; await frames()
	if airborne > 0.0: await tap(R); await wait(airborne)
func _riding() -> void:
	var g := app.game; await ride(); var s := g.sim
	down(1, R); await frames(2); ok("a tap jumps while the finger is still down", s.jumped and not s.grounded and s.air_t < 0.1); await wait(0.15); ok("a slow tap does not float", not s.gliding); await wait(0.15); ok("resting the thumb does", s.gliding and s.air_t < 0.6); up(1, R); await frames(); ok("until it is lifted", not s.gliding)
	await ride(); down(1, R); await slide(1, R, R + Vector2(6, 30), 0.04); up(1, R + Vector2(8, 44)); await frames(); ok("a tap that slides is just a jump", s.jumped and s.slam == 0 and not s.double_used)
	await ride(); down(1, R); drag(1, R + Vector2(0, -60)); up(1, R + Vector2(0, -60)); await frames(); await wait(0.1); ok("so is a flick up from the snow", s.jumped and not s.double_used)
	var last := {}
	for q in [["down", Vector2(0, 60), 1], ["down, the way a thumb does it", Vector2(45, 60), 1], ["left", Vector2(-60, 0), 2], ["down left", Vector2(-60, 40), 2], ["right", Vector2(60, 10), 3], ["down right", Vector2(60, 40), 3]]:
		await ride(0.15); down(2, R); var t0 := t.clock; var way: Vector2 = q[1]
		while s.slam == 0 and t.clock - t0 < 0.3: drag(2, R + way * minf(1.0, (t.clock - t0) / 0.08)); await process_frame
		last[q[0]] = t.clock - t0; ok("swiping %s slams that way, after %.0f ms" % [q[0], last[q[0]] * 1000.0], s.slam == q[2] and last[q[0]] < 0.06); up(2, R + way)
	await ride(0.25); down(2, R); await slide(2, R, R + Vector2(4, -60)); ok("swiping up jumps again", s.double_used and s.slam == 0); up(2, R + Vector2(4, -60)); await frames()
	await ride(0.25); down(2, R); await slide(2, R, R + Vector2(4, -60)); await slide(2, R + Vector2(4, -60), R); ok("the way back of a swipe is not another one", s.double_used and s.slam == 0); up(2, R)
	await ride(); down(1, R); await wait(0.30); await slide(1, R, R + Vector2(0, 60)); ok("jump, rest, swipe, all with one touch", s.slam == 1); up(1, R)
	await ride(0.2); down(2, R); drag(2, R + Vector2(0, 80)); up(2, R + Vector2(0, 80)); await wait(0.03); ok("a swipe between two frames is not lost", s.slam == 1 or s.grounded)
	await ride(); down(1, R); up(1, R); await wait(0.03); ok("nor is a tap", s.jumped)
	# left thumb
	await ride(); var x0 := s.vx; down(0, L); await wait(0.1); ok("a thumb that rests does nothing", absf(s.vx - x0) < 2.0); drag(0, L + Vector2(18, 0)); await wait(0.15); var soft_ := s.vx; ok("dragging turns", soft_ > 10.0 and soft_ < 18.0); drag(0, L + Vector2(60, 0)); await wait(0.15); ok("further out turns harder", s.vx > soft_ * 1.5)
	drag(0, L + Vector2(5, 0)); await wait(0.15); ok("coming back turns the other way, the middle has followed", s.vx < -8.0); up(0, L); await wait(0.25); ok("letting go goes straight", absf(s.vx) < 4.0)
	await ride(); down(0, L); drag(0, L + Vector2(-24, 0)); down(1, R); await frames(); ok("both thumbs in one frame: turns and jumps", s.jumped and s.slam == 0 and s.vx < 0.0); up(1, R); await wait(0.2); down(1, R); await frames(); drag(0, L + Vector2(24, 0)); await wait(0.05); ok("a tap in the air while steering is not a slam", s.slam == 0 and not s.grounded); up(1, R); up(0, L)
	await ride(0.12); down(0, L); drag(0, L + Vector2(44, 0)); await frames(2); ok("in the air a firm turn stays a turn", Touch.bits() == SkiSim.R); drag(0, L + Vector2(82, 0)); await frames(2); ok("a push all the way out falls to that side", Touch.bits() == SkiSim.R | SkiSim.SHIFT); up(0, L)
	await ride(); down(0, L); down(1, Vector2(400, 200)); await frames(); ok("a right thumb that reaches too far still jumps", s.jumped); up(1, L, true); up(0, L, true); await frames(); ok("a lost touch is over", t.fingers.is_empty() and Touch.bits() == 0)
	await ride(0.0); down(0, L); drag(0, L + Vector2(30, 0)); await frames(); await tap(Vector2(820, 22)); ok("the corner pauses", page() == "pause" and not s.jumped and t.fingers.is_empty()); await wait(0.25); await tap(on_screen(line("resume"))); ok("and a tap goes on, without a jump", g.mode == "play" and not s.jumped); up(0, L)
	await ride(); g._die({"why": "rock", "b": 10.0}, Vector3.ZERO); await frames(); await tap(R); ok("no way past a crash too early", g.mode == "dead"); await wait(0.36); await tap(R); ok("then a tap goes on, and is not a jump", g.mode == "play" and g.sim.grounded)
	var k := InputEventKey.new(); k.physical_keycode = KEY_A; k.pressed = true; send(k); await frames(3); ok("a key hides it all in the middle of a ride", not Touch.on and not t.paper.visible and g.mode == "play"); k = k.duplicate(); k.pressed = false; send(k); down(1, R); await frames(3); ok("a finger brings it back, and jumps at once", Touch.on and g.sim.jumped); up(1, R); await frames(); g.rest()

## Rails in black snow: hold a side with the left thumb, tap with the right one. And a slam one beat after a jump, 0.375 s
func _rails() -> void:
	await app.open(Library.find("main/new_moves")); var g := app.game; app.trail = [{"name": "title", "args": {}}]; app._show(null); var s := g.sim
	for way: float in [-1.0, 1.0]:
		for i in 10: up(i, Vector2.ZERO, true)
		g.start(134.0); await frames(); s.ghost_until = 1e9
		while s.rail.is_empty() and s.beat() < 142.0: await process_frame
		var on_it := not s.rail.is_empty(); var x0 := 0.0; down(0, L); drag(0, L + Vector2(24 * way, 0)); await wait(0.1); ok("on a rail the thumb steers nothing (%s at %.1f)" % ["on it" if on_it else "never on it", s.beat()], not s.rail.is_empty() and absf(s.x - g.track.rail_x(s.rail, s.s)) < 0.3)
		x0 = s.x; down(1, R); up(1, R); await frames(3); ok("a side and a tap jump to that side", s.jumped and s.rail.is_empty() and s.slam == 0 and s.vx * way > 10.0); await wait(0.15); ok("and go there", (s.x - x0) * way > 1.0); up(0, L)
	for two: bool in [true, false]:      # lifted and swiped, or all with one touch
		for i in 10: up(i, Vector2.ZERO, true)
		g.start(78.0); await frames(); s.ghost_until = 1e9; var b := s.beat(); down(1, R); if two: await wait(0.06); up(1, R)
		while s.beat() < b + 0.85: await process_frame
		if two: down(1, R)
		await slide(1, R, R + Vector2(4, 50), 0.05); ok("a slam one beat after the jump (%.2f)" % (s.beat() - b), s.slam == 1 and s.beat() < b + 1.2); up(1, R)
	g.rest()

func _hints() -> void:
	ok("hints have their own words", Touch.words("hold SPACE then W") == "SWIPE DOWN on the right" and Touch.words("A D") != "A D" and Touch.words("SPACE + A D") == "DRAG and TAP"); var left := []
	for l in Library.list(Level.MAIN): for q in l.data.tips:
		var w := Touch.words(q[1]); for k in ["SPACE", "SHIFT", "A", "D", "W", "S"]: if k in w.split(" "): left.append(w)
		if Ui.width(Ui.font(600), w.to_lower() + "  " + q[2], 19) + 62.0 > 600.0: left.append("too long: " + w)
	ok("no key is left in any hint %s" % [left], left.is_empty()); Touch.on = false; ok("and keys keep theirs", Touch.words("hold SPACE then W") == "hold SPACE then W"); Touch.on = true

## The autopilot with thumbs: what it wants to press, done by two fingers that take their time, at 60 pictures a second
func _thumbs() -> void:
	var only := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("level="): only = a.substr(6)
	for l in Library.list(Level.MAIN):
		if only != "" and l.id() != only: continue
		await app.open(l); var g := app.game; g.set_process(false); t.set_process(false); app.trail = [{"name": "title", "args": {}}]; app._show(null); g.mode = "play"; await frames()
		var starts := [0.0]; for q in l.data.sections: if q.b > 0: starts.append(q.b)
		var died := []; for b: float in starts: var r := _thumb_ride(g, b, l.data.end_beat + 1.0 if b == 0.0 else b + 20.0); if r != "": died.append(r)
		ok("%s can be ridden with two thumbs %s" % [l.id(), died], died.is_empty()); g.set_process(true); t.set_process(true)
func _ev(e: InputEvent, p: Vector2, i: int) -> void: e.index = i; e.position = p / Touch.css; t._input(e)
func _thumb_ride(g: Game, from: float, stop: float) -> String:
	var s := g.sim; s.reset(from); g.bot.reset(from); t.fingers.clear(); t.moves.clear(); var x := 0.0; var act := 0; var n := 0; var way := Vector2.ZERO; const F := 1.0 / 60.0
	var e: InputEvent = InputEventScreenTouch.new(); e.pressed = true; _ev(e, L, 0)
	while s.alive and s.beat() < stop:
		var k := g.bot.input(s)
		if k & SkiSim.SPACE:
			if act != k: act = k; n = 0; way = Vector2(0, 14) if k & SkiSim.U else (Vector2(0, -14) if k & SkiSim.D else (Vector2(-14, 3) if k & SkiSim.L else (Vector2(14, 3) if k & SkiSim.R else Vector2.ZERO)))
		else:
			var to := (float(k & SkiSim.R != 0) - float(k & SkiSim.L != 0)) * ((40.0 if s.grounded else 82.0) if k & SkiSim.SHIFT else 22.0); x = move_toward(x, to, 20.0)
			var f: Touch.Finger = t.fingers[0]; e = InputEventScreenDrag.new(); _ev(e, Vector2(f.from.x * Touch.css + x, L.y), 0)
		if act:
			if n == 0: e = InputEventScreenTouch.new(); e.pressed = true; _ev(e, R, 1)
			elif n < 5: e = InputEventScreenDrag.new(); _ev(e, R + way * n, 1)
			elif n == 5: e = InputEventScreenTouch.new(); _ev(e, R + way * 5, 1)
			n += 1; if n > 5 and not k & SkiSim.SPACE: act = 0
		t._process(F); var until := s.t + F; Touch.play(s, until); s.run_to(until, Touch.bits()); if s.alive: s.log.clear()
	t.fingers.clear(); return "" if s.alive else "%s at %.1f (from %d)" % [s.log[-1].why, s.beat(), from]
## A phone that is too slow gets less to draw, one that saves its battery gets its picture back
func _speed() -> void:
	var a := Thrift.new(); a.app = app; a.set_process(false); app.add_child(a); a.judge(0.016); ok("a fast phone keeps everything", a.step == 0); a.judge(0.040); a.judge(0.030); ok("a slow one gets less", a.step == 2 and root.scaling_3d_scale < 1.0); a.judge(0.019); a.judge(0.019); ok("until it is fast enough", a.step == 2); a.judge(0.030); a.judge(0.030); ok("and less again when it gets harder", a.step == 4)
	var b := Thrift.new(); b.app = app; b.set_process(false); app.add_child(b); for i in 6: if not b.settled: b.judge(0.0333)
	ok("a fixed 30 pictures a second are left alone", b.settled and b.step == 0); a.use(0); a.queue_free(); b.queue_free(); root.scaling_3d_scale = 1.0; root.msaa_3d = Viewport.MSAA_4X
