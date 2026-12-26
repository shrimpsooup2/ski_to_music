class_name Prover
extends RefCounted
## Makes sure a mapped course can be ridden: the autopilot skis it, and whatever it cannot get past is taken out.
## It checks what tests/run_bot.gd checks: the whole way from the top, and 20 beats from every checkpoint.

const FROM_CHECKPOINT := 20.0

## Returns the level file of a course the autopilot finishes. Takes moves out of the map as needed.
## tick takes how far it is (0..1) and answers false to give up.
## {} if it gave up, or if it keeps crashing with nothing left to take out (the problem is then not a move).
static func prove(map: Mapper, about: Dictionary, tick: Callable) -> Dictionary:
	while true:
		var d := map.level(about)
		var track := Track.from(d)
		var bot := SkiBot.new(track)
		var rides: Array = [[0.0, track.end_beat + 9.0]]      # past the finish, to where the game calls it won
		for q in d.sections: if q.b > 0 and q.b < d.end_beat: rides.append([float(q.b), q.b + FROM_CHECKPOINT])
		var total := 0.0
		for r in rides: total += r[1] - r[0]
		var done := 0.0; var clean := true
		for r in rides:
			var crash := _ride(track, bot, r[0], r[1], func(b: float) -> bool: return tick.call(minf(1.0, (done + b - r[0]) / total)))
			if crash == INF: return {}
			if crash >= 0.0:
				if not _clear(map, crash): return {}
				clean = false
				break
			done += r[1] - r[0]
		if clean: return d
	return {}

## Rides from one beat to another. -1 if it got there, INF if told to give up, else the beat it crashed on.
static func _ride(track: Track, bot: SkiBot, from: float, to: float, tick: Callable) -> float:
	var sim := SkiSim.new(track)
	sim.reset(from); bot.reset(from)
	var n := 0
	while sim.alive and sim.beat() < to:
		sim.step(bot.input(sim))
		sim.log.clear()
		n += 1
		if n % 480 == 0 and not tick.call(sim.beat()): return INF
	return -1.0 if sim.alive else sim.beat()

## Takes out what was around a crash: everything in reach of it, or else the last move before it. False if there was none.
static func _clear(map: Mapper, crash: float) -> bool:
	var reach := map.jump + 1.0
	var before := map.moves.size()
	map.moves = map.moves.filter(func(m): return m.to < crash - reach or m.from > crash + 0.5)
	if map.moves.size() < before: return true
	for i in range(map.moves.size() - 1, -1, -1):
		if map.moves[i].from <= crash: map.moves.remove_at(i); return true
	return false
