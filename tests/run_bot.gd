extends SceneTree
## godot --headless -s tests/run_bot.gd [-- level=first_tracks]  -> skis the whole level from the top and from every checkpoint.
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var lv := "shiawase"
	for a in OS.get_cmdline_user_args(): if a.begins_with("level="): lv = a.substr(6)
	var tr := Track.load_level("res://levels/%s.json" % lv)
	for q in Level.open("res://levels/%s.json" % lv, Level.MAIN).problems: print("NOT A VALID LEVEL: ", q); quit(1); return
	var bot := SkiBot.new(tr)
	print("built %.0f m in %d ms, %d obstacles" % [tr.length, Time.get_ticks_msec() - t0, tr.obstacles.size()])
	var bad := 0
	var starts := [0.0]
	for q in tr.data.sections: if q.b > 0: starts.append(q.b)
	var verbose := "-v" in OS.get_cmdline_user_args()
	for st in starts:
		var sim := SkiSim.new(tr); sim.reset(st); bot.reset(st)
		var stop: float = tr.end_beat + 1.0 if st == 0.0 else st + 20.0
		var err := 0.0; var lands := 0; var scr := 0
		while sim.alive and sim.beat() < stop:
			sim.step(bot.input(sim))
			for e in sim.log:
				if verbose and str(int(st)) in OS.get_cmdline_user_args() and e.k != "scrape": print("  %6.2f %-8s %s" % [e.b, e.k, "" if e.k != "land" else "impact %.1f air %.2f beats" % [e.impact, e.air / tr.spb]] + "  u=%.1f/%.1f h=%.1f vx=%.0f %s" % [e.x - tr.center(e.s), tr.half(e.s), e.y - tr.surface(e.s, e.x), sim.vx, e.get("why", "")])
				if e.k == "scrape": scr += 1
			sim.log.clear()
		if sim.alive: print("from beat %3d: ok   scrapes %d" % [st, scr])
		else: bad += 1; print("from beat %3d: DIED at beat %.2f" % [st, sim.beat()])
	print("PASS" if bad == 0 else "FAIL %d" % bad)
	quit(bad)
