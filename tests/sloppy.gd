extends SceneTree
## How forgiving is it? The autopilot plays with human-ish reaction delay and timing error.
## godot --headless -s tests/sloppy.gd -- delay=0.07 err=0.05 level=shiawase from=0 to=256
func _init() -> void:
	var delay := 0.07; var err := 0.05; var lv := "shiawase"; var lo := 0.0; var hi := 9999.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("delay="): delay = float(a.substr(6))
		if a.begins_with("level="): lv = a.substr(6)
		if a.begins_with("from="): lo = float(a.substr(5))
		if a.begins_with("to="): hi = float(a.substr(3))
		if a.begins_with("err="): err = float(a.substr(4))
	var tr := Track.load_level("res://levels/%s.json" % lv); var clean: Array = tr.data.do; var rng := RandomNumberGenerator.new(); rng.seed = 1
	var bot := SkiBot.new(tr); var secs: Array = tr.data.sections; const RUNS := 12; var line := PackedStringArray()
	for si in secs.size():
		if secs[si].b < lo or secs[si].b >= hi: continue
		var died := {}; var b0: float = secs[si].b; var b1: float = secs[si + 1].b if si + 1 < secs.size() else tr.end_beat
		for run in RUNS:
			bot.todo = clean.map(func(q): return [q[0] + rng.randfn(0.0, err) / tr.spb - delay / tr.spb * 0.0, q[1]])
			var sim := SkiSim.new(tr); sim.reset(maxf(0, b0 - 4.0)); sim.ghost_until = b0; bot.reset(maxf(0, b0 - 4.0)); var buf := []; var hist := ""; var nd := int(delay / SkiSim.DT)
			while sim.alive and sim.beat() < b1:
				buf.append(bot.input(sim)); var steer: int = buf[0] if buf.size() <= nd else buf.pop_front()
				var now: int = buf[-1] if buf.size() else steer
				sim.step((steer & (SkiSim.L | SkiSim.R | SkiSim.SHIFT)) if not now & SkiSim.SPACE else now)
				if "-v" in OS.get_cmdline_user_args(): for e in sim.log: if e.k in ["jump", "launch", "land", "slam", "double", "die", "bonk"]: hist += "%s@%.2f(u%.1f h%.1f) " % [e.k, e.b, e.x - tr.center(e.s), e.y - tr.surface(e.s, e.x)]
				if sim.alive: sim.log.clear()
			if not sim.alive: var w: String = "%s@%.0f" % [sim.log[-1].why, sim.beat()]; died[w] = died.get(w, 0) + 1; if hist != "": print("  ", hist)
		var tot := 0
		for k in died: tot += died[k]
		print("beats %3d-%3d  cleared %2d/%d  %s" % [b0, b1, RUNS - tot, RUNS, died if tot else ""])
	quit()
