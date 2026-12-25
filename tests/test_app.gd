extends SceneTree
## godot --headless -s tests/test_app.gd    levels, progress, drafts, online and the way through the menus. Uses its own folder, never your saves.
const ROOT := "user://test"
var bad := 0; var app: Node
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func _init() -> void: _run()

class Fake extends Online.Host:      # a server in a box
	var shelf := {}
	func connected() -> bool: return true
	func browse(_s: String, _p: int) -> Dictionary: await Engine.get_main_loop().process_frame; return {"ok": true, "levels": shelf.values().map(func(l): return {"id": l.id, "title": l.title, "piste": "red"}), "more": false}
	func fetch(id: String) -> Dictionary: await Engine.get_main_loop().process_frame; return {"ok": true, "level": shelf[id]} if shelf.has(id) else Online.no("gone")
	func publish(l: Dictionary) -> Dictionary: shelf[l.id] = l; return {"ok": true, "id": l.id}

func wipe(p: String) -> void:
	for d in DirAccess.get_directories_at(p): wipe(p.path_join(d))
	for f in DirAccess.get_files_at(p): DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)
func page() -> String: return "" if app.screen == null else app.trail[-1].name
func press(k: Key) -> void:
	for down in [true, false]: var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e); await process_frame
	await process_frame
func choose(title: String) -> void:
	for i in app.screen.items(): if i.title == title: i.grab_focus(); await process_frame; await press(KEY_ENTER); return
	ok("there is a line called " + title, false)

func _run() -> void:
	await process_frame; Library.root = ROOT; if DirAccess.dir_exists_absolute(ROOT): wipe(ROOT)
	_levels(); await _online(); _gear()
	Profile.data = Profile.FRESH.duplicate(true); Profile.save(); await _menus()
	wipe(ROOT); print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)

func _levels() -> void:
	for l in Library.list(Level.MAIN): ok("main level %s is clean %s" % [l.id(), l.problems], l.ok())
	ok("the levels follow each other", Library.list(Level.MAIN)[0].id() == "black_snow" and Library.find("main/new_moves") != null and Library.after(Library.find("main/new_moves")) == null and Library.after(Library.find("main/black_snow")).id() == "first_tracks" and Library.after(Library.find("main/first_tracks")).id() == "shiawase" and Library.after(Library.find("main/shiawase")) == null)
	var good: Dictionary = Library.find("main/shiawase").data.duplicate(true); good.music = "song.ogg"; ok("the same level is fine from outside", Level.of(good, Level.ONLINE).ok())
	var hurt := {"id": "../../x", "title": "", "music": "../song.ogg", "bpm": 0, "end_beat": INF, "last_beat": "many", "speed": [], "width": [[0, 0.0]], "center": [[8, 0], [2, 0]], "walls": [[0, "lava"]], "sections": [{"b": 0, "sky": "none"}], "events": [{"b": 4, "t": "gap", "len": 900}], "format": 99, "tips": [[1, 2, 3]], "energy": {}}
	for k in hurt: var d := good.duplicate(true); d[k] = hurt[k]; ok("refuses a bad %s" % k, not Level.of(d, Level.ONLINE).ok())
	var rng := RandomNumberGenerator.new(); rng.seed = 3; var junk: Array = [null, -1, 1e30, NAN, "", [], {}, [null], [[]], [{}], true, [[0, null]]]
	for i in 400: var d := good.duplicate(true); for n in 3: d[d.keys()[rng.randi() % d.size()]] = junk[rng.randi() % junk.size()]; var l := Level.of(d, Level.ONLINE); if l.ok(): Track.from(l.data); l.seconds()
	for q in [null, 7, "x", []]: ok("refuses %s" % [q], not Level.of(q, Level.ONLINE).ok())
	# making one
	var d := Draft.fresh("My First Level!"); ok("a new level is clean %s" % [d.level.problems], d.level.ok()); ok("and gets a tidy id", d.level.id() == "my_first_level_"); var m := d.level.mark()
	d.put("center", 16.0, 5.0); d.add({"b": 20, "t": "rock", "x": 0.2}); ok("changes change the mark", d.level.mark() != m); d.undo(); d.undo(); ok("undo goes all the way back", d.level.mark() == m and not d.undo()); d.redo(); d.redo(); ok("redo too", d.level.data.events.size() == 2 and d.level.data.center.size() == 2)
	d.put("width", 8.0, 0.5); ok("a lane that is too narrow is pointed out", not d.level.ok()); d.undo(); ok("and fine again after undo", d.level.ok())
	ok("saves", d.save()); var l := Library.find("mine/my_first_level_"); ok("and is found again, unchanged", l != null and l.mark() == d.level.mark()); ok("the next one gets another id", Draft.fresh("My First Level!").level.id() == "my_first_level__2")
	ok("a main level can not be overwritten", not Library.find("main/shiawase").save()); ok("but copied", Draft.copy(Library.find("main/shiawase")).level.source == Level.MINE)
	Track.from(l.data)
	# progress
	Profile.rode(l, 0.4, false); Profile.rode(l, 0.2, false); ok("keeps the best run", Profile.run(l).best == 0.4 and Profile.run(l).tries == 2); Profile.read(); ok("remembers it", is_equal_approx(Profile.run(l).best, 0.4))
	ok("you have to finish a level before you publish it", Online.cannot_publish(l) != ""); Profile.rode(l, 1.0, true, 0.8); ok("then you can", Online.cannot_publish(l) == ""); d.put("center", 30.0, -4.0); ok("a changed course starts from nothing", not Profile.run(d.level).done)
	var f := FileAccess.open(Profile.path(), FileAccess.WRITE); f.store_string("{\"settings\": 4, \"last\": [], \"runs\": {\"mine/x\""); f.close(); Profile.read(); ok("a broken save file is a fresh start", Profile.data == Profile.FRESH)
	Profile.rode(l, 1.0, true, 0.8)

