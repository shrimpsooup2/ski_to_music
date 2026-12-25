extends SceneTree
## Films the autopilot. Every worker plays the whole run from the title so nothing jumps at the joins, but only draws its own stretch.
## Add "fast" for a quick look: no anti-aliasing, one shadow layer, nearer detail limits. Everything else stays.
## args: out=<file.mp4> size=1280x720 fps=30 a=<first frame> b=<last frame>   (sound is recorded separately, see record.sh)
const TITLE := 2.6; const OUTRO := 5.0
func _init() -> void: _run()
func _run() -> void:
	var out := ""; var size := "1280x720"; var fps := 30; var a := 0; var b := 1 << 30; var crf := "17"
	for q in OS.get_cmdline_user_args():
		if q.begins_with("out="): out = q.substr(4)
		if q.begins_with("size="): size = q.substr(5)
		if q.begins_with("fps="): fps = int(q.substr(4))
		if q.begins_with("a="): a = int(q.substr(2))
		if q.begins_with("b="): b = int(q.substr(2))
	await process_frame; seed(7)
	var app: Node = load("res://main.tscn").instantiate(); app.movie = true; root.add_child(app)
	while app.screen == null: await process_frame
	var g: Node = app.game
	var fast := "fast" in OS.get_cmdline_user_args()
	if fast: _lighten(g)
	g.hud.fade = 1.0; g.hud.t = 0.0; seed(7); var pipe := {}; var n := 0; var last := -1; var white := 0
	if out != "": pipe = OS.execute_with_pipe("ffmpeg", ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", size, "-r", str(fps), "-i", "-", "-c:v", "libx264", "-preset", "veryfast" if fast else "fast", "-crf", crf, "-pix_fmt", "yuv420p", out])
	if out == "": root.disable_3d = true      # sound only
	var t0 := Time.get_ticks_msec(); print("rror: lead ", Engine.get_frames_drawn())   # frames the movie writer already has from loading
	var n0 := int(TITLE * fps)
	if out != "" and a > n0 + fps * 2 and b < 100000:      # skip ahead to 1.5 s before our stretch. The run is the same every time, so only the numbers need to catch up
		n = a - int(fps * 1.5); g.use_bot = true; g.tries = 1; g.title_f = 0.0; g._go(0.0, false); var song := float(n - n0) / fps
		while g.sim.alive and g.sim.t + SkiSim.DT <= song: g.sim.step(g.bot.input(g.sim)); g.sim.log.clear()
		g.song = song; g.hist.clear(); g._remember(); g._place(0.0); g._camera(10.0); g.hud.fade = 0.0
		for q in g.track.data.sections: if g.sim.beat() >= q.b: g.checkpoint = q.b
	while last < 0 or n <= last:
		if n == n0: g.use_bot = true; g.tries = 1; g._go(0.0, false)
		if g.mode == "win" and last < 0: last = n + int(OUTRO * fps)
		RenderingServer.render_loop_enabled = out == "" or n >= a - fps      # one second of run-up so particles are already flying
		if out != "" and n > b: break
		await process_frame
		if out != "" and n >= a:
			await RenderingServer.frame_post_draw; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); (pipe.stdio as FileAccess).store_buffer(im.get_data())
			im.resize(16, 9); var l := 0.0
			for i in 144: l += im.get_pixel(i % 16, i / 16).get_luminance()
			if l / 144.0 > 0.97 or l / 144.0 < 0.004: white += 1; print("rror: blank frame ", n, " beat ", g.sim.beat())
		n += 1
	print("rror: frames ", n, " from ", a, " seconds ", (Time.get_ticks_msec() - t0) / 1000.0, " deaths ", g.deaths, " blank ", white)
	if out != "": (pipe.stdio as FileAccess).close(); while OS.is_process_running(pipe.pid): OS.delay_msec(50)
	quit()
func _lighten(g: Node) -> void:
	root.msaa_3d = Viewport.MSAA_DISABLED; root.msaa_2d = Viewport.MSAA_DISABLED; RenderingServer.directional_shadow_atlas_set_size(2048, true)
	g.world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; g.world.sun.directional_shadow_max_distance = 70.0
	for m in g.world.find_children("*", "MultiMeshInstance3D", true, false):
		if not (m.material_override is ShaderMaterial and m.material_override.shader.resource_path.ends_with("tree.gdshader")): continue
		match m.visibility_range_end:
			95.0: m.visibility_range_end = 45.0
			340.0: m.visibility_range_begin = 45.0; m.visibility_range_end = 240.0
			480.0: m.visibility_range_end = 320.0
