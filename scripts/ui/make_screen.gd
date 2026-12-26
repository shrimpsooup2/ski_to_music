class_name MakeScreen
extends Screen
## Pick an .mp3 and how hard, and it becomes a level. Looks and works like the list of levels: places across the top, lines below, facts on the right.
## args.song set: that file is picked and the page asks how hard. Otherwise it shows a folder.

const PLACES := {"music": OS.SYSTEM_DIR_MUSIC, "downloads": OS.SYSTEM_DIR_DOWNLOADS, "desktop": OS.SYSTEM_DIR_DESKTOP}
const WIDE := 460.0
var rows := VBoxContainer.new()
var maker: Maker; var job: Thread                          ## only while a map is being made

## args.dir: the folder shown, "" for the list of drives.
func build() -> void:
	if args.has("song"): _offer(); return
	if not args.has("dir"): args.dir = _first_folder()
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 34); tabs.position = Vector2(Ui.M, Ui.M - 14.0); add_child(tabs)
	for k in PLACES:
		var b := Button.new(); b.text = k; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", Ui.font()); b.add_theme_font_size_override("font_size", 38)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var a := 1.0 if _place(k) == args.dir else 0.38; b.add_theme_color_override("font_color", Color(1, 1, 1, a)); b.add_theme_color_override("font_hover_color", Color(1, 1, 1, maxf(a, 0.75))); b.pressed.connect(open.bind(_place(k))); tabs.add_child(b)
	var scroll := ScrollContainer.new(); scroll.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE); scroll.offset_left = Ui.M; scroll.offset_right = Ui.M + WIDE + 10.0; scroll.offset_top = 150.0; scroll.offset_bottom = -Ui.M
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; scroll.follow_focus = true; scroll.scroll_deadzone = 12; add_child(scroll); scroll.add_child(rows); rows.add_theme_constant_override("separation", 6)
	_fill()

func _fill() -> void:
	var dir: String = args.dir
	if dir == "":
		for i in DirAccess.get_drive_count(): var d := DirAccess.get_drive_name(i); _line(d.to_lower(), open.bind(d + "/"), "drive")
		return
	_line("up a folder", up)
	var at := DirAccess.open(dir)
	if at == null: rows.add_child(Ui.label("this folder will not open", 18, 0.7)); return
	for folder in _sorted(at.get_directories()): _line(folder, open.bind(dir.path_join(folder)), "folder")
	var songs := _sorted(Array(at.get_files()).filter(func(f: String) -> bool: return f.get_extension().to_lower() == "mp3"))
	for file in songs: _line(file, pick.bind(dir.path_join(file)), "mp3")
	if songs.is_empty(): rows.add_child(Ui.label("no mp3 in this folder", 18, 0.7))

func _line(title: String, act: Callable, what := "") -> void: rows.add_child(Item.make(title, act, 26, WIDE).with(what))
func _sorted(names: Array) -> Array: var a := Array(names); a.sort_custom(func(p: String, q: String) -> bool: return p.naturalnocasecmp_to(q) < 0); return a
func _place(k: String) -> String: return OS.get_system_dir(PLACES[k]).replace("\\", "/")
func _first_folder() -> String:
	if Profile.data.folder != "" and DirAccess.dir_exists_absolute(Profile.data.folder): return Profile.data.folder
	return _place("music")

func open(dir: String) -> void: args = {"dir": dir}; app.redo(args)
func up() -> void:
	var dir: String = args.dir
	var above := dir.trim_suffix("/").get_base_dir()
	open("" if above == "" or above == dir.trim_suffix("/") else (above + "/" if above.ends_with(":") else above))

# ------------------------------------------------------------------ making one
func pick(path: String) -> void:
	Profile.data.folder = args.dir; Profile.save()
	app.redo({"dir": args.dir, "song": path, "line": Level.PISTES.keys().find(Profile.data.piste), "was": args.get("line", 0)})

