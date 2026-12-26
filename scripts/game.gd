class_name Game
extends Node3D
## One ride down one level. Glue: input -> SkiSim -> skier, camera, effects, sound. App decides which level and shows the menus.
## The song is the clock. sim time == song time, always.

signal turned(mode: String)
## A crash normally just shows how far you got. Once in a while it shows one of these instead.
const JOKE_EVERY := 6
const JOKES := {
	"any": [":(", ":(", ":/", "ow"],
	"wall": ["the mountain wins this one"], "tree": ["the tree is fine"], "rock": ["it has been there for 40 million years"], "log": ["that was the jump one"],
	"arch": ["it did say to duck"], "fall": ["there was supposed to be more mountain"], "cliff": ["one more metre"], "pillar": ["nice ice"], "ice": ["harder"], "drop": ["heads up"], "timber": ["it did say timber"],
}
## one light colour per part of the song
const ACCENT := {"bluehour": Color(0.25, 0.55, 1.0), "dawn": Color(1.0, 0.55, 0.18), "gather": Color(0.55, 0.75, 1.0), "storm": Color(0.30, 0.80, 1.0), "day": Color(0.06, 0.46, 1.0), "cave": Color(0.10, 0.90, 1.0),
	"dusk": Color(1.0, 0.20, 0.55), "night": Color(0.45, 0.28, 1.0), "nightstorm": Color(0.35, 0.60, 1.0), "crimson": Color(1.0, 0.10, 0.06), "sunrise": Color(1.0, 0.62, 0.16)}

var track: Track; var sim: SkiSim; var bot: SkiBot; var world := World.new(); var skier := Skier.new()
var cam := Camera3D.new(); var fx := Fx.new(); var over := Overlay.new(); var hud := Hud.new(); var post := ColorRect.new(); var pm: ShaderMaterial
var slow := 0.0; var shot := []   ## a slow opening: how many seconds, and where the camera stood
var skip := 0.0   ## seconds of the song file before beat 0
var duck := 0.0   ## the song steps back for a moment when you slam
var music := AudioStreamPlayer.new(); var sfx := {}; var carve := AudioStreamPlayer.new(); var wind := AudioStreamPlayer.new(); var grind := AudioStreamPlayer.new()
var level: Level; var tune: AudioStream; var result := {}; var began := 0.0      ## set level before adding this to the tree
var pace := 0.0; var rush := 0.0      ## pace: the speed you are used to by now. rush: how much faster (or slower, below 0) it just got
var near := false; var nearness := 0.0; var near_ride := false; var rideness := 0.0                                        ## camera close to the rider, for the customize page. near_ride: at what it rides
## load, title (standing at the top), play, dead, pause, win, edit (standing still anywhere on the course)
var mode := "load":
	set(m): var same := m == mode; mode = m; hud.show_mode(m); if not same: turned.emit(m)
var song := 0.0; var from_beat := 0.0; var checkpoint := 0.0; var dead_t := 0.0; var end_t := 0.0
var tries := 1; var moves := 0; var on_beat := 0; var flat := 0; var streak := 0; var gates := {}; var line_up := 0      ## gates: the slalom gates ridden through so far. line_up: how many in a row, rings count too
var seen := {}
var imp := 0.0; var imp_kind := 0; var dim := 0.0; var plunge := 0.0; var ghost_t := 0.0; var deaths := 0; var accent := Color.WHITE
var drift := 0.0; var sunlit := 1.0; var trauma := 0.0; var punch := 0.0; var punch_v := 0.0; var shock := -1.0; var shock_amp := 0.0; var aberr := 0.0; var flash := 0.0; var groove := 0.0; var soft := false
var freeze := 0.0; var lag := 0.0; var hist: Array = []; var cam_pos := Vector3.ZERO; var cam_look := Vector3.ZERO; var cam_roll := 0.0; var cam_h := 0.0; var cam_floor := 0.0; var last_p := Vector3.ZERO; var title_f := 1.0
var shadow := MeshInstance3D.new(); var snow := Snow.new();
var dead_v := Vector3.ZERO; var dead_p := Vector3.ZERO; var dead_spin := Vector3.ZERO; var dead_why := ""; var scrape_t := 0.0
const SIZE := 1.18
var use_bot := false; var stop_beat := 1e9; var movie := false; var last_msg := ""; var pausing := false

func _ready() -> void:
	var cl := CanvasLayer.new(); cl.layer = 1; add_child(cl); pm = ShaderMaterial.new(); pm.shader = preload("res://shaders/post.gdshader"); post.material = pm; post.set_anchors_preset(Control.PRESET_FULL_RECT); post.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(post)
	var cl2 := CanvasLayer.new(); cl2.layer = 2; add_child(cl2); cl2.add_child(over)
	var cl3 := CanvasLayer.new(); cl3.layer = 3; add_child(cl3); cl3.add_child(hud)
	cam.far = 7000.0; cam.near = 0.12; cam.fov = 74.0; add_child(cam); cam.make_current(); over.cam = cam; add_child(world)
	_audio()
	track = Track.from(level.data); tune = level.song(); skip = level.data.get("offset", 0.0); slow = level.data.get("opening", 0.0) * track.spb; sim = SkiSim.new(track); hud.title = level.title()
	world.progress.connect(func(f): hud.load_f = f; hud.queue_redraw())
	await get_tree().process_frame; await get_tree().process_frame
	await world.build(track)
	world.things.fell.connect(_fell); bot = SkiBot.new(track); add_child(skier); skier.scale = Vector3.ONE * SIZE; skier.wear(Gear.outfit()); add_child(fx); fx.setup(skier, cam); add_child(snow); snow.setup(track, fx.noise); _bits()
	var se: Array = track.data.sections   # one stretch of the progress line per part of the song
	for i in se.size(): if i == 0 or se[i].sky != se[i - 1].sky: hud.marks.append(se[i].b / track.end_beat)
	rest()

