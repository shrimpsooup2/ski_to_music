extends SceneTree
## How hard is a level for a person? Plays every part many times like somebody who sees where to go but is late, imprecise, sometimes misses a jump or fumbles a slam, and only turns hard once told how.
## godot --headless -s tests/novice.gd -- level=black_snow [skill=0] [runs=24] [shift=115] [from=0 to=9999]     skill 0: first time ever, 1: played for an evening, 2: good
const KINDS := [{"lag": 0.23, "trust": 0.55, "press": 0.115, "miss": 0.07, "aim": 1.5}, {"lag": 0.18, "trust": 0.75, "press": 0.075, "miss": 0.025, "aim": 1.0}, {"lag": 0.13, "trust": 0.9, "press": 0.045, "miss": 0.005, "aim": 0.5}]
func _init() -> void:
	var o := {"level": "black_snow", "skill": "0", "runs": "24", "shift": "0", "from": "0", "to": "9999"}
	for a in OS.get_cmdline_user_args(): o[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var k: Dictionary = KINDS[int(o.skill)]; var tr := Track.load_level("res://levels/%s.json" % o.level); var bot := SkiBot.new(tr); var clean: Array = tr.data.do; var rng := RandomNumberGenerator.new(); rng.seed = 5
	var secs: Array = tr.data.sections; var runs := int(o.runs); var tries := 0.0; var parts := 0
	for si in secs.size():
		var b0: float = secs[si].b; var b1: float = secs[si + 1].b if si + 1 < secs.size() else tr.end_beat; var died := {}; var lost := 0
		if b0 < float(o.from) or b0 >= float(o.to): continue
		for run in runs:
			bot.todo = clean.filter(func(q): return rng.randf() > k.miss or (q[1] != "jump" and rng.randf() > k.miss)).map(func(q): return [q[0] + rng.randfn(0.0, k.press * (1.0 if q[1] == "jump" else 1.4)) / tr.spb, q[1]]); bot.todo.sort_custom(func(p, q): return p[0] < q[0])
			var sim := SkiSim.new(tr); sim.reset(maxf(0.0, b0 - 4.0)); sim.ghost_until = b0 + (4.0 if b0 > 0.0 else 0.0) - 4.0; bot.reset(maxf(0.0, b0 - 4.0)); var seen := []; var off := 0.0; var next := 0.0; var keys := 0; var n := int(k.lag / SkiSim.DT)
			while sim.alive and sim.beat() < b1:
				if sim.t > next: next = sim.t + rng.randf_range(0.3, 0.7); off = rng.randfn(0.0, k.aim)
				seen.append(Vector2(sim.x, sim.vx)); var p: Vector2 = seen[0] if seen.size() <= n else seen.pop_front(); var x: float = p.x + p.y * k.lag * k.trust + (sim.vx - p.y) * k.lag * 0.4 * k.trust      # where they think they are
				var moves := bot.input(sim) & (SkiSim.SPACE | SkiSim.U | SkiSim.D | (SkiSim.L | SkiSim.R if bot.input(sim) & SkiSim.SPACE else 0))
				var want := (bot._x(sim.s + 0.26 * sim.speed) + off - x) / 0.24; if sim.grounded: want += clampf(tr.tilt(sim.s, x), -1.0, 1.0) * SkiSim.PULL      # you feel the slope pull, and hold against it
				keys = 0
				if absf(want) > 5.0: keys = SkiSim.R if want > 0.0 else SkiSim.L; if absf(want) > 17.0 and sim.beat() >= float(o.shift): keys |= SkiSim.SHIFT
				sim.step(moves if moves & SkiSim.SPACE else keys); if sim.alive: sim.log.clear()
			if not sim.alive: lost += 1; var w := "%s@%d" % [sim.log[-1].why, sim.beat()]; died[w] = died.get(w, 0) + 1
		var top := died.keys(); top.sort_custom(func(p, q): return died[p] > died[q]); parts += 1; tries += 1.0 / maxf(0.04, 1.0 - lost / float(runs))
		print("%4d-%-4d %3d%%  %s" % [b0, b1, 100 - 100 * lost / runs, ", ".join(top.slice(0, 5).map(func(q): return "%s x%d" % [q, died[q]]))])
	print("about %.0f crashes to the end" % (tries - parts)); quit()
