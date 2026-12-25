class_name LevelsScreen
extends Screen
## Every level from every source. The three lists work the same, only where they come from differs.

const TABS := {"main": "main", "mine": "yours", "online": "online"}
const EMPTY := {"mine": "levels you make will show up here", "online": ""}
var list: Array[Level] = []; var rows := VBoxContainer.new(); var note := Ui.label("", 18, 0.7)

func build() -> void:
	if not args.has("tab"): args.tab = Level.MAIN
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 34); tabs.position = Vector2(Ui.M, Ui.M - 14.0); add_child(tabs)
	for k in TABS:
		var b := Button.new(); b.text = TABS[k]; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", Ui.font()); b.add_theme_font_size_override("font_size", 38)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		var a := 1.0 if k == args.tab else 0.38; b.add_theme_color_override("font_color", Color(1, 1, 1, a)); b.add_theme_color_override("font_hover_color", Color(1, 1, 1, maxf(a, 0.75))); b.pressed.connect(tab.bind(k)); tabs.add_child(b)
	list = Library.list(args.tab)
	var scroll := ScrollContainer.new(); scroll.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE); scroll.offset_left = Ui.M; scroll.offset_right = Ui.M + 470.0; scroll.offset_top = 150.0; scroll.offset_bottom = -Ui.M
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER; scroll.follow_focus = true; scroll.scroll_deadzone = 12; add_child(scroll); scroll.add_child(rows); rows.add_theme_constant_override("separation", 6)
	for l in list:
		var r := Profile.run(l) if l.ok() else {}; var how := "broken" if not l.ok() else ("done" if r.done else ("%d%%" % int(r.best * 100.0) if r.best > 0.0 else ""))
		var i := Item.make(l.title(), ride.bind(l), 30, 460.0).with(how); i.piste = l.about("piste"); rows.add_child(i)
	if not args.has("line"):      # start on the level you played last
		for i in list.size(): if app.game and list[i].key() == app.game.level.key(): args.line = i
	note.text = EMPTY.get(args.tab, "") if list.is_empty() else ""; rows.add_child(note)
	if args.tab == Level.MINE and list.is_empty(): rows.add_child(Item.make("open the editor", app.go.bind("editor"), 24, 460.0))
	if args.tab == Level.ONLINE: app.ask(Online.browse, _found)
func _found(a: Dictionary) -> void:
	if not a.ok: note.text = a.why; return
	note.text = "" if a.levels.size() else "nothing here yet"
	for q: Dictionary in a.levels:
		if Library.find(Level.ONLINE + "/" + str(q.id)): continue      # already downloaded, so already in the list
		var i := Item.make(str(q.title), _get_it.bind(str(q.id)), 30, 460.0).with(str(q.get("author", ""))); i.piste = str(q.get("piste", "blue")); rows.add_child(i)
	if get_viewport().gui_get_focus_owner() == null: _pick()
func _get_it(id: String) -> void: app.say("downloading"); app.ask(Online.fetch.bind(id), func(a): if a.ok: ride(a.level) else: app.say(a.why))
func ride(l: Level) -> void:
	if l.ok(): app.ride(l)
	else: app.say(l.problems[0])
func tab(k: String) -> void: if k != args.tab: args = {"tab": k}; app.redo(args)
func _input(e: InputEvent) -> void:
	var way := 1 if e.is_action_pressed("ui_right") else (-1 if e.is_action_pressed("ui_left") else 0)
	if way: get_viewport().set_input_as_handled(); var k := TABS.keys(); tab(k[wrapi(k.find(args.tab) + way, 0, k.size())])
func paint() -> void:
	draw_rect(Rect2(Vector2(-20, 0), size + Vector2(40, 0)), Color(Ui.INK, 0.45)); Ui.shade(self, Rect2(0, 0, size.x * 0.6, size.y), 0.55, 0.0, true); Ui.shade(self, Rect2(size.x * 0.55, 0, size.x * 0.45, size.y), 0.0, 0.85, true)
	var at: int = args.get("line", 0)
	if at >= list.size(): return
	var l := list[at]; var x := size.x - Ui.M; var y := size.y - Ui.M; var f := Ui.font()
	if not l.ok(): Ui.text(self, f, Vector2(x, y), l.problems[0], 18, 0.75, 1.0); return
	var r := Profile.run(l); var facts := [["piste", l.about("piste")], ["length", Ui.clock(l.seconds())], ["tempo", "%d bpm" % int(l.data.bpm)]]
	if r.tries: facts.append_array([["attempts", str(int(r.tries))], ["best", "%d%%" % int(r.best * 100.0)]])
	if r.done: facts.append(["on beat", "%d%%" % int(r.on_beat * 100.0)])
	for i in facts.size():
		var yy := y - (facts.size() - 1 - i) * 34.0; draw_rect(Rect2(x - 280, yy - 23, 280, 1), Color(1, 1, 1, 0.16)); Ui.text(self, f, Vector2(x - 280, yy), facts[i][0], 17, 0.62); Ui.text(self, Ui.font(500), Vector2(x, yy), facts[i][1], 17, 1.0, 1.0)
	var top := y - facts.size() * 34.0 - 14.0; Ui.text(self, f, Vector2(x, top), l.title(), 54, 1.0, 1.0); Ui.text(self, f, Vector2(x, top - 58.0), l.about("artist"), 19, 0.75, 1.0)
	if l.song_path() == "": Ui.text(self, f, Vector2(x, top - 92.0), "silent until you add the song", 16, 0.6, 1.0)
