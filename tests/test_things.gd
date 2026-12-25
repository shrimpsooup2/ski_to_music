extends SceneTree
## godot --headless -s tests/test_things.gd    the rules of rails, rings, ice walls, falling blocks and trees, and slalom gates, on a bare straight hill
var bad := 0; const S := preload("res://scripts/sim.gd")
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func hill(events: Array) -> Track:
	var d := {"id": "t", "title": "t", "bpm": 120, "jump_beats": 2, "metres_per_beat": 12, "end_beat": 60, "last_beat": 80, "speed": [[0, 1.0]], "grade": [[0, 0.3]], "width": [[0, 8]], "center": [[0, 0]], "walls": [[0, "forest"]], "sections": [{"b": 0, "sky": "day"}], "events": events}
	var l := Level.of(d, Level.MAIN); ok("the level is fine %s" % [l.problems], l.ok()); return Track.from(l.data)
## moves: [beat, keys, for how many beats]. x: where to start
func ride(t: Track, to: float, moves := [], x := 0.0, from := 4.0) -> SkiSim:
	var s := SkiSim.new(t); s.reset(from); s.x = x; s.y = t.surface(s.s, x)
	while s.alive and s.beat() < to:
		var k := 0
		for m in moves: if s.beat() >= m[0] and s.beat() < m[0] + m[2]: k |= m[1]
		s.step(k)
	return s
func count(s: SkiSim, k: String) -> int: return s.log.filter(func(e): return e.k == k).size()
func why(s: SkiSim) -> String: return "" if s.alive else s.log[-1].why

func _init() -> void:
	# gates: missing one never hurts
	var t := hill([{"b": 8, "t": "flags", "x": 0.5}]); ok("through a gate", ride(t, 9, [], 4.0).log.any(func(e): return e.k == "flags" and e.ok)); var m := ride(t, 9, [], -4.0); ok("past a gate", m.alive and m.log.any(func(e): return e.k == "flags" and not e.ok))
	# ice: only a slam breaks it, on the ground or from above, and only close to it
	t = hill([{"b": 10, "t": "ice"}]); var jump := [8.0, S.SPACE, 0.2]
	ok("riding into ice", why(ride(t, 11)) == "ice"); ok("just jumping does not help", why(ride(t, 11, [jump])) == "ice")
	for at: float in [8.9, 9.1, 9.3, 9.6, 9.8]: var q := ride(t, 11, [jump, [at, S.SPACE | S.U, 0.2]]); ok("a slam at %.1f breaks it" % at, q.alive and count(q, "smash") == 1)
	ok("a slam far too early does not", why(ride(t, 11, [[5.0, S.SPACE, 0.2], [6.0, S.SPACE | S.U, 0.2]])) == "ice"); ok("it is whole again on the next try", (func(): var q := ride(t, 11, [jump, [9.0, S.SPACE | S.U, 0.2]]); q.reset(4.0); return not t.obstacles[0].hit).call())
	# a tree across the piste is a log, a block is a rock
	t = hill([{"b": 8, "t": "timber", "side": -1}, {"b": 14, "t": "drop", "x": 0.0}]); ok("into the tree", why(ride(t, 9)) == "timber"); ok("over the tree, into the block", why(ride(t, 15, [[7.0, S.SPACE, 0.2]])) == "drop")
	ok("over the tree, round the block", ride(t, 16, [[7.0, S.SPACE, 0.2], [10.0, S.R, 0.8]]).alive)
	# rails: ride on, slide, jump across a drop, land on the next one
	t = hill([{"b": 9, "t": "gap", "len": 10}, {"b": 7, "t": "rail", "x": 0.0, "to": 0.0, "len": 5.4}, {"b": 12.6, "t": "rail", "x": 0.5, "to": 0.0, "len": 7.0}]); var r := ride(t, 10.0)
	ok("a rail on the snow takes you with it", r.alive and not r.rail.is_empty() and absf(r.y - t.rail_y(r.rail, r.s)) < 0.01); ok("steering does nothing on it", absf(ride(t, 11.0, [[9.5, S.R | S.SHIFT, 1.4]]).x) < 0.2)
	ok("doing nothing, you fall off the end", why(ride(t, 18.0)) in ["fall", "cliff"]); ok("beside the rail there is only the drop", why(ride(t, 18.0, [], 5.0)) in ["fall", "cliff"])
	for at: float in [11.3, 11.7, 12.0, 12.3, 12.5]:      # early, right, late, and just off the end
		var q := ride(t, 23.0, [[at, S.SPACE | S.R, 0.2], [at + 0.2, S.R, 0.25]]); ok("jumping across at %.1f" % at, q.alive and count(q, "rail") == 2 and q.grounded and q.rail.is_empty())
	var land := ride(t, 14.1, [[12.0, S.SPACE | S.R, 0.2], [12.2, S.R, 0.25]]); ok("a jump from rail to rail takes exactly two beats", not land.rail.is_empty() and absf(land.log.filter(func(e): return e.k == "rail")[1].b - 14.0) < 0.12)
	# rings: from one to the next to the snow, each exactly on its beat
	t = hill([{"b": 8, "t": "kicker", "air": 4.5}, {"b": 8.5, "t": "gap", "len": 11}, {"b": 12, "t": "hoop", "x": 0.0, "up": 9, "air": 4, "to": 5}, {"b": 16, "t": "hoop", "x": 0.4, "up": 5, "air": 4, "to": 0}]); var h := ride(t, 22.0, [[13.0, S.R, 0.4]])
	ok("ring to ring to the snow", h.alive and count(h, "hoop") == 2 and h.grounded); ok("landing on the beat (%.2f)" % h.log.filter(func(e): return e.k == "land")[-1].b, absf(h.log.filter(func(e): return e.k == "land")[-1].b - 20.0) < 0.1)
	ok("a missed ring is a long way down", why(ride(t, 22.0, [[8.6, S.L, 3.0]])) in ["fall", "cliff"])
	# starting over a drop: you come flying in and land where the snow is
	var f := ride(t, 21.0, [], 0.0, 16.2); ok("a restart over a drop flies you in", f.alive and f.grounded)
	print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)