func _audio() -> void:
	music.bus = "music"
	add_child(music)
	for n in ["jump", "double", "slam_go", "slam", "land", "hit", "pad", "burst", "perfect", "close", "hoop", "flag", "shatter", "thud", "clank"]:
		var p := AudioStreamPlayer.new(); p.stream = load("res://assets/audio/%s.ogg" % n); p.max_polyphony = 3; p.bus = "fx"; add_child(p); sfx[n] = p
	for q in [[carve, "carve"], [wind, "wind"], [grind, "grind"]]: var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % q[1]); st.loop = true; q[0].stream = st; q[0].volume_db = -80.0; q[0].bus = "fx"; add_child(q[0])
func play(n: String, db := 0.0, pitch := 1.0) -> void: sfx[n].volume_db = db; sfx[n].pitch_scale = pitch; sfx[n].play()

func _bits() -> void:
	var tx := GradientTexture2D.new(); tx.fill = GradientTexture2D.FILL_RADIAL; tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(0.5, 0.0); tx.width = 64; tx.height = 64; var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); tx.gradient = g
	# landing marker: tells you where you'll touch down
	var q := PlaneMesh.new(); q.size = Vector2(1.7, 1.7); shadow.mesh = q; var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_texture = tx; m.albedo_color = Color(0.03, 0.05, 0.16, 0.75); shadow.material_override = m; shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(shadow)

# ------------------------------------------------------------------ flow
## The calls App makes: start, pause, resume, restart, rest, look.
func start(beat := 0.0) -> void:                 ## ride from this beat
	began = beat; title_f = 1.0 if mode == "title" and beat <= 0.0 else 0.0; checkpoint = beat; tries = 1; moves = 0; on_beat = 0; flat = 0; streak = 0; gates = {}; line_up = 0; _go(beat, beat > 0.0 and not use_bot)
	if beat <= 0.0: play("perfect", -8.0)
	if title_f > 0.0: hud.open(level.about("artist")); shot = [cam_pos, cam_look]
func restart() -> void: _note(false); mode = "title"; start(began); title_f = 0.0
func pause() -> void:
	if mode == "play": mode = "pause"; music.stream_paused = true; carve.volume_db = -80; wind.volume_db = -80; grind.volume_db = -80
func resume() -> void: if mode == "pause": sim._prev = _keys(); mode = "play"; music.stream_paused = false
func rest() -> void:                             ## back to standing at the top of the hill
	_note(false); music.stop(); carve.stop(); wind.stop(); grind.stop(); mode = "title"; title_f = 1.0; song = 0.0; sim.reset(0.0); _wipe(); _place(0.0); hud.fade = 1.0; hud.t = 0.0; cam_pos = _title_cam()[0]; cam_look = _title_cam()[1]; cam_roll = 0.0
func look(beat: float) -> void:                  ## stand on this beat, for the editor
	mode = "edit"; title_f = 0.0; song = beat * track.spb; sim.reset(beat); _wipe(); _place(0.0); _camera(10.0); hud.fade = 0.0
func set_soft(on: bool) -> void: soft = on; world.weather.calm = 0.25 if on else 1.0

func _wipe() -> void:
	hist.clear(); _remember(); cam_floor = 0.0; snow.clear(); fx.clear(); over.items.clear(); world.weather.clear(); freeze = 0.0; lag = 0.0; shock = -1.0; imp = 0.0; dim = 0.0; plunge = 0.0; skier.visible = true; skier.trick = {}; skier.rotation = Vector3.ZERO; music.stream_paused = false; pm.set_shader_parameter("dead", 0.0)
	for k in world.props: world.props[k].visible = true
func _go(beat: float, ghost: bool) -> void:
	from_beat = beat; song = beat * track.spb; sim.reset(beat); sim.ghost_until = beat + 4.0 if ghost else -1.0; bot.reset(beat)
	if not use_bot: sim._prev = _keys()          # the key that started this is not a jump
	mode = "play"; _wipe(); pace = sim.speed; rush = 0.0
	if tune: music.stream = tune; music.pitch_scale = 1.0; music.play(song + skip)
	else: hud.say("no song yet, see readme" if level.source == Level.MAIN else "no song yet")
	for p in [carve, wind, grind]: if not p.playing: p.play()
	hud.fade = 0.0 if beat <= 0.0 else 0.8
	if beat > 0.0: _place(0.0); _camera(10.0)
## Your record. Only rides from the very top count, and only yours.
func _note(done: bool) -> void:
	if began > 0.0 or use_bot or mode not in ["play", "pause"]: return
	Profile.rode(level, clampf(sim.beat() / track.end_beat, 0.0, 1.0), done, float(on_beat) / maxf(1, moves))

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and mode == "play": pause(); get_viewport().set_input_as_handled(); return
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_SPACE, KEY_ENTER: if mode == "dead" and dead_t > 0.35: _respawn()
		KEY_ESCAPE: if mode == "dead": _respawn(); _place(0.0); _camera(10.0); pause(); get_viewport().set_input_as_handled()      # or the page it opens would take the same key as "go on"
		KEY_R: if mode in ["play", "dead", "pause", "win"]: restart()
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play" and not use_bot and not movie: pause()

func _keys() -> int:
	if use_bot: return bot.input(sim)
	var k := Touch.bits()
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): k |= SkiSim.L
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): k |= SkiSim.R
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): k |= SkiSim.U
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): k |= SkiSim.D
	if Input.is_physical_key_pressed(KEY_SHIFT): k |= SkiSim.SHIFT
	if Input.is_physical_key_pressed(KEY_SPACE): k |= SkiSim.SPACE
	return k

func _clock(dt: float) -> void:
	song += dt
	if movie or not music.playing: return
	var heard := music.get_playback_position() - skip + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
	if heard < from_beat * track.spb + 0.05: return
	var off := heard - song
	if absf(off) > 0.12: song = maxf(song, heard)
	else: song += off * minf(1.0, dt * 4.0)

