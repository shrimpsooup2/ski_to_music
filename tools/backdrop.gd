extends SceneTree
## Mountains, clouds and sky only, renders in seconds: tools/backdrop.sh <WxH> <outdir> <beats, e.g. 8,40,88,110,190,270,340,400,470,515> [camera yaw]
func _init(): run()
func run():
	await process_frame; var A := OS.get_cmdline_user_args(); var W: GDScript = load("res://scripts/world.gd"); var w: Node3D = W.new(); root.add_child(w); var T := Track.load_level("res://levels/shiawase.json"); w.track = T; w._atmosphere()
	w.terrain_mat = ShaderMaterial.new(); w.terrain_mat.shader = load("res://shaders/terrain.gdshader"); for i in 2: w.mats["tip%d" % i] = StandardMaterial3D.new()
	var cam := Camera3D.new(); cam.far = 7000; cam.fov = 60; root.add_child(cam)
	for b in A[1].split(","):
		var s := T.dist(float(b)); cam.position = Vector3(0, T.floor_y(s) + 3.0, -s); cam.rotation = Vector3(-0.06, float(A[2]) if A.size() > 2 else 0.0, 0); w.update(float(b), cam.position, s, 0.0)
		var o: Dictionary = w.sky_now
		var lit: Color = o.sun_c * (o.sun_e * 0.50) + o.amb * (o.amb_e * 0.75); var sh: Color = o.sun_c * (o.sun_e * 0.16) + o.amb * (o.amb_e * 1.0)
		for i in 24:   # skier at speed; the camera itself stands still here
			w.weather.tick(1.0 / 30.0, o, cam, Vector3(0, -8, -42), lit, sh, float(b), 0.8, 1.0); await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s/bd%06.1f.png" % [A[0], float(b)])
	quit()