func _offer() -> void:
	_title()
	for p: String in Level.PISTES: var i := Item.make(p, make.bind(p), 30, WIDE); i.piste = p; add(i)
	add(Item.make("back", cancel))

func working() -> bool: return job != null

func _title() -> void: head(Ui.fit(Ui.font(), args.song.get_file().get_basename().to_lower(), 54, size.x - Ui.M * 2.0), 54, 58.0)

func make(piste: String) -> void:
	if job: return
	maker = Maker.new(); job = Thread.new()
	Profile.data.piste = piste; Profile.save()
	for c in col.get_children(): col.remove_child(c); c.queue_free()
	_title(); add(Ui.space(30.0))                               # room for the progress bar
	var stop := Item.make("stop", cancel); add(stop); stop.grab_focus()
	job.start(maker.make.bind(args.song, piste))

func _process(dt: float) -> void:
	super(dt)
	if job == null or job.is_alive(): return
	var got: Dictionary = job.wait_to_finish(); job = null
	if got.ok: _made(got.level)
	else: app.say(got.why); app.redo(args)

## Over to "yours", with the new level picked: enter rides it.
func _made(l: Level) -> void:
	var at := 0; var all := Library.list(Level.MINE)
	for i in all.size(): if all[i].key() == l.key(): at = i
	app.trail.pop_back(); app.say("your map is ready"); app.go("levels", {"tab": Level.MINE, "line": at})

func cancel() -> void:
	if job: _give_up(); app.redo(args)
	elif args.has("song"): app.redo({"dir": args.dir, "line": args.was})
	else: app.back()
func _give_up() -> void:
	if job: maker.stop = true; job.wait_to_finish(); job = null
func _exit_tree() -> void: _give_up()

func _input(e: InputEvent) -> void:
	if job or args.has("song"): return
	var way := 1 if e.is_action_pressed("ui_right") else (-1 if e.is_action_pressed("ui_left") else 0)
	if not way: return
	get_viewport().set_input_as_handled()
	var k := PLACES.keys(); var now := k.map(_place).find(args.dir)
	open(_place(k[wrapi((now if now >= 0 else (-1 if way > 0 else 0)) + way, 0, k.size())]))

func paint() -> void:
	draw_rect(Rect2(Vector2(-20, 0), size + Vector2(40, 0)), Color(Ui.INK, 0.45)); Ui.shade(self, Rect2(0, 0, size.x * 0.6, size.y), 0.55, 0.0, true); Ui.shade(self, Rect2(size.x * 0.55, 0, size.x * 0.45, size.y), 0.0, 0.85, true)
	var f := Ui.font(); var x := size.x - Ui.M; var y := size.y - Ui.M
	if job:
		var w := 340.0; var at := y - 74.0
		Ui.text(self, f, Vector2(Ui.M, at - 14.0), maker.stage, 19, 0.75)
		draw_rect(Rect2(Ui.M, at, w, 2), Color(1, 1, 1, 0.16)); draw_rect(Rect2(Ui.M, at, w * maker.done, 2), Color.WHITE)
		Ui.text(self, Ui.font(500), Vector2(Ui.M + w, at - 14.0), "%d%%" % int(maker.done * 100.0), 17, 1.0, 1.0)
		return
	if args.has("song"):
		Ui.text(self, f, Vector2(x, y), "harder means more things, closer to every beat", 18, 0.75, 1.0)
		Ui.text(self, f, Vector2(x, y - 58.0), "how hard?", 54, 1.0, 1.0)
		return
	Ui.text(self, f, Vector2(x, y), "pick an mp3, it becomes a level in yours", 18, 0.75, 1.0)
	Ui.text(self, f, Vector2(x, y - 34.0), "best with a steady beat", 16, 0.6, 1.0)
	Ui.text(self, f, Vector2(x, y - 92.0), "make a map", 54, 1.0, 1.0)
	Ui.text(self, f, Vector2(x, y - 150.0), Ui.fit(f, args.dir.to_lower() if args.dir != "" else "this computer", 19, size.x * 0.45), 19, 0.75, 1.0)