func _process(dt: float) -> void:
	dt = minf(dt, 0.05); hud.tick(dt)
	if mode == "load" or mode == "pause": return
	var pulse := 0.0
	match mode:
		"title": song = fposmod(song + dt, 16.0 * track.spb); hud.fade = maxf(0.0, hud.fade - dt * 2.5)
		"play":
			_clock(dt)
			if use_bot:
				while sim.alive and sim.t + SkiSim.DT <= song: sim.step(bot.input(sim))
			else: Touch.play(sim, song); sim.run_to(song, _keys())
			for e in sim.log: _event(e)
			sim.log.clear(); _remember(); hud.fade = maxf(0.0, hud.fade - dt * 5.0)
			for q in track.data.sections: if sim.beat() >= q.b and q.b > checkpoint: checkpoint = q.b
			if sim.alive and sim.beat() > track.end_beat + 9.0: _win()
			if sim.beat() > stop_beat: get_tree().quit()
		"dead":
			dead_t += dt; song += dt * maxf(0.0, 1.0 - dead_t * 3.0); music.pitch_scale = maxf(0.05, 1.0 - dead_t * 2.6)
			if dead_t > 0.38 and music.playing: music.stop()
			if dead_t > 1.6: _respawn()
		"win": song += dt; end_t += dt
	duck = maxf(0.0, duck - dt * 5.0); music.volume_db = float(track.data.get("gain", -3.0)) - 5.0 * duck
	var beat := song / track.spb; pulse = pow(1.0 - fposmod(beat, 1.0), 3.0) * (0.35 if mode == "title" else _energy(beat)); hud.pulse = pulse; hud.progress = clampf(beat / track.end_beat, 0.0, 1.0)
	RenderingServer.global_shader_parameter_set("beat_pulse", pulse); RenderingServer.global_shader_parameter_set("groove", groove); RenderingServer.global_shader_parameter_set("song_beat", beat)
	groove = move_toward(groove, minf(1.0, streak / 8.0), dt)
	if mode == "dead": _tumble(dt)
	else: _place(dt)
	pace = lerpf(pace, sim.speed, 1.0 - exp(-2.2 * dt)); rush = lerpf(rush, clampf((sim.speed - pace) / 8.0, -1.0, 1.0) * smoothstep(10.0, 26.0, sim.speed) if mode == "play" else 0.0, 1.0 - exp(-14.0 * dt))
	_camera(dt if mode != "edit" else 10.0); world.update(beat, cam.global_position, sim.s, pulse, 1.0 - dim * (0.35 if soft else 0.82)); _fx(dt, pulse); _tips(beat); world.things.tick(dt, beat, sim.s, pulse, mode == "play")
	over.focus = cam.unproject_position(cam.global_position - cam.global_basis.z * 50.0); var mv := skier.position - last_p; last_p = skier.position
	if mv.length() > 8.0: mv = Vector3.ZERO
	var o := world.sky_now; var kk := 1.0 - dim * 0.5; var lit: Color = (o.sun_c * (o.sun_e * 0.50) + o.amb * (o.amb_e * 0.75)) * kk; var sh: Color = (o.sun_c * (o.sun_e * 0.16) + o.amb * (o.amb_e * 1.0)) * kk
	var sund: Vector3 = (o.sun as Vector3).normalized(); sunlit = lerpf(sunlit, 1.0 if world.in_sun(skier.position + Vector3(0, 0.6, 0), sund) else 0.0, 1.0 - exp(-12.0 * dt))
	var ice: float = (1.0 - o.u if o.a_name == "cave" else 0.0) + (o.u if o.b_name == "cave" else 0.0); if o.a_name == o.b_name: ice = minf(ice, 1.0)      # inside the glacier the ice itself is the lamp
	var air: Color = (o.amb * (o.amb_e * 1.25) * kk).lerp(lit, 0.22 + 0.78 * sunlit); air = air.lerp(Color(0.60, 0.84, 0.95) * 0.62 * kk, ice * 0.85 * (1.0 - sunlit)); sh = sh.lerp(Color(0.26, 0.50, 0.66) * kk, ice * 0.85 * (1.0 - sunlit))
	snow.tint(air, sh, sund, sunlit)   # airborne snow is lit by the same sun and sky as the snow on the ground
	world.weather.tick(dt, o, cam, Vector3(sim.vx, sim.vy, -sim.speed) if mode == "play" else Vector3.ZERO, lit, sh, beat, _energy(beat), 1.0 - track.weight(Track.CAVE, sim.s))
	accent = ACCENT[world.sky_now.a_name].lerp(ACCENT[world.sky_now.b_name], world.sky_now.u); fx.accent = accent; over.accent = accent
	var going := Vector3(sim.vx, sim.vy, -sim.speed) if mode == "play" else Vector3.FORWARD
	fx.tick(dt, mv, plunge if mode == "play" else 0.0, mode == "play" and not skier.trick.is_empty(), going); over.tick(dt, mv)

func _energy(b: float) -> float:   # how hard the world pumps, following the arrangement
	var out := 0.5
	for q in track.data.get("energy", []): if b >= q[0]: out = q[1]
	return out

func _respawn() -> void:
	tries += 1; _go(maxf(0.0, checkpoint - 4.0), checkpoint > 0.0)
func _win() -> void:
	_note(true); result = {"tries": tries, "on_beat": float(on_beat) / maxf(1, moves), "flat": flat, "gates": Vector2i(gates.size(), track.obstacles.filter(func(o): return o.t == "flags").size())}; end_t = 0.0; mode = "win"

# ------------------------------------------------------------------ juice
func _beat_hit(b: float) -> bool:   ## was that move on the beat (or the half beat)?
	var off := absf(b * 2.0 - roundf(b * 2.0)) * 0.5 * track.spb; moves += 1
	if off > 0.075: streak = 0; return false
	on_beat += 1; streak += 1; play("perfect", -9.0, pow(2.0, [0, 3, 5, 7, 10, 12][mini(5, streak / 2)] / 12.0)); return true
func _punch(amount: float) -> void: punch_v += amount
func _shake(a: float) -> void: trauma = minf(1.0, trauma + a)
func _shock(a: float) -> void: shock = 0.0; shock_amp = a
## one or two drawn frames: the picture turns into pure light and ink, then snaps back
func _impact(kind: int) -> void: imp = 0.0001; imp_kind = kind
func _forward() -> Vector3: return Vector3(sim.vx, sim.vy, -sim.speed).normalized()
func _blade(axis: Vector3, size: float, life: float, delay := 0.0) -> void:   # blade of light sweeping around an axis
	fx.arc(Basis(Quaternion(Vector3.RIGHT, axis.normalized())) * Basis(Vector3.RIGHT, randf_range(-0.6, 0.6)), size, life, delay)