func _online() -> void:
	ok("not connected says so", not (await Online.browse()).ok); Online.host = Fake.new(); var l := Library.find("mine/my_first_level_")
	ok("publishes", (await Online.publish(l)).ok); ok("lists", (await Online.browse()).levels.size() == 1)
	var a := await Online.fetch(l.id()); ok("downloads, checks and keeps it", a.ok and Library.find("online/" + l.id()) != null)
	var evil: Dictionary = l.data.duplicate(true); evil.id = "evil"; evil.music = "res://main.tscn"; Online.host.shelf.evil = evil; ok("keeps a bad one out", not (await Online.fetch("evil")).ok and Library.list(Level.ONLINE).size() == 1)

func _gear() -> void:
	Profile.data = Profile.FRESH.duplicate(true); var o := Gear.outfit(); ok("everybody starts as the orange bean on skis", o.shape.id == "bean" and o.body.id == "orange" and o.ride.id == "skis")
	for s in Gear.SLOTS:
		var ids: Array = Gear.ITEMS[s].map(func(q): return q.id); var names: Array = Gear.ITEMS[s].map(func(q): return q.name); var twice := func(l: Array) -> bool: return range(l.size()).any(func(i): return l.find(l[i]) != i)
		ok("%d in %s, no two alike" % [ids.size(), s], not twice.call(ids) and not twice.call(names) and names.all(func(n): return n == n.to_lower()))
	for q in Gear.ITEMS.shape: var f := Figure.make(q.id); var a: AABB = f.mesh.get_aabb(); ok("%s has the proportions of the bean" % q.id, absf(a.size.y / Figure.TALL - 1.0) < 0.08 and absf(a.size.x / Figure.WIDE - 1.0) < 0.15 and a.size.z < Figure.WIDE * 1.15); ok("%s stands on the ground and is as tall as it says" % q.id, absf(a.position.y) < 0.005 and absf(a.end.y - f.height) < 0.012)
	var k := Skier.new(); root.add_child(k); var bad_ := []
	for ride in ["skis", "board"]: for q in Gear.ITEMS[ride]:
		for u in q: if u not in ["id", "name", "form"] and not Ski.LOOK.has(u): bad_.append(u)
		for u in q.get("form", {}): if not Ski.FORM.has(u) or typeof(q.form[u]) != typeof(Ski.FORM[u]): bad_.append(u)
		Profile.data.wear = {"ride": ride, ride: q.id, "shape": Gear.ITEMS.shape.pick_random().id, "body": "blue"}; k.wear(Gear.outfit()); var one: Ski = k.board if ride == "board" else k.skis[0]; var a: AABB = one.model.mesh.get_aabb()
		ok("%s %s has a sound size" % [ride, q.id], a.size.z > 1.8 and a.size.z < 2.7 and a.size.x < 0.55 and a.position.y > -0.01 and a.end.y < 0.32); ok("and only that is on", k.board.visible == (ride == "board") and k.skis[0].visible == (ride == "skis") and k.ski_mat.size() == (1 if ride == "board" else 2) and one.mat.get_shader_parameter("tint") == Gear.worn("body").color)
		for st in ["ride", "air", "glide", "dive", "slam", "slamside", "grind", "title", "win", "dead"]: for i in 12: k.animate(0.016, st, 1.0, true, 3.0, i * 0.1, 0.8, 5.0)
		var at := k.edge_point(); ok("and rides", at.is_finite() and k.prints().is_finite() and k.tip(0).is_finite() and k.tip(1).is_finite() and k.edge_line().is_normalized() and absf(at.x) < 1.5)
	for q in Gear.ITEMS.paint: for u in q: if u not in ["id", "name"] and not (Ski.LOOK.get(u) is Color): bad_.append(u)
	ok("styles and paints only name what there is %s" % [bad_], bad_.is_empty()); k.free()
	Profile.data.wear = {"shape": "gone", "ride": 7, "paint": null, "board": "../x"}; o = Gear.outfit(); ok("things that are gone fall back", o.shape.id == "bean" and o.ride.id == "skis" and o.paint.id == "matching" and Gear.shown("skis") and not Gear.shown("board"))

