extends SceneTree
## A picture of every page: godot --fixed-fps 30 -s tools/pages.gd -- out=<dir> [only=title,levels] [level=main/first_tracks]     (tools/shots.sh explains the display flags)
func _init() -> void: _run()
func _run() -> void:
	var out := "/tmp/pages"; var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("only="): only = a.substr(5).split(",")
	DirAccess.make_dir_recursive_absolute(out); await process_frame; var app: Node = load("res://main.tscn").instantiate(); app.movie = true; root.add_child(app)
	while app.screen == null: await process_frame
	if "fast" in OS.get_cmdline_user_args(): root.msaa_3d = Viewport.MSAA_DISABLED; RenderingServer.directional_shadow_atlas_set_size(1024, true); app.game.world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	print("rror: ready ", Time.get_ticks_msec())
	var g: Node = app.game; var l: Level = g.level; Profile.rode(l, 0.62, false); Profile.rode(Library.find("main/first_tracks"), 1.0, true, 0.91)
	for q in [["title"], ["levels", {"tab": "main"}], ["levels", {"tab": "mine"}], ["levels", {"tab": "online"}], ["gear"], ["settings"], ["editor", {"beat": 137.0}], ["pause"], ["result"]]:
		var n: String = q[0] + ("_" + q[1].tab if q.size() > 1 and q[1].has("tab") else "")
		if only.size() and n not in only and q[0] not in only: continue
		if q[0] in ["pause", "result"]:
			g.use_bot = true; g.start(100.0 if q[0] == "pause" else 512.0); while g.sim.beat() < (103.0 if q[0] == "pause" else 514.0): await process_frame
			if q[0] == "pause": g.pause()
			else: g._win()
		else: app.go(q[0], q[1] if q.size() > 1 else {})
		for i in 34 if q[0] in ["gear", "result"] else 14: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
		if q[0] in ["pause", "result"]: app.leave()
		else: app.screen.cancel()
	quit()