func _event(e: Dictionary) -> void:
	var foot := Vector3(e.x, e.y, -e.s); var mid := foot + Vector3(0, 1.0, 0)
	match e.k:
		"jump":
			var good := _beat_hit(e.b); skier.hop(); play("jump", -3.0, randf_range(0.96, 1.05)); fx.ring(foot, 2.3 if good else 1.6, 0.26); snow.splash(foot, _vel(), 0.12); _punch(-24.0); _shake(0.10)
			if good: over.glint(foot + Vector3(0, 0.25, 0), 0.50, 0.16); fx.ghost(0.18)
			if int(e.b) % 3 == 1: skier.do_trick(Vector3(0, 1 if randf() < 0.5 else -1, 0), 0.42); _blade(Vector3.UP, 1.5, 0.30)
		"launch":
			if e.power > 9.0:
				skier.hop(); play("jump", -1.0, 0.82); fx.ring(foot, 3.0, 0.32, _forward(), 0.22); snow.splash(foot, _vel(), 0.45); _punch(34.0); _shake(0.20)
				var air: float = e.beats
				if air >= 2.0:
					var turn: Vector3 = [Vector3(1, 0, 0), Vector3(0, 2, 0), Vector3(-1, 0, 0), Vector3(1, 1, 0)][int(e.b / 4) % 4]
					skier.do_trick(turn * (1.0 if air < 4.0 else 2.0), air * track.spb * (0.55 if air < 4.0 else 0.62), air < 4.0); _blade(turn, 1.9, 0.34)
				if air >= 4.0: _shock(0.05); over.glint(mid, 1.1, 0.30); fx.ring(mid, 5.0, 0.55, _forward(), 0.16); fx.ghost(0.4)
		"double":
			var good := _beat_hit(e.b); play("double", -1.0); skier.hop(); skier.do_trick(Vector3(1, 0, 0), 0.40); skier.flash = 0.7; fx.ghost(0.32); fx.ring(foot, 3.0, 0.30); fx.ring(foot, 1.7, 0.22, Vector3.UP, 0.5, 0.05); _blade(Vector3.RIGHT, 2.0, 0.30); _punch(-42.0); _shake(0.25); aberr = 0.010; _shock(0.025); dim = 0.35
			if good: over.glint(mid, 0.9, 0.20)
		"slam":
			play("slam_go", 0.0); skier.flash = 0.8; skier.do_trick(Vector3(-1, 0, 0) if e.kind == 1 else Vector3(0, 0, 1 if e.kind == 2 else -1), 0.13); over.glint(mid + Vector3(0, 0.3, 0), 0.9, 0.14); fx.ghost(0.26); fx.ring(mid, 1.9, 0.20, Vector3(sim.vx, sim.vy, 0.01).normalized(), 0.35); _punch(-60.0); aberr = 0.010; hist_slam = mid
		"land":
			if e.slam > 0: _slam_land(e, foot)
			elif e.impact > 7.0:
				var f := clampf((e.impact - 7.0) / 28.0, 0.0, 1.0); skier.stomp(0.25 + f * 0.75); play("land", lerpf(-7.0, 1.0, f), lerpf(1.12, 0.88, f)); fx.ring(foot, lerpf(1.5, 4.2, f), lerpf(0.22, 0.34, f)); snow.splash(foot, _vel(), 0.18 + f * 0.62); _shake(0.14 + f * 0.42); _punch(lerpf(12.0, 50.0, f))
				if f > 0.7: freeze = 0.045; _shock(0.03); dim = 0.6; play("slam", -5.0, 1.12); _impact(2); fx.ring(foot, 6.0, 0.42, Vector3.UP, 0.14, 0.04); over.strike(foot + Vector3(0, 0.3, 0), 0.8)
			elif e.impact > 2.5: skier.kick(Skier.SQUASH, -3.0); play("land", -13.0, 1.25); snow.splash(foot, _vel(), 0.05)
		"scrape": scrape_t = 0.12; skier.knock(Vector3(-sim.scraping * 2.2, 0.8, 0))
		"bonk": play("land", 0.0, 1.3); skier.knock(Vector3(-e.side * 7.0, 2.0, 0)); fx.debris(mid + Vector3(e.side * 0.5, 0, 0), 8, 5.0); fx.ring(mid, 1.8, 0.2, Vector3(e.side, 0, 0)); _shake(0.4)
		"close": play("close", -5.0); skier.knock(Vector3(-e.side * 3.5, 0, 0)); over.slit(mid, -e.side); aberr = maxf(aberr, 0.006); _punch(10.0)
		"snowman":
			flat += 1; var nd: Node3D = world.props.get(e.i); if nd: nd.visible = false
			var at := Vector3(e.ox, e.y + 0.9, -e.s); play("burst", 0.0); snow.splash(at, _vel(), 0.7); fx.debris(at, 22, 8.0); _shake(0.2); _punch(14.0)
		"pad": play("pad", -2.0); skier.knock(Vector3(0, 1.0, 6.0)); fx.ring(mid, 3.4, 0.36, _forward(), 0.20); fx.ring(mid, 5.4, 0.50, _forward(), 0.12, 0.06); fx.ghost(0.3); over.glint(mid, 0.8, 0.18); _punch(75.0); aberr = 0.014; _shock(0.03); dim = 0.4; _shake(0.25)
		"gate": play("close", -11.0, 1.2)
		"flags":
			if e.ok: line_up += 1; gates[e.i] = true; world.things.touch(e.i); play("flag", -5.0, _step_up()); skier.kick(Skier.SQUASH, 2.0); _punch(14.0); fx.ring(mid, 2.6, 0.24, _forward(), 0.12)
			else: line_up = 0
		"rail":
			skier.across = 1.25 if e.dx <= 0.0 else -1.25; skier.stomp(0.35); skier.trick = {}; play("clank", -3.0, randf_range(0.96, 1.05)); fx.ring(foot, 2.4, 0.24); fx.sparks(foot, 26, Vector3(0, 4.0, 3.0), 5.0); _shake(0.22); _punch(26.0); aberr = maxf(aberr, 0.006); over.glint(foot + Vector3(0, 0.2, 0), 0.6, 0.16)
		"hoop":
			line_up += 1; streak += 1; world.things.touch(e.i); play("hoop", -2.0, _step_up()); skier.hop(); skier.flash = 0.6; var up := Vector3(e.ox, e.y + 0.9, -e.s)
			skier.do_trick([Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(0, -1, 0)][line_up % 4] * (2.0 if e.air > 3.0 else 1.0), minf(e.air * track.spb * 0.6, 0.85), e.air < 4.0); _blade(Vector3(1, 0, 0), 1.9, 0.30)
			fx.ring(up, 5.2, 0.40, _forward(), 0.24); fx.ring(up, 7.5, 0.55, _forward(), 0.10, 0.05); fx.ghost(0.30); over.glint(mid, 1.0, 0.20); _punch(58.0); _shock(0.03); aberr = maxf(aberr, 0.010); _shake(0.18)
		"smash":
			var wall := Vector3(track.center(e.os), track.surface(e.os, track.center(e.os)), -e.os); play("shatter", 1.0); fx.shatter(wall, track.half(e.os)); snow.splash(wall, _vel(), 0.9); fx.ring(wall + Vector3(0, 1.2, 0), 8.0, 0.45, _forward(), 0.20, 0.02); _shake(0.5); _shock(0.06)
		"finish": play("slam", -5.0, 1.1); fx.ring(mid, 7.0, 0.7, _forward(), 0.14); over.glint(mid, 1.3, 0.4); _punch(40.0)
		"die": _die(e, foot)

