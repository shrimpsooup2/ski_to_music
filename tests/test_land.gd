extends SceneTree
## godot --headless -s tests/test_land.gd    the rules of the land itself: cliffs, halfpipes, banks, side slopes, moguls, raised roads and half-width crevasses, on a bare straight hill
var bad := 0; const S := preload("res://scripts/sim.gd")
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func hill(events: Array, more := {}) -> Track:
	var d := {"id": "t", "title": "t", "bpm": 120, "jump_beats": 2, "metres_per_beat": 12, "end_beat": 60, "last_beat": 80, "speed": [[0, 1.0]], "grade": [[0, 0.3]], "width": [[0, 8]], "center": [[0, 0]], "walls": [[0, "forest"]], "sections": [{"b": 0, "sky": "day"}], "events": events}
	d.merge(more, true); var l := Level.of(d, Level.MAIN); if not l.ok(): ok("the level is fine %s" % [l.problems], false)
	return Track.from(l.data)
func ride(t: Track, to: float, moves := [], x := 0.0, from := 4.0) -> SkiSim:      # moves: [beat, keys, for how many beats]
	var s := SkiSim.new(t); s.reset(from); s.x = x; s.y = t.surface(s.s, x)
	while s.alive and s.beat() < to:
		var k := 0
		for m in moves: if s.beat() >= m[0] and s.beat() < m[0] + m[2]: k |= m[1]
		s.step(k)
	return s
func lands(s: SkiSim) -> Array: return s.log.filter(func(e): return e.k == "land").map(func(e): return e.b)
func why(s: SkiSim) -> String: return "" if s.alive else s.log[-1].why
func near(a: float, b: float, by := 0.05) -> bool: return absf(a - b) < by

func _init() -> void:
	# cliffs: hands off, you land on the beat, whatever the height
	for q: Array in [[1.0, 2.5], [1.0, 4.4], [2.0, 6.0], [2.0, 15.0], [4.0, 30.0]]:
		var r := ride(hill([{"b": 8.13, "t": "ledge", "h": q[1], "air": q[0]}]), 14.0); ok("off a cliff of %.0f m, down %.0f beats later" % [q[1], q[0]], r.alive and lands(r).size() == 1 and near(lands(r)[0], 8.13 + q[0]))
	var t := hill([{"b": 8, "t": "ledge"}, {"b": 10, "t": "ledge"}, {"b": 12, "t": "ledge"}]); ok("down a staircase in time", lands(ride(t, 15.0)).map(func(b): return roundf(b * 10.0) / 10.0) == [9.0, 11.0, 13.0])
	ok("the hill is lower after a cliff", near(t.floor_y(t.dist(7)) - t.floor_y(t.dist(14)), 7.0 * 12.0 * 0.3 + 3 * 2.5, 0.2)); ok("the camera's floor has no edges", (func(): var top := 0.0; for i in 400: var s := t.dist(6.0) + i * 0.25; top = maxf(top, absf(t.floor_y(s + 0.25) + t.eased(s + 0.25) - t.floor_y(s) - t.eased(s))); return top < 0.25).call())
	# a halfpipe is a pendulum. However high you start, you are across after the same number of beats
	t = hill([{"b": 5, "t": "pipe", "len": 40, "up": 4, "swing": 4}])
	for x: float in [2.0, 4.0, 6.0]: var a := ride(t, 12.0, [], x, 8.0); var b := ride(t, 10.0, [], x, 8.0); ok("from %.0f m up the side, let go: in the middle after 2 beats (%.1f), on the other side after 4 (%.1f)" % [x, b.x, a.x], absf(b.x) < x * 0.22 and a.x < -x * 0.55)
	ok("a longer swing takes longer", ride(hill([{"b": 5, "t": "pipe", "len": 40, "up": 4, "swing": 8}]), 12.0, [], 5.0, 8.0).x > -1.5)
	var up := ride(t, 16.0, [[8.0, S.L, 8.0]]); ok("holding a key keeps you up on the side, safely (%.1f)" % up.x, up.alive and up.x < -4.5 and up.log.all(func(e): return e.k != "scrape")); ok("and turning hard takes you higher", ride(t, 10.0, [[8.0, S.L | S.SHIFT, 2.0]]).x < up.x)
	ok("on flat snow letting go still stops you", absf(ride(hill([]), 9.0, [[6.0, S.R, 1.0]]).vx) < 0.5)
	# a bank on the outside of a corner carries you round
	var bend := {"center": [[8, 0], [11, 32]]}; var with := ride(hill([{"b": 7, "t": "pipe", "len": 5.4, "up": 4.2, "side": -1}], bend), 14.0, [[8.0, S.R, 3.2]]); ok("a corner with a bank only needs turning", with.alive and with.log.all(func(e): return e.k != "scrape")); ok("without the bank it is too tight for that", ride(hill([], bend), 14.0, [[8.0, S.R, 3.2]]).log.any(func(e): return e.k in ["scrape", "die"]))
	# a slope that leans pulls you down it, but you can hold against it
	t = hill([{"b": 6, "t": "lean", "len": 10, "by": 0.3}]); ok("a side slope pulls you down it", ride(t, 9.0).x < -2.0); ok("you can hold against it", ride(t, 9.0, [[6.0, S.R, 3.0]]).x > 2.0)
	# moguls push you into the troughs, one row each beat
	t = hill([{"b": 6, "t": "moguls", "len": 12, "h": 1.0}]); var s10 := t.dist(10); ok("moguls sit on the beat", t.form(s10, 0.0) > 0.95 and t.form(s10, 3.0) < 0.05 and t.form(t.dist(11), 0.0) < 0.05); var m := ride(t, 20.0, [], 1.0); ok("and can be ridden without a key", m.alive)
	# a crevasse across part of the piste
	t = hill([{"b": 8, "t": "hole", "len": 6, "from": -0.4, "to": 1.0}]); ok("beside a hole there is snow", ride(t, 16.0, [], -5.5).alive); ok("in it there is none", why(ride(t, 16.0)) in ["fall", "cliff"]); ok("a hole that is not sheer starts closed", not t.in_hole(t.dist(8.02), 7.0) and t.in_hole(t.dist(11), 7.0))
	t = hill([{"b": 8, "t": "hole", "len": 1, "from": -1, "to": 1, "sheer": 1}]); ok("a sheer one can be jumped", ride(t, 12.0, [[7.4, S.SPACE, 0.2]]).alive)
	# a raised road
	t = hill([{"b": 8, "t": "deck", "len": 8, "x": 0.0, "side": 1, "h": 2.6}]); ok("the high way is up there", near(ride(t, 12.0, [], 4.0).y - t.floor_y(t.dist(12)), 2.6, 0.1)); ok("the low way is not", near(ride(t, 12.0, [], -4.0).y - t.floor_y(t.dist(12)), 0.0, 0.1))
	ok("you cannot steer up its side", ride(t, 14.0, [[11.0, S.R, 3.0]], -4.0).x < 0.5); var d := ride(t, 20.0, [], 4.0); ok("at its end you drop, and land", d.alive and lands(d).size() == 1 and lands(d)[0] > 16.4 and lands(d)[0] < 17.4)
	t = hill([], {"walls": [[0, "ridge"]]}); ok("off the edge of a ridge", why(ride(t, 12.0, [[5.0, S.R, 6.0]])) in ["fall", "cliff"]); ok("but never after the finish", ride(t, 68.0, [[60.4, S.R | S.SHIFT, 7.0]], 0.0, 59.0).alive)
	print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)
