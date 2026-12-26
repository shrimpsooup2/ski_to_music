class_name App
extends Node
## The whole thing. Holds one Game (a ride through one level) and puts the menus in front of it.
## The menus follow the game: whatever starts, pauses or finishes a ride, the right page shows up by itself.

const START := "main/black_snow"           ## behind the title the first time you play
var SCREENS := {"title": TitleScreen, "levels": LevelsScreen, "gear": GearScreen, "editor": EditorScreen, "make": MakeScreen, "settings": SettingsScreen, "pause": PauseScreen, "result": ResultScreen}
var game: Game; var screen: Screen; var home := "levels"                   ## where leaving a ride brings you
var trail: Array[Dictionary] = []                                          ## pages you came through: {"name", "args"}
var layer := CanvasLayer.new(); var movie := false; var busy := false; var _click := AudioStreamPlayer.new(); var _hum := AudioStreamPlayer.new()

func _ready() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)      # dev flags: -- level=main/shiawase from=60 to=70 bot wear=shape:box,ride:board
	movie = movie or OS.has_feature("movie"); Profile.frozen = Profile.frozen or movie; Profile.read()
	for q in o.get("wear", "").split(",", false): Profile.frozen = true; Profile.data.wear[q.get_slice(":", 0)] = q.get_slice(":", 1)
	_sound(); _keys(); layer.layer = 4; add_child(layer); add_child(Touch.new()); settle()
	var l := Library.find(o.get("level", Profile.data.last)); if l == null: l = Library.find(START)
	await open(l); game.use_bot = o.has("bot"); game.stop_beat = float(o.get("to", 1e9))
	if o.has("from"): game.start(float(o.from))
	else: go("title")

func _sound() -> void:
	for n in ["music", "fx"]: if AudioServer.get_bus_index(n) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	if AudioServer.get_bus_effect_count(0) == 0: var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.6; lim.release = 0.08; AudioServer.add_bus_effect(0, lim)
	_click.stream = load("res://assets/audio/close.ogg"); _click.bus = "fx"; _click.volume_db = -17.0; _click.pitch_scale = 1.5; add_child(_click)
	var h: AudioStreamOggVorbis = load("res://assets/audio/title.ogg"); h.loop = true; _hum.stream = h; _hum.bus = "music"; _hum.volume_db = -60.0; add_child(_hum)
func _process(dt: float) -> void:          # the quiet part of the first song, behind the menus. Gone in a moment when a ride starts
	var on := game != null and game.mode == "title" and not movie
	if on and not _hum.playing: _hum.play()
	_hum.volume_db = move_toward(_hum.volume_db, -5.0 if on else -60.0, dt * (26.0 if on else 190.0))
	if not on and _hum.playing and _hum.volume_db < -59.0: _hum.stop()
func _keys() -> void:                      # menus also listen to wasd
	for q in [["ui_up", KEY_W], ["ui_down", KEY_S], ["ui_left", KEY_A], ["ui_right", KEY_D]]: var e := InputEventKey.new(); e.physical_keycode = q[1]; if not InputMap.action_has_event(q[0], e): InputMap.action_add_event(q[0], e)
func settle() -> void:                     ## puts the settings into effect
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("music"), linear_to_db(maxf(0.0001, Profile.setting("music")))); AudioServer.set_bus_volume_db(AudioServer.get_bus_index("fx"), linear_to_db(maxf(0.0001, Profile.setting("effects"))) - 1.5)
	if game: game.set_soft(Profile.setting("soft"))
	if movie or OS.has_feature("web") or DisplayServer.get_name() == "headless": return
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN; if full != Profile.setting("full"): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Profile.setting("full") else DisplayServer.WINDOW_MODE_WINDOWED)

# ------------------------------------------------------------------ riding
## Builds a level, unless it is the one already standing there.
func open(l: Level) -> void:
	if game and game.level.key() == l.key() and game.level.mark() == l.mark(): return
	busy = true; _show(null)
	if game: var old := game; game = null; old.queue_free(); await old.tree_exited
	game = Game.new(); game.level = l; game.movie = movie; game.turned.connect(_on_turned); add_child(game)
	while game.mode == "load": await get_tree().process_frame
	settle(); busy = false
## then: the page you get back to afterwards
func ride(l: Level, from := 0.0, then := "levels") -> void:
	if busy: return
	home = then; Profile.data.last = l.key(); Profile.save(); await open(l); game.start(from); _click.pitch_scale = 1.5
func leave() -> void:                      ## out of a ride, back to the page it started from
	game.rest(); trail = trail.filter(func(q): return q.name not in ["pause", "settings", "result"])
	if trail.is_empty(): trail = [{"name": "title", "args": {}}]
	_show(trail[-1])
func _on_turned(mode: String) -> void:
	match mode:
		"play": _show(null); trail = trail.filter(func(q): return q.name not in ["pause", "settings", "result"])
		"pause": go("pause")
		"win": go("result")

# ------------------------------------------------------------------ pages
func go(page: String, args := {}) -> void: trail.append({"name": page, "args": args.duplicate()}); _show(trail[-1])
func back() -> void:
	if trail.size() > 1: trail.pop_back(); _show(trail[-1])
func redo(args: Dictionary) -> void: trail[-1].args = args; _show(trail[-1])      ## the same page again, with something changed
func _show(q: Variant) -> void:
	if screen: screen.queue_free(); layer.remove_child(screen); screen = null
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if q == null and game and game.mode == "play" and not movie else Input.MOUSE_MODE_VISIBLE
	if q == null: return
	screen = SCREENS[q.name].new(); screen.app = self; screen.args = q.args; layer.add_child(screen)
## Waits for a slow answer. If the player has left the page by then, nobody hears it.
func ask(job: Callable, then: Callable) -> void:
	var who := screen; var a: Variant = await job.call()
	if is_instance_valid(who) and who == screen: then.call(a)
func say(s: String) -> void: game.hud.say(s)
func tick() -> void: if screen and screen.t > 0.1: _click.play()
func quit() -> void: get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if busy or not game: return
	if screen and e.is_action_pressed("ui_cancel"): screen.cancel(); get_viewport().set_input_as_handled(); return
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_M: var i := AudioServer.get_bus_index("Master"); AudioServer.set_bus_mute(i, not AudioServer.is_bus_mute(i)); say("sound off" if AudioServer.is_bus_mute(i) else "sound on")
		KEY_F: Profile.set_setting("soft", not Profile.setting("soft")); settle(); say("soft flashes" if Profile.setting("soft") else "full flashes")