func _step_up() -> float: return pow(2.0, [0, 3, 5, 7, 10, 12, 15, 17][mini(7, line_up - 1)] / 12.0)      # each one in a row sounds a step higher, in the key of nearly everything
func _fell(kind: String, at: Vector3, away: float) -> void:   # something heavy came down ahead, on the beat
	var near_ := clampf(1.0 - away / 90.0, 0.15, 1.0); play("thud", lerpf(-12.0, -2.0, near_), randf_range(0.94, 1.06)); _shake(0.30 * near_); _punch(16.0 * near_)
	for i in (1 if kind == "drop" else 4): snow.splash(at + Vector3(0 if kind == "drop" else (i - 1.5) * track.half(-at.z) * 0.6, 0.2, 0), Vector3(0, 0, -4.0), 0.9 if kind == "drop" else 0.5)
	if kind == "drop": fx.ring(at, 6.0, 0.40, Vector3.UP, 0.20); snow.splash(at + Vector3(0, 0.4, 0), Vector3(0, 6.0, -9.0), 1.0); fx.debris(at + Vector3(0, 0.6, 0), 8, 8.0)
var hist_slam := Vector3.ZERO
func _vel() -> Vector3: return Vector3(sim.vx, track.grade(sim.s) * sim.speed, -sim.speed)
func _slam_land(e: Dictionary, foot: Vector3) -> void:
	duck = 1.0; var good := _beat_hit(e.b); skier.stomp(1.0); skier.flash = 1.0; play("slam", 2.0, 1.0 if good else 1.08); _impact(1)
	freeze = 0.075 if good else 0.06; _shock(0.055); aberr = 0.016; dim = 1.0; _shake(0.9); _punch(100.0)
	fx.beam(hist_slam + (foot - hist_slam) * 0.05 + Vector3(0, 2.5, 0), foot, 1.5, 0.22); fx.ring(foot, 5.0, 0.30, Vector3.UP, 0.42); fx.ring(foot, 8.5, 0.46, Vector3.UP, 0.16, 0.05); fx.ring(foot + Vector3(0, 0.8, 0), 3.2, 0.22, cam.global_position - foot, 0.22, 0.02)
	snow.splash(foot, _vel(), 1.0); fx.debris(foot, 14, 10.0); over.strike(foot + Vector3(0, 0.35, 0), 1.5, 0.20)
	if good: over.glint(foot + Vector3(0, 0.5, 0), 1.5, 0.15)

func _die(e: Dictionary, foot: Vector3) -> void:
	_note(false); mode = "dead"; dead_t = 0.0; dead_why = e.why; streak = 0; deaths += 1; var fall: bool = e.why == "fall"
	dead_p = foot; dead_v = Vector3(-sim.vx * 0.35, 12.0, -sim.speed * 0.12) if not fall else Vector3(sim.vx, sim.vy * 0.4, -sim.speed * 0.5); dead_spin = Vector3(randf_range(8, 13), randf_range(-5, 5), randf_range(-4, 4)) if not fall else Vector3(2.5, 1.5, 0)
	hud.joke = deaths % JOKE_EVERY == 3; hud.msg = "%d%%" % int(100.0 * e.b / track.end_beat)
	if hud.joke: var pool: Array = JOKES.any + JOKES[e.why] + JOKES[e.why]; hud.msg = pool[randi() % pool.size()]
	play("hit", 1.0 if not fall else -12.0); aberr = 0.018; skier.flash = 1.0
	if fall: _punch(-30.0); return
	_shake(1.0); freeze = 0.10; _impact(1); _shock(0.05); dim = 0.9; _punch(-60.0); skier.stomp(0.9); fx.ring(foot + Vector3(0, 0.8, 0), 4.6, 0.32, cam.global_position - foot, 0.4); snow.splash(foot, _vel() * 0.6, 1.0); fx.debris(foot + Vector3(0, 0.8, 0), 30, 9.0); over.strike(foot + Vector3(0, 0.8, 0), 1.3, 0.2)

