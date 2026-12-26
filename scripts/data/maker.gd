class_name Maker
extends RefCounted
## Turns an .mp3 into a level of yours: listens to it, writes a course, proves it, and stores it next to a copy of the song.
## make() takes a while, so run it on a thread and read stage and done from outside. Set stop to make it give up.

const SHORTEST := 30.0; const LONGEST := 480.0      ## seconds of song
const LOUDNESS := -16.0                             ## dB every song is turned down to, so they are as loud as the built-in ones

var stage := "reading the song"
var done := 0.0               ## of the whole job, 0..1
var stop := false

## piste: how hard, a key of Level.PISTES.
## Answers {"ok": true, "level": Level} or {"ok": false, "why": words for the player}. Nothing is written unless it is ok.
func make(path: String, piste: String) -> Dictionary:
	if path.get_extension().to_lower() != "mp3": return _no("that is not an mp3")
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty(): return _no("could not open the file")
	var stream := AudioStreamMP3.load_from_buffer(bytes)
	if stream == null or stream.get_length() <= 0.0: return _no("that file does not play")
	if stream.get_length() < SHORTEST: return _no("too short, it needs half a minute")
	if stream.get_length() > LONGEST: return _no("too long, 8 minutes at most")

	stage = "listening to it"
	var song := Song.listen(stream, _tick.bind(0.0, 0.3))
	if stop: return _no("stopped")
	if song == null or song.loud.size() < 32: return _no("could not find a beat in it")

	stage = "test riding the course"
	var name := path.get_file().get_basename()
	var parts := name.split(" - ", true, 1)
	var title := (parts[-1] if parts[-1].strip_edges() != "" else name).strip_edges().to_lower().left(60)
	if title == "": title = "my song"
	var about := {"id": Library.free_id(title), "title": title, "artist": parts[0].strip_edges().to_lower().left(60) if parts.size() > 1 else "", "author": "made from the song",
		"music": "song.mp3", "offset": snappedf(song.offset, 0.001), "gain": snappedf(clampf(LOUDNESS - song.level, -24.0, 0.0), 0.1)}
	var data := Prover.prove(Mapper.plan(song, hash(bytes), piste), about, _tick.bind(0.3, 1.0))
	if stop: return _no("stopped")
	if data.is_empty(): return _no("could not make a course that can be ridden")

	stage = "saving"
	var level := Level.of(data, Level.MINE)
	assert(level.ok(), "made a broken level: %s" % [level.problems])
	if not level.ok(): return _no(level.problems[0])
	var folder := Library.folder(Level.MINE).path_join(level.id())
	if DirAccess.make_dir_recursive_absolute(folder) not in [OK, ERR_ALREADY_EXISTS]: return _no("could not save it")
	var copy := FileAccess.open(folder.path_join("song.mp3"), FileAccess.WRITE)
	if copy == null or not copy.store_buffer(bytes): return _no("could not save the song")
	copy.close()
	level.path = folder.path_join("level.json")
	if not level.save(): return _no("could not save it")
	done = 1.0
	return {"ok": true, "level": level}

func _no(why: String) -> Dictionary: return {"ok": false, "why": why}
func _tick(part: float, from: float, to: float) -> bool: done = maxf(done, lerpf(from, to, part)); return not stop
