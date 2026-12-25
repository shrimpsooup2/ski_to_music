extends SceneTree
## Visual check: godot --fixed-fps 30 -s tools/shots.gd -- out=<dir> at=12,41.9,64.1 [strip=6] [die=wall] [title]
## Teleports the autopilot to each beat and saves frames, so one launch covers the whole level.
func _init() -> void: _run()
func _run() -> void:
	var out := "/tmp/shots"; var at := []; var strip := 1; var die := ""; var title := false; var poster := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("at="): at = Array(a.substr(3).split(",")).map(func(v): return float(v))
		if a.begins_with("strip="): strip = int(a.substr(6))
		if a.begins_with("die="): die = a.substr(4)
		if a == "title": title = true
		if a == "poster": title = true; poster = true
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var app: Node = load("res://main.tscn").instantiate(); app.movie = true; root.add_child(app)
	var t0 := Time.get_ticks_msec()
	while app.screen == null: await process_frame
	var g: Node = app.game
	print("rror: load ms ", Time.get_ticks_msec() - t0)
	if title:
		for i in 25: await process_frame
		if poster: g.hud.visible = false; app.layer.visible = false; await process_frame
		await _save(out, "title"); g.hud.visible = true; app.layer.visible = true
	g.use_bot = true
	for b: float in at:
		var start := 0.0
		for q in g.track.data.sections: if q.b <= b - 1.0 and q.b != 64 and q.b != 144: start = q.b
		g.title_f = 0.0; g._go(start, false)
		while g.sim.alive and g.sim.beat() < b - 0.5: g.sim.step(g.bot.input(g.sim))
		g.sim.log.clear(); g.song = g.sim.t; g.hist.clear(); g._remember(); g._place(0.0); g._camera(10.0); g.cam_h = maxf(0.0, g.sim.height()); g._camera(10.0); g.hud.fade = 0.0
		while g.song / g.track.spb < b and g.mode == "play": await process_frame
		if "tips" in OS.get_cmdline_user_args(): g.use_bot = false; for i in 6: await process_frame
		if "win" in OS.get_cmdline_user_args(): g._win(); for i in 80: await process_frame
		if "pause" in OS.get_cmdline_user_args(): g.pause(); for i in 12: await process_frame
		if die != "": g.deaths = 2 if "joke" in OS.get_cmdline_user_args() else 0
		if die != "": g._event({"k": "die", "why": die, "x": g.sim.x, "y": g.sim.y, "s": g.sim.s, "b": b}); g.sim.alive = false; for i in 14: await process_frame
		for i in strip: await _save(out, "%06.2f_%d" % [b, i]); if strip > 1: await process_frame
	quit()
func _save(out: String, n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