func _tumble(dt: float) -> void:   # thrown, bounces, comes to rest in its own plume
	if freeze > 0.0: freeze -= dt; return
	dead_v.y -= 34.0 * dt; dead_p += dead_v * dt; var g := track.surface(-dead_p.z, dead_p.x)
	if dead_why != "fall" and dead_p.y < g: dead_p.y = g; if dead_v.y < -4.0: snow.splash(dead_p, dead_v * 0.7, 0.45); skier.stomp(0.6); play("land", -8.0)
	if dead_why != "fall" and dead_p.y <= g: dead_v = Vector3(dead_v.x * 0.5, absf(dead_v.y) * 0.38, dead_v.z * 0.5); dead_spin *= 0.45
	skier.position = dead_p; skier.rotation += dead_spin * dt; skier.animate(dt, "dead", 0.0, false, 0.0, song / track.spb); shadow.visible = false; snow.tick(dt)

# ------------------------------------------------------------------ presentation
func _remember() -> void:
	hist.append([sim.t, sim.s, sim.x, sim.y]); if hist.size() > 40: hist.pop_front()
func _seen_state() -> Array:   # hit-stop: the picture hangs for a few frames, the song does not
	var t := sim.t - lag; var i := hist.size() - 1
	while i > 0 and hist[i - 1][0] > t: i -= 1
	if i == 0 or lag <= 0.0: return hist[-1] if lag <= 0.0 else hist[0]
	var a: Array = hist[i - 1]; var b: Array = hist[i]; var u := clampf((t - a[0]) / maxf(0.0001, b[0] - a[0]), 0.0, 1.0); return [t, lerpf(a[1], b[1], u), lerpf(a[2], b[2], u), lerpf(a[3], b[3], u)]

func _place(dt: float) -> void:
	if freeze > 0.0: freeze -= dt; lag += dt
	else: lag = maxf(0.0, lag - dt * 0.9)
	var h := _seen_state(); var s: float = h[1]; var p := Vector3(h[2], h[3], -s); skier.position = p
	var st := "ride"; var steer := 0.0; var k := sim.held if not use_bot else bot.input(sim); var hard := k & SkiSim.SHIFT != 0; steer = (1.0 if k & SkiSim.R else 0.0) - (1.0 if k & SkiSim.L else 0.0)
	var gr := track.grade(s); var pitch := atan(gr); var rel := sim.vy - gr * sim.speed
	if mode == "title": st = "title"; steer = 0.0
	elif mode == "win" or sim.beat() > track.end_beat + 1.0: st = "win"; steer = 0.0; pitch = 0.0
	elif not sim.rail.is_empty(): st = "grind"; steer = 0.0
	elif sim.slam == 1: st = "slam"
	elif sim.slam > 1: st = "slamside"; steer = 1.0 if sim.slam == 3 else -1.0
	elif not sim.grounded: st = "glide" if sim.gliding else ("dive" if sim.diving else "air"); pitch += clampf(rel * 0.006, -0.25, 0.25)
	else: pitch = clampf(atan2(track.surface(s + 0.9, p.x) - track.surface(s - 0.9, p.x), 1.8), pitch - 0.3, pitch + 0.75)
	drift = lerpf(drift, sim.vx, 1.0 - exp(-24.0 * dt)) if dt > 0.0 else sim.vx; var yaw := -atan2(drift, maxf(12.0, sim.speed)) * 0.9 if st != "title" else 0.0
	var cross := atan2(track.surface(s, p.x + 0.45) - track.surface(s, p.x - 0.45), 0.9) if st == "ride" else 0.0   # both skis flat on the snow, also on banked turns
	var bump := clampf((track.profile(s + 0.9) + track.profile(s - 0.9) - 2.0 * track.profile(s)) / 0.81 * sim.speed * sim.speed, -70.0, 70.0) if st == "ride" else 0.0
	var tgt := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, cross)
	skier.basis = Basis(skier.basis.orthonormalized().get_rotation_quaternion().slerp(tgt.get_rotation_quaternion(), 1.0 - exp(-22.0 * dt))) if dt > 0.0 else tgt
	skier.scale = Vector3.ONE * SIZE
	var show := freeze <= 0.0; skier.animate(dt if show else dt * 0.05, st, steer, hard, -rel, song / track.spb, drift / SkiSim.TURN_HARD, bump)
	ghost_t -= dt
	if mode == "play" and (sim.slam or sim.diving) and ghost_t <= 0.0: fx.ghost(0.20); ghost_t = 0.035
	skier.mat.set_shader_parameter("fill", lerpf(0.14, 0.34, maxf(world.sky_now.get("night", 0.0), track.weight(Track.CAVE, s))) + 0.30 * nearness)      # a lamp of its own on the customize page, so that colors look like themselves
	skier.visible = sim.beat() >= sim.ghost_until or mode != "play" or fposmod(song * 9.0, 1.0) < 0.72
	# shadow marker, snow, tracks
	var hgt := p.y - track.surface(s, p.x); shadow.visible = not track.in_gap(s) and not track.in_hole(s, p.x); var ss := clampf(1.25 - hgt * 0.05, 0.6, 1.25)
	var low := 1.0 - clampf(hgt * 2.5, 0.0, 1.0); (shadow.material_override as StandardMaterial3D).albedo_color.a = lerpf(0.75, 0.62, low)   # in the air it marks where you land, on the snow it is the dark right under you
	shadow.global_transform = Transform3D(Basis(Vector3.RIGHT, atan(gr)).scaled(Vector3(ss, 1, ss * 1.3)) if low <= 0.0 else skier.basis.orthonormalized() * Basis.from_scale(Vector3(0.85, 1, 1.25)), Vector3(p.x, track.surface(s, p.x) + lerpf(0.10, 0.035, low), -s))
	# snow comes off the working edge: outwards, up, and still carrying most of our speed (or it would be gone in a blink)
	var carving := sim.grounded and sim.rail.is_empty() and mode == "play"; var c := skier.turn; var steel := not sim.rail.is_empty() and mode == "play"
	if steel and show: fx.sparks(p, 2 if randf() < 0.6 else 1, Vector3(-signf(skier.across) * 1.5, 2.6, 7.0), 1.8)
	grind.volume_db = move_toward(grind.volume_db, -9.0 if steel else -80.0, dt * (900.0 if steel else 420.0)); grind.pitch_scale = clampf(0.75 + sim.speed * 0.008, 0.7, 1.3)
	var eff := clampf(absf(c), 0.0, 1.0); var on := carving and skier.air < 0.5; var at := skier.edge_point()
	var powder := 1.0 - 0.75 * track.weight(Track.CAVE, s); var load_ := clampf((eff - 0.10) * 1.35, 0.0, 1.0) * lerpf(0.86, 1.0, skier.pressed) * lerpf(0.55, 1.0, powder)   # hard ice in the cave gives little
	snow.rider = p + skier.basis.y.normalized() * 0.58   # kept clear of snow
	if show: snow.wind = Weather.BLOW * (1.0 + float(world.sky_now.get("wind", 0.0)) * 15.0) * 0.5 * powder; snow.carve(dt, at + skier.basis.orthonormalized() * Vector3(0, 0.02, 0.35), -signf(c), load_ if on else 0.0, Vector3(sim.vx, gr * sim.speed, -sim.speed), skier.edge_line()); snow.tick(dt)
	eff *= 1.6 if hard else 0.8
	scrape_t -= dt
	if scrape_t > 0.0 and randf() < dt * 24.0: fx.debris(p + Vector3(sim.scraping * 0.5, 0.6, 0), 2, 4.0); _shake(0.10)
	var lin := func(x: float) -> float: return linear_to_db(maxf(0.0001, x))
	carve.volume_db = lin.call((0.05 + eff * 0.30 + (0.5 if scrape_t > 0.0 else 0.0)) if carving else 0.0); carve.pitch_scale = 0.9 + eff * 0.3; wind.pitch_scale = clampf(0.55 + sim.speed * 0.011 + rush * 0.25, 0.5, 1.6); wind.volume_db = lin.call(clampf(sim.speed / 42.0, 0, 1.3) * (0.10 if sim.grounded else 0.22) * (1.0 + maxf(0.0, rush) * 1.8)) if mode == "play" else -60.0
	if mode == "play" and show: var pr := skier.prints(); snow.press(s, pr.x, pr.y, c, on and hgt < 0.12, pr.z)