func _customize() -> void:
	var line := func(t: String) -> Item: return app.screen.items().filter(func(i): return i.title == t and i.visible)[0]
	await choose("customize"); ok("customize opens", page() == "gear" and app.game.near); var row: Item = line.call("shape"); row.grab_focus(); await press(KEY_D); ok("d takes the next shape", Gear.worn("shape").id == "box" and row.value == "box" and app.game.skier.figure == Figure.make("box")); await press(KEY_A); await press(KEY_A); ok("a goes back and round", Gear.worn("shape").id == "egg")
	await press(KEY_S); await press(KEY_D); ok("s, d: another color, and matching skis", Gear.worn("body").id == "yellow" and app.game.skier.skis[0].mat.get_shader_parameter("tint") == Gear.worn("body").color and not app.game.near_ride)
	await press(KEY_S); await press(KEY_D); ok("onto a snowboard", Gear.worn("ride").id == "board" and app.game.skier.boarding and app.game.near_ride); await press(KEY_S); await press(KEY_D); ok("the styles are those of boards now", root.gui_get_focus_owner() == line.call("style") and Gear.worn("board").id == "carve" and not Profile.data.wear.has("skis"))
	(line.call("paint") as Item).picked.emit(3); ok("a click on a dot picks it", Gear.worn("paint").id == "gold"); await press(KEY_ESCAPE); ok("esc leaves", page() == "title" and not app.game.near and not app.game.near_ride)
	Profile.read(); ok("and it is all remembered", Gear.worn("shape").id == "egg" and Gear.worn("board").id == "carve" and Gear.worn("paint").id == "gold")

func _menus() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	while app.screen == null: await process_frame
	ok("opens on the title", page() == "title"); await process_frame
	await _customize()
	for p in ["customize", "settings", "online"]: await choose(p); ok("%s opens" % p, page() != "title"); await press(KEY_ESCAPE); ok("and esc goes back", page() == "title")
	await choose("editor"); ok("the editor opens", page() == "editor" and app.game.mode == "edit"); await press(KEY_D); await press(KEY_D); ok("d moves along the song", is_equal_approx(app.game.sim.beat(), 2.0)); await press(KEY_SPACE)
	ok("space rides from there", app.game.mode == "play" and app.home == "editor"); await press(KEY_ESCAPE); ok("esc pauses", page() == "pause"); await choose("back to the editor"); ok("and leads back to the same beat", page() == "editor" and is_equal_approx(app.game.sim.beat(), 2.0)); await press(KEY_ESCAPE)
	for i in 3: await process_frame
	ok("the title has music, and shows the first level", app._hum.playing and app.game.level.id() == "black_snow"); await choose("play"); while app.busy: await process_frame
	ok("the very first play goes straight into the first level", app.game.mode == "play" and app.game.level.id() == "black_snow" and app.game.sim.beat() < 1.0 and app.game.slow > 1.0); await press(KEY_ESCAPE); await choose("leave")
	ok("leaving it leads to the list of levels", page() == "levels" and app.screen.list.size() == 3); await press(KEY_ESCAPE); await choose("play"); ok("from then on play lists the main levels", page() == "levels" and app.game.mode != "play" and app.screen.list.size() == 3)
	await press(KEY_D); ok("d switches to your levels", app.trail[-1].args.tab == "mine" and app.screen.list.size() == 1); await choose("My First Level!"); while app.busy: await process_frame
	ok("a home-made level can be ridden", app.game.mode == "play" and app.game.level.key() == "mine/my_first_level_"); app.game.use_bot = true
	await press(KEY_ESCAPE); await choose("settings"); await press(KEY_ESCAPE); ok("settings lead back to pause", page() == "pause"); await choose("resume"); ok("resume", app.game.mode == "play")
	app.game.sim.alive = true; app.game._win(); await process_frame; ok("finishing shows the result", page() == "result"); await choose("levels"); ok("and leads back to the list", page() == "levels" and app.trail.size() == 2)
	await press(KEY_ESCAPE); ok("esc to the title", page() == "title"); app.game.start(); app.game.checkpoint = 0.0; for i in 3: await process_frame
	var n: int = Profile.run(app.game.level).tries; app.game.use_bot = false; app.game._die({"why": "rock", "b": 10.0}, Vector3.ZERO); ok("a crash counts once", Profile.run(app.game.level).tries == n + 1); await press(KEY_ESCAPE); ok("esc after a crash pauses", page() == "pause" and app.game.mode == "pause"); app.game.restart(); ok("r starts over", app.game.mode == "play" and app.game.tries == 1)
	app.queue_free(); await process_frame; await process_frame; ok("nothing is left behind (%d loose nodes)" % Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) < 5)
