extends SceneTree
## Films the autopilot. Every worker plays the whole run from the title so nothing jumps at the joins, but only draws its own stretch.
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
	var g: Node = load("res://main.tscn").instantiate(); g.movie = true; root.add_child(g)
	while g.mode == "load": await process_frame
	g.hud.fade = 1.0; g.hud.t = 0.0; seed(7); var pipe := {}; var n := 0; var last := -1; var white := 0
	if out != "": pipe = OS.execute_with_pipe("ffmpeg", ["-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", size, "-r", str(fps), "-i", "-", "-c:v", "libx264", "-preset", "fast", "-crf", crf, "-pix_fmt", "yuv420p", out])
	if out == "": root.disable_3d = true      # sound only
	var t0 := Time.get_ticks_msec(); print("rror: lead ", Engine.get_frames_drawn())   # frames the movie writer already has from loading
	while last < 0 or n <= last:
		if n == int(TITLE * fps): g.use_bot = true; g.tries = 1; g._go(0.0, false)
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