func _title_cam() -> Array:   # behind them, looking down the whole valley. On the customize page it comes round to the side, or looks down on the skis
	var p := skier.position; var k := smoothstep(0.0, 1.0, nearness); var q := k * smoothstep(0.0, 1.0, rideness); var a := lerpf(lerpf(sin(hud.t * 0.16) * 0.10 - 0.30, -0.95 + sin(hud.t * 0.4) * 0.16, k), -0.80 + sin(hud.t * 0.4) * 0.30, q); var r := lerpf(lerpf(8.6, 5.6, k), 3.7, q); var side := Vector3(cos(a), 0, -sin(a))
	return Touch.aim([p + Vector3(sin(a) * r, lerpf(lerpf(1.55, 1.25, k), 3.1, q), cos(a) * r), (p + Vector3(-1.9, 1.95, -6.0)).lerp(p + Vector3(0, lerpf(0.75, 0.15, q), 0) - side * lerpf(1.5, 0.95, q), k)], p, k)

func _camera(dt: float) -> void:
	var p := skier.position; var s := -p.z; var want: Vector3; var look: Vector3; var back := 5.4 + (rush * 0.8 if mode == "play" else 0.0)      # speeding up pulls you away from the camera, braking lets it catch up
	if mode == "title" or mode == "win":
		nearness = move_toward(nearness, 1.0 if near else 0.0, dt * 1.6); rideness = move_toward(rideness, 1.0 if near and near_ride else 0.0, dt * 2.4); var c := _title_cam(); want = c[0]; look = c[1]
		if mode == "win": var a := 0.6 + end_t * 0.25; want = p + Vector3(sin(a) * 5.2, 1.9, -cos(a) * 5.2); look = p + Vector3(0, 1.5, 0) + Vector3(cos(a), 0, sin(a)) * 1.35
		var f := 1.0 - exp(-4.0 * dt); cam_pos = cam_pos.lerp(want, f if mode == "win" else 1.0); cam_look = cam_look.lerp(look, f if mode == "win" else 1.0); cam_roll = lerpf(cam_roll, 0.0, f)
	else:
		var hgt := clampf(p.y - track.surface(s, p.x) - track.eased(s), 0.0, 40.0) if mode == "play" else 0.0; var sc := maxf(s - back, -60.0); var w := track.half(sc) - 0.9
		var ground := track.surface(sc, clampf(p.x, track.center(sc) - w, track.center(sc) + w)); var real := ground; ground += track.eased(sc); cam_h = lerpf(cam_h, hgt, 1.0 - exp(-(16.0 if sim.slam else 9.0) * dt))
		var ahead := s + 15.0; var mid := lerpf(p.x, track.center(sc), 0.12)
		var roof := lerpf(9999.0, track.floor_y(sc) + 13.5, smoothstep(0.3, 0.7, track.weight(Track.CAVE, sc)))
		want = Vector3(clampf(mid, track.center(sc) - w, track.center(sc) + w), maxf(minf(ground + 2.45 + cam_h * 0.86, roof), maxf(ground, real) + 1.2), -(s - back - cam_h * 0.10))
		look = Vector3(lerpf(p.x, track.center(ahead), 0.42), lerpf(track.floor_y(ahead) + track.eased(ahead) + 1.6, p.y + 0.75, 0.62), -ahead)
		if mode == "dead": want = cam_pos.lerp(p + Vector3(0, 2.8, 6.0), 0.5); want.y = maxf(want.y, track.surface(-want.z, clampf(want.x, track.center(-want.z) - 3, track.center(-want.z) + 3)) + 1.6); look = p + Vector3(0, 0.6, 0)
		var fx := 1.0 - exp(-13.0 * dt); var fy := 1.0 - exp(-22.0 * dt); if mode == "dead": fx = 1.0 - exp(-5.0 * dt); fy = fx
		if title_f > 0.0 and mode == "play": title_f = maxf(0.0, title_f - dt * (1.0 / slow if slow > 0.0 else 2.1)); var e := 1.0 if slow > 0.0 else 1.0 - pow(title_f, 3.0); fx = maxf(0.02, e * e); fy = fx; cam_pos.z = lerpf(cam_pos.z, want.z, e)
		else: cam_pos.z = want.z if mode == "play" else lerpf(cam_pos.z, want.z, fx)
		cam_pos.x = lerpf(cam_pos.x, want.x, fx); var fl := track.floor_y(s) + track.eased(s) if mode == "play" else 0.0; var dy := fl - cam_floor if mode == "play" and cam_floor != 0.0 else 0.0; cam_floor = fl
		cam_pos.y = lerpf(cam_pos.y + dy, want.y, fy); cam_look = Vector3(lerpf(cam_look.x, look.x, fx), lerpf(cam_look.y + dy, look.y, fy), look.z if mode == "play" and title_f <= 0.0 else lerpf(cam_look.z, look.z, fx))
		cam_roll = lerpf(cam_roll, -sim.vx * 0.0052, 1.0 - exp(-10.0 * dt)) if mode == "play" else lerpf(cam_roll, 0.12, fx)
	var at := cam_pos; var to := cam_look
	if slow > 0.0 and title_f > 0.0 and mode == "play" and shot.size() == 2:      # a slow opening: the camera lets you go, then comes after you
		var u := 1.0 - title_f; u = u * u * u * (u * (u * 6.0 - 15.0) + 10.0); at = (shot[0] as Vector3).lerp(at, u) + Vector3(0, sin(u * PI) * 1.2, 0); to = (shot[1] as Vector3).lerp(to, u)
	cam.position = at; if at.distance_to(to) > 0.1: cam.look_at(to, Vector3.UP)
	trauma = maxf(0.0, trauma - dt * 3.0); var q := trauma * trauma; var n := Time.get_ticks_msec() * 0.001 if not movie else song
	cam.rotate_object_local(Vector3.BACK, cam_roll + q * 0.055 * sin(n * 91.0)); cam.h_offset = q * 0.34 * sin(n * 113.0 + 1.0); cam.v_offset = q * 0.34 * sin(n * 97.0 + 2.0) - (2.1 if mode == "edit" else 0.0)      # the editor covers the lower half
	punch_v += (-punch * 520.0 - punch_v * 26.0) * minf(dt, 0.02); punch += punch_v * minf(dt, 0.02); punch = clampf(punch, -12.0, 16.0)
	cam.fov = (42.0 if mode in ["title", "win"] else lerpf(74.0, 42.0, pow(title_f, 2.0) if mode == "play" else 0.0) + clampf((sim.speed - 32.0) * 0.48, -4.0, 11.0) + rush * (12.0 if rush > 0.0 else 9.0) + cam_h * 0.35) + punch; cam.fov = Touch.lens(minf(cam.fov, 102.0))

