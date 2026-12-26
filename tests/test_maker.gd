extends SceneTree
## godot --headless -s tests/test_maker.gd    making a level out of a song. Uses its own folder, never your saves.
## With songs as arguments (-- song=path.mp3 song=other.mp3 piste=black) it makes each one and prints what it found. piste is blue unless said.
const ROOT := "user://test_maker"
var bad := 0
func ok(name: String, c: bool) -> void:
	print(("ok    " if c else "FAIL  ") + name); if not c: bad += 1
func _init() -> void: _run()

func wipe(p: String) -> void:
	for d in DirAccess.get_directories_at(p): wipe(p.path_join(d))
	for f in DirAccess.get_files_at(p): DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)

## A drum machine: a click on every beat from `first` seconds on, a strong one on every bar, and bass under the beats `loud` says.
func drums(bpm: float, first: float, seconds: float, loud: Callable) -> AudioStreamWAV:
	var rate := 44100; var data := PackedByteArray(); data.resize(int(seconds * rate) * 2)
	var spb := 60.0 / bpm
	for i in data.size() / 2:
		var t := float(i) / rate - first
		var v := 0.0
		if t >= 0.0:
			var beat := int(t / spb); var into := t - beat * spb; var big: bool = loud.call(beat)
			v = sin(TAU * 60.0 * into) * exp(-into * 30.0) * (0.8 if beat % 4 == 0 else 0.5) + (0.25 * sin(TAU * 90.0 * t) + 0.2 * sin(TAU * 700.0 * t) if big else 0.02 * sin(TAU * 700.0 * t))
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new(); s.format = AudioStreamWAV.FORMAT_16_BITS; s.mix_rate = rate; s.data = data
	return s

func hear(s: AudioStream) -> Song: return Song.listen(s, func(_p: float) -> bool: return true)

## Both rides of tests/run_bot.gd: from the top and from every checkpoint.
func rides(d: Dictionary) -> Array:
	var tr := Track.from(d); var bot := SkiBot.new(tr); var died: Array = []
	var starts := [0.0]
	for q in d.sections: if q.b > 0: starts.append(float(q.b))
	for st: float in starts:
		var sim := SkiSim.new(tr); sim.reset(st); bot.reset(st)
		var stop: float = tr.end_beat + 9.0 if st == 0.0 else st + 20.0
		while sim.alive and sim.beat() < stop: sim.step(bot.input(sim)); sim.log.clear()
		if not sim.alive: died.append([st, snappedf(sim.beat(), 0.01)])
	return died

