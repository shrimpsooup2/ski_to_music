extends SceneTree
## godot --headless -s tests/test_controls.gd    checks every air/ground control against the design
var tr: Track; var bad := 0
func fly(keys: int, secs := 0.35, pre := 0) -> SkiSim:   # launch off beat 2 (open slope), then hold keys from 0.1 s
	var s := SkiSim.new(tr); s.reset(6.0); s.step(pre | SkiSim.SPACE)
	for i in 24: s.step(pre)
	for i in int(secs / SkiSim.DT): s.step(keys)
	return s
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func has(s: SkiSim, k: String) -> bool: return s.log.any(func(e): return e.k == k)
func _init() -> void:
	tr = Track.load_level("res://levels/first_tracks.json")
	var S := SkiSim; var x0 := tr.center(tr.dist(6.0))
	var g := func(keys: int, secs: float) -> float: var q := SkiSim.new(tr); q.reset(6.0); (func(): for i in int(secs / S.DT): q.step(keys)).call(); return q.vx
	ok("A turns left, D turns right", g.call(S.L, 0.2) < -8 and g.call(S.R, 0.2) > 8)
	ok("shift turns harder", g.call(S.R | S.SHIFT, 0.2) > g.call(S.R, 0.2) * 1.5)
	ok("turning bites within 100 ms", g.call(S.R, 0.1) > S.TURN * 0.75)
	var n := fly(0, 0.25); var y := func(s: SkiSim) -> float: return s.height()
	ok("jump is airborne", not n.grounded and n.height() > 0.5)
	ok("A and D steer in the air", fly(S.L, 0.25).x < n.x - 1.0 and fly(S.R, 0.25).x > n.x + 1.0)
	ok("shift W drops faster", y.call(fly(S.U | S.SHIFT, 0.2)) < y.call(fly(0, 0.2)) - 0.4)
	ok("shift S floats", fly(S.D | S.SHIFT, 0.5).height() > maxf(0.0, fly(0, 0.5).height()) + 0.4 and fly(S.D | S.SHIFT, 0.5).gliding)
	var d := fly(S.R | S.SHIFT, 0.25); ok("shift D falls faster and cuts right", d.height() < n.height() and d.x > fly(S.R, 0.25).x + 0.5)
	var a := fly(S.L | S.SHIFT, 0.25); ok("shift A falls faster and cuts left", a.height() < n.height() and a.x < fly(S.L, 0.25).x - 0.5)
	ok("space + S double jumps", has(fly(S.SPACE | S.D, 0.1), "double"))
	var late := func(keys: int, secs: float) -> SkiSim:   # coast to the top of the jump first
		var s := SkiSim.new(tr); s.reset(6.0); s.step(S.SPACE)
		for i in int(0.40 / S.DT): s.step(0)
		for i in int(secs / S.DT): s.step(keys)
		return s
	ok("double jump goes back up", late.call(S.SPACE | S.D, 0.2).height() > late.call(0, 0.0).height() + 1.0)
	var w := fly(S.SPACE | S.U, 0.15); ok("space + W slams down", has(w, "slam") and w.grounded)
	var l: SkiSim = late.call(S.SPACE | S.L, 0.02); var r: SkiSim = late.call(S.SPACE | S.R, 0.02)
	ok("space + A slams down-left", has(l, "slam") and l.vx < -30); ok("space + D slams down-right", has(r, "slam") and r.vx > 30)
	var c := SkiSim.new(tr); c.reset(6.0); for i in 60: c.step(S.SPACE | S.R)
	ok("jumping while turning is not a slam", has(c, "jump") and not has(c, "slam"))
	var q := SkiSim.new(tr); q.reset(6.0); for i in 40: q.step(S.SPACE)
	for i in 5: q.step(S.SPACE | S.U)
	ok("holding space, then W, slams", has(q, "slam"))
	var j := SkiSim.new(tr); j.reset(6.0); j.step(S.SPACE); while not j.grounded: j.step(0)
	ok("a jump lasts 1.5 beats", absf((j.beat() - 6.0) - 1.5) < 0.06)
	print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)