func _fx(dt: float, pulse: float) -> void:
	shock += dt * 3.2; shock_amp = maxf(0.0, shock_amp - dt * 0.20); aberr = lerpf(aberr, 0.0, 1.0 - exp(-10.0 * dt))
	var play_on := mode == "play"; var fast := clampf((sim.speed - 32.0) / 24.0, 0.0, 1.0) if play_on else 0.0; var gain := maxf(0.0, rush) if play_on else 0.0; var diving := play_on and (sim.slam != 0 or sim.diving)
	plunge = move_toward(plunge, 1.0 if diving else 0.0, dt * (16.0 if diving else 9.0)); dim = maxf(plunge * 0.45, dim - dt * (1.6 if dim > 0.8 else 4.2))
	over.lines = lerpf(over.lines, clampf(fast * 0.20 + gain * 0.50 + plunge * 0.85 + (0.4 if play_on and not sim.grounded and sim.vy < -25.0 else 0.0), 0.0, 1.0) if play_on else 0.0, 1.0 - exp(-16.0 * dt))
	var show := 0
	if imp > 0.0:
		imp += dt; var f := imp / 0.034
		if imp_kind == 1: show = 1 if f < 1.01 else (2 if f < 2.02 else 0)
		else: show = 2 if f < 1.01 else 0
		if show == 0: imp = 0.0
	if soft: show = 0
	skier.mat.set_shader_parameter("flash", Color(1.0, 0.05, 0.0) if show else Color(1.0, 0.62, 0.28)); if show: skier.mat.set_shader_parameter("flash_amt", 1.0)
	var vs := get_viewport().get_visible_rect().size; var c := cam.unproject_position(skier.position + Vector3(0, 0.8, 0)) / vs; var k := 0.35 if soft else 1.0
	var u := {"impact": show, "seed": floorf(imp * 60.0) + float(moves), "accent": accent, "focus": c, "aspect": vs.x / vs.y, "aberr": (aberr + gain * 0.010 + fast * 0.0012) * k, "blur": 0.012 + fast * 0.050 + gain * 0.10 + plunge * 0.12 + maxf(0.0, punch) * 0.006 if play_on else 0.0,
		"shock_r": shock, "shock_a": shock_amp * k, "vig": 0.16 + plunge * 0.22, "dead": clampf(dead_t * 3.0 - 0.3, 0.0, 0.85) if mode == "dead" else 0.0}
	for q in u: pm.set_shader_parameter(q, u[q])
	# light shafts, when the sun is ahead of us and above the snow
	var dir: Vector3 = (world.sky_now.sun as Vector3).normalized(); var ahead := dir.dot(-cam.global_basis.z); var far := cam.global_position + dir * 1000.0
	var level := -cam.global_basis.z; level.y = 0.0; pm.set_shader_parameter("horizon", cam.unproject_position(cam.global_position + level.normalized() * 1000.0).y / vs.y if level.length() > 0.1 else 0.0)
	pm.set_shader_parameter("sun", cam.unproject_position(far) / vs if ahead > 0.05 else Vector2(0.5, -2.0)); pm.set_shader_parameter("ray_c", world.sky_now.sun_c); pm.set_shader_parameter("rays", world.sky_now.rays * smoothstep(0.25, 0.65, ahead) * (1.0 - track.weight(Track.CAVE, sim.s)))

func _tips(beat: float) -> void:
	hud.tip = {}
	if mode != "play" or use_bot: return
	for q in track.data.tips: if beat >= q[0] - 0.6 and beat < q[0] - 0.6 + maxf(3.0, 2.4 / track.spb) and tries < 12: hud.tip = {"keys": q[1], "text": q[2]}