func _run() -> void:
	await process_frame; Library.root = ROOT; if DirAccess.dir_exists_absolute(ROOT): wipe(ROOT)
	var piste := "blue"
	for a: String in OS.get_cmdline_user_args(): if a.begins_with("piste="): piste = a.substr(6)
	var songs: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("song="))
	if songs.is_empty(): _ears(); _threes(); _maps(); _tiers(); _refusals()
	else: for a: String in songs: _real(a.substr(5), piste)
	wipe(ROOT); print("PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)

func _ears() -> void:
	for q in [[150.0, 0.25], [128.0, 0.1], [174.0, 0.0], [90.0, 0.4]]:
		var bpm: float = q[0]; var first: float = q[1]
		var song := hear(drums(bpm, first, 60.0, func(beat: int) -> bool: return (beat / 32) % 2 == 1))
		var want := bpm * 2.0 if bpm < Song.SLOWEST else bpm
		# If this fails: the tempo is read wrong, and the whole course drifts off the music
		ok("%d bpm is heard as %.2f" % [int(bpm), song.bpm], absf(song.bpm - want) < 0.05)
		var period := 60.0 / song.bpm
		var off := fposmod(song.offset - first + period * 0.5, period) - period * 0.5
		# If this fails: beat 0 is between the drums, so everything on the course is early or late
		ok("%d bpm starting at %.2f: beats are %+.0f ms off" % [int(bpm), first, off * 1000.0], absf(off) < 0.025)
		# If this fails: bars start on the wrong beat, so obstacles miss the accents of the song
		ok("%d bpm: beat 0 starts a bar" % int(bpm), bpm < Song.SLOWEST or posmod(roundi((song.offset - first) / period), 4) == 0)
	var full := PackedFloat32Array(); var low := PackedFloat32Array()
	for i in 2000: full.append(0.5 if i % 40 == 0 else 0.25); low.append(full[i] * 0.5)
	var heard := Song.of(full, low, 0.01, func(_p: float) -> bool: return true)
	# If this fails: songs are turned down too little or too much, and drown the game or vanish under it
	ok("loudness is in dB of the whole sound (%.2f)" % heard.level, absf(heard.level - linear_to_db(0.25)) < 0.01)
	var steps := PackedFloat32Array(range(96).map(func(i: int) -> float: return -8.0 if (i >= 18 and i < 32) or i >= 74 else (-8.0 - minf(12.0, i - 31.0) if i >= 32 and i < 74 else -20.0)))
	# If this fails: slow fades outvote the drop, and every obstacle lands beside the accents of the song
	ok("bars start where the song steps up", Song._bar_start(steps) == 2)
	# If this fails: silence is turned into a course
	ok("silence has no beat", hear(drums(120.0, 60.0, 20.0, func(_b: int) -> bool: return false)) == null)
	var parts := Mapper.parts(PackedFloat32Array(range(128).map(func(i: int) -> float: return -10.0 if (i >= 32 and i < 64) or i >= 96 else -30.0)))
	# If this fails: the loud parts of a song are not where the course gets hard
	ok("quiet, a build and a drop are told apart %s" % [parts], parts[0] == Mapper.QUIET and parts[3] == Mapper.BUILD and parts[4] == Mapper.DROP and parts[12] == Mapper.DROP)

## Loudness a hundred times a second with a hit of the given strength at each [seconds, strength], for Song.of.
func pattern(seconds: float, hits: Array) -> Song:
	var full := PackedFloat32Array(); full.resize(int(seconds * 100.0)); full.fill(0.01)
	for h: Array in hits:
		var i := roundi(h[0] * 100.0)
		if i < full.size(): full[i] = maxf(full[i], h[1])
	return Song.of(full, full, 0.01, func(_p: float) -> bool: return true)

func _threes() -> void:
	var spb := 60.0 / 164.0; var hits: Array = []
	for i in 160: hits.append([i * spb, 0.5])
	for i in 107: hits.append([i * spb * 1.5, 0.5])      # hits as strong as the beat also come every beat and a half
	var full := PackedFloat32Array(); full.resize(6000); full.fill(0.01)
	for h: Array in hits: var i := roundi(h[0] * 100.0); if i < full.size(): full[i] = h[1]
	var rough := Song._rough_tempo(Song._onsets(full, full), 0.01)
	# If this fails: this song no longer fools the rough guess, and the check below proves nothing
	ok("the rough guess is two thirds of it (%.2f)" % rough, absf(rough - 164.0 / 1.5) < 1.0)
	var song := pattern(60.0, hits)
	# If this fails: a song that leans on threes is ridden at two thirds of its tempo, with half the course between the beats
	ok("hits every beat and a half as well are still 164 bpm (%.2f)" % song.bpm, absf(song.bpm - 164.0) < 0.05)

## How much there is to do on a course: keys to press and things to steer round.
func busy(d: Dictionary) -> int: return d.do.size() + d.events.filter(func(e: Dictionary) -> bool: return e.t in ["tree", "rock", "fin"]).size()

func _tiers() -> void:
	# If this fails: the game offers a difficulty the maker cannot make, or the other way round
	ok("there is a way to make every piste", Mapper.TIERS.keys() == Level.PISTES.keys())
	var song := Song.new(); song.bpm = 150.0; song.seconds = 100.0
	for i in 250: song.loud.append([-30.0, -18.0, -8.0, -8.0][(i / 32) % 4])
	var counts: Array = []
	for piste: String in Level.PISTES:
		var d := Prover.prove(Mapper.plan(song, 7, piste), {"id": "made", "title": "made", "music": "song.mp3"}, func(_p: float) -> bool: return true)
		var l := Level.of(d, Level.MINE)
		# If this fails: a difficulty writes a level the game refuses, or one that says it is another difficulty
		ok("%s: the level is clean and says so %s" % [piste, l.problems], l.ok() and l.about("piste") == piste)
		# If this fails: a difficulty asks for something nobody can do
		var died := rides(d); ok("%s: it can be ridden %s" % [piste, died], died.is_empty())
		counts.append(busy(d))
	# If this fails: picking a harder piste does not give more to do
	ok("every piste is busier than the one before %s" % [counts], counts[0] < counts[1] and counts[1] < counts[2] and counts[2] < counts[3])
	# If this fails: black is hardly harder than green, mostly because the prover took its moves out again
	ok("black is at least twice as busy as green", counts[3] >= 2 * counts[0])

func _maps() -> void:
	for bpm in [112.0, 150.0, 188.0]:
		var song := Song.new(); song.bpm = bpm; song.seconds = 100.0
		for i in int(100.0 * bpm / 60.0): song.loud.append([-30.0, -18.0, -8.0, -8.0][(i / 32) % 4])
		var about := {"id": "made", "title": "made", "music": "song.mp3"}
		var a := Prover.prove(Mapper.plan(song, 7, "blue"), about, func(_p: float) -> bool: return true)
		var l := Level.of(a, Level.MINE)
		# If this fails: the maker writes levels the game refuses to load
		ok("%d bpm: the level is clean %s" % [int(bpm), l.problems], l.ok())
		# If this fails: a made level has a spot nobody can get past, from the top or from a checkpoint
		var died := rides(l.data); ok("%d bpm: it can be ridden %s" % [int(bpm), died], died.is_empty())
		var kinds := {}
		for e in a.events: kinds[e.t] = true
		# If this fails: the prover gets a ride through by taking out nearly everything
		ok("%d bpm: it is still full of things (%d, %d kinds)" % [int(bpm), a.events.size(), kinds.size()], a.events.size() > 40 and kinds.size() >= 7 and not a.do.is_empty())
		# If this fails: the same song gives another course every time, and records are lost
		ok("%d bpm: the same song gives the same course" % int(bpm), JSON.stringify(Prover.prove(Mapper.plan(song, 7, "blue"), about, func(_p: float) -> bool: return true)) == JSON.stringify(a))
	var song := Song.new(); song.bpm = 140.0
	for i in 200: song.loud.append(-10.0)
	# If this fails: stopping does not stop, and leaving the page hangs the game
	ok("a prover that is told to give up does", Prover.prove(Mapper.plan(song, 1, "black"), {"id": "made", "title": "made"}, func(_p: float) -> bool: return false).is_empty())

func _refusals() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)
	var junk := ROOT.path_join("junk.mp3"); var f := FileAccess.open(junk, FileAccess.WRITE); f.store_string("this is not music"); f.close()
	for q in [["no.ogg", "not an mp3"], [ROOT.path_join("gone.mp3"), "missing"], [junk, "not music inside"]]:
		var got := Maker.new().make(q[0], "blue")
		# If this fails: a bad file crashes the game or makes a level of nothing
		ok("refused, %s: %s" % [q[1], got.get("why", "")], not got.ok and got.why != "")
	# If this fails: a refused file leaves a half made level behind
	ok("and nothing was written", Library.list(Level.MINE).is_empty())

func _real(path: String, piste: String) -> void:
	var t := Time.get_ticks_msec(); var maker := Maker.new(); var got := maker.make(path, piste)
	ok("%s: %s" % [path.get_file(), got.get("why", "made")], got.ok)
	if not got.ok: return
	var l := Library.find(got.level.key()); var d: Dictionary = l.data
	var parts := ""; var at := 0
	for q in d.energy: parts += " %d:%.2f" % [q[0], q[1]]; at += 1
	print("      bpm %.3f offset %.3f gain %.1f piste %s beats %d events %d, to do %d (%.2f a second), took %.1f s" % [d.bpm, d.offset, d.gain, d.piste, d.end_beat, d.events.size(), busy(d), busy(d) / (d.end_beat * 60.0 / d.bpm), (Time.get_ticks_msec() - t) / 1000.0])
	print("      parts (beat:energy)%s" % parts)
	ok("its song is next to it and loads", l.song_path() != "" and l.song().get_length() > 1.0)
	ok("it can be ridden %s" % [rides(d)], rides(d).is_empty())
