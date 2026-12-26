class_name Level
extends RefCounted
## One level file: where it came from, what it says about itself, and whether it is safe to load.
## Built-in, home-made and downloaded levels are all this. The course itself stays a plain dictionary, Track turns it into something you can ski.

const FORMAT := 1
const MAIN := "main"; const MINE := "mine"; const ONLINE := "online"        ## where a level can come from
const PISTES := {"green": Color(0.30, 0.78, 0.45), "blue": Color(0.22, 0.52, 1.0), "red": Color(0.96, 0.24, 0.20), "black": Color(0.03, 0.03, 0.05)}   ## how hard, like on a piste map

## What a course is made of. The checks below and the editor both read these tables: add a thing here and in Track, and it exists everywhere.
const LANES := {"speed": [0.01, 2.0], "grade": [0.0, 0.6], "width": [3.5, 40.0], "center": [-400.0, 400.0]}      ## [beat, value] lists: lowest and highest value
const THINGS := {                                                          ## things on the course: field -> [lowest, highest, default]
	"gate": {}, "pad": {}, "log": {}, "finish": {},
	"kicker": {"air": [1.0, 6.0, 2.0]}, "roll": {"n": [1.0, 4.0, 1.0]}, "gap": {"len": [0.5, 40.0, 2.0]}, "arch": {"clear": [3.0, 8.0, 4.0]},
	"rock": {"x": [-0.9, 0.9, 0.0]}, "tree": {"x": [-0.9, 0.9, 0.0]}, "pillar": {"x": [-0.9, 0.9, 0.0]}, "snowman": {"x": [-0.9, 0.9, 0.0]},
	"fin": {"x": [-0.9, 0.9, 0.0], "len": [0.3, 3.0, 1.0]},
	# the land itself
	"ledge": {"h": [0.5, 40.0, 2.5], "air": [0.5, 8.0, 1.0]},                                                                 # a cliff, h metres down. You land "air" beats later without doing anything
	"pipe": {"len": [2.0, 64.0, 8.0], "up": [0.5, 9.0, 4.0], "side": [-1.0, 1.0, 0.0], "swing": [1.0, 16.0, 4.0], "ease": [0.2, 8.0, 1.5]},      # the sides curl up: both for a halfpipe, one for a banked corner. Let go, and you swing across in "swing" beats
	"lean": {"len": [1.0, 64.0, 8.0], "by": [-1.0, 1.0, 0.3], "ease": [0.2, 8.0, 1.5]},                                       # the slope tips over, up on the right for plus
	"moguls": {"len": [2.0, 64.0, 8.0], "h": [0.2, 2.0, 0.9], "ease": [0.2, 8.0, 1.5]},                                       # a field of bumps, one row each beat
	"deck": {"len": [2.0, 64.0, 8.0], "x": [-0.6, 0.6, 0.0], "side": [-1.0, 1.0, 1.0], "h": [0.5, 6.0, 2.6], "ease": [0.2, 8.0, 1.0]},           # a raised road from x to the edge: a high way and a low way
	"hole": {"len": [0.4, 40.0, 4.0], "from": [-1.0, 1.0, -0.5], "to": [-1.0, 1.0, 0.5], "sheer": [0.0, 1.0, 0.0]},           # a crevasse across part of the piste. Opens and closes like a lens, or straight across when sheer
	# things that move
	"flags": {"x": [-0.9, 0.9, 0.0]},                                                                                        # slalom gate: ride through it, missing one costs nothing
	"rail": {"x": [-0.9, 0.9, 0.0], "to": [-0.9, 0.9, 0.0], "len": [1.0, 32.0, 4.0]},                                        # slides you from x to "to". Starts on snow: ride onto it. Starts over a drop: jump onto it
	"hoop": {"x": [-0.9, 0.9, 0.0], "up": [1.0, 14.0, 4.0], "air": [1.0, 6.0, 2.0], "to": [0.0, 14.0, 4.0]},                 # a ring in the air. Throws you on, to arrive at height "to" exactly "air" beats later
	"ice": {}, "drop": {"x": [-0.9, 0.9, 0.0], "lead": [1.0, 4.0, 2.0]}, "timber": {"side": [-1.0, 1.0, 1.0], "lead": [1.0, 4.0, 2.0]},      # a wall only a slam breaks. A block / a tree that comes down "lead" beats before you get there
}
const ABOUT := ["format", "id", "title", "artist", "author", "piste", "music", "gain", "opening", "offset"]      ## opening: beats the camera takes from the title to the ride, for songs that start slowly. offset: seconds into the song where beat 0 is
const COURSE := ["bpm", "jump_beats", "metres_per_beat", "end_beat", "last_beat", "energy", "sections", "speed", "grade", "width", "walls", "center", "events", "tips", "do"]
const MOST := {"bytes": 2000000, "items": 4000, "metres": 30000.0}         ## nobody gets to hang the game with a level

var data := {}; var source := MAIN; var path := ""; var problems := PackedStringArray()

static func open(file: String, from: String) -> Level:
	var f := FileAccess.open(file, FileAccess.READ); var d: Variant = null
	if f and f.get_length() <= MOST.bytes: var j := JSON.new(); if j.parse(f.get_as_text()) == OK: d = j.data
	return Level.of(d, from, file)
## Takes anything at all, so also whatever the internet sends. Check ok() before you ride it.
static func of(d: Variant, from: String, file := "") -> Level:
	var l := Level.new(); l.source = from; l.path = file; l.problems = check(d, from)
	if d is Dictionary: l.data = d
	if l.ok(): l.data = _fill(d, from)
	return l

func ok() -> bool: return problems.is_empty()
func about(what: String) -> String: return str(data.get(what, ""))
func id() -> String: return about("id")
func title() -> String: return about("title") if about("title") != "" else path.get_base_dir().get_file()
func key() -> String: return source + "/" + id()                           ## the name progress is saved under
func seconds() -> float: return data.end_beat * 60.0 / data.bpm if ok() else 0.0
## Changes whenever the course changes: a run only counts for the exact course it was made on.
func mark() -> String:
	var c := {}
	for k in COURSE: if data.has(k) and k not in ["do", "tips"]: c[k] = data[k]
	return JSON.stringify(JSON.parse_string(JSON.stringify(c))).sha256_text().left(16)

## The song. Levels that travel only name the file: it is looked for next to the level, then in the player's own songs folder.
func song_path() -> String:
	var m := about("music"); if m == "": return ""
	if source == MAIN: return m if ResourceLoader.exists(m) else ""
	for p: String in [path.get_base_dir().path_join(m), Library.root.path_join("songs").path_join(m)]: if FileAccess.file_exists(p): return p
	return ""
func song() -> AudioStream:
	var p := song_path()
	if p == "": return null
	if source == MAIN: return load(p)
	match p.get_extension().to_lower():
		"ogg": return AudioStreamOggVorbis.load_from_file(p)
		"mp3": return AudioStreamMP3.load_from_file(p)
		"wav": return AudioStreamWAV.load_from_file(p)
	return null

func save() -> bool:
	if source == MAIN or not safe_id(data.get("id")) or (source == ONLINE and not ok()): return false      # your own may be half finished
	if path == "": path = Library.folder(source).path_join(id()).path_join("level.json")
	return Store.write(path, data)

# ------------------------------------------------------------------ checks
static func _num(v: Variant, lo: float, hi: float) -> bool: return (v is float or v is int) and is_finite(v) and v >= lo and v <= hi
static func _text(v: Variant, most: int) -> bool: return v is String and v.length() <= most
static func safe_id(s: Variant) -> bool:   # ids become folder names
	if not s is String or s.length() < 1 or s.length() > 40: return false
	for c in s: if c not in "abcdefghijklmnopqrstuvwxyz0123456789_-": return false
	return true
## Everything that is wrong, in words the editor can show. Empty means it will load and can be skied.
static func check(d: Variant, from := MINE) -> PackedStringArray:
	var bad := PackedStringArray()
	if not d is Dictionary: return ["this is not a level file"]
	if not _num(d.get("format", 1), 1, FORMAT): return ["made with a newer version of the game"]
	if not safe_id(d.get("id")): bad.append("the id may only have small letters, digits, - and _")
	if not _text(d.get("title"), 60) or d.title.strip_edges() == "": bad.append("it needs a title")
	for k in ["artist", "author"]: if not _text(d.get(k, ""), 60): bad.append("the %s is too long" % k)
	if not d.get("piste", "blue") in PISTES: bad.append("the piste is green, blue, red or black")
	var m: Variant = d.get("music", "")
	if not _text(m, 120) or (from != MAIN and m != "" and (m != m.get_file() or ":" in m or "\\" in m or m.get_extension().to_lower() not in ["ogg", "mp3", "wav"])): bad.append("the song has to be a plain file name: ogg, mp3 or wav")
	if not _num(d.get("gain", -3.0), -40, 6): bad.append("the volume is out of range")
	if not _num(d.get("opening", 0), 0, 16): bad.append("the opening is 0 to 16 beats")
	if not _num(d.get("offset", 0), 0, 60): bad.append("the song offset is 0 to 60 seconds")
	var limits := {"bpm": [40, 400], "metres_per_beat": [4, 40], "end_beat": [8, 4000], "last_beat": [20, 4100]}; var n0 := bad.size()
	for k in limits: if not _num(d.get(k), limits[k][0], limits[k][1]): bad.append("%s should be %d to %d" % [k.replace("_", " "), limits[k][0], limits[k][1]])
	if not _num(d.get("jump_beats", 1.5), 0.5, 4): bad.append("jump beats should be 0.5 to 4")
	if bad.size() > n0: return bad
	if d.last_beat < d.end_beat + 12: bad.append("leave at least 12 beats to slow down after the end")
	for k in LANES: _list(bad, d, k, true, func(q): return q is Array and q.size() == 2 and _num(q[0], 0, 5000) and _num(q[1], LANES[k][0], LANES[k][1]))
	_list(bad, d, "walls", true, func(q): return q is Array and q.size() == 2 and _num(q[0], 0, 5000) and q[1] is String and Track.WALL.has(q[1]))
	_list(bad, d, "sections", true, func(q): return q is Dictionary and _num(q.get("b"), 0, 5000) and q.get("sky") is String and Moods.SKY.has(q.sky) and _num(q.get("lead", 6), 0.1, 64))
	_list(bad, d, "energy", false, func(q): return q is Array and q.size() == 2 and _num(q[0], 0, 5000) and _num(q[1], 0, 2))
	_list(bad, d, "tips", false, func(q): return q is Array and q.size() == 3 and _num(q[0], 0, 5000) and _text(q[1], 24) and _text(q[2], 48))
	_list(bad, d, "do", false, func(q): return q is Array and q.size() == 2 and _num(q[0], 0, 5000) and _text(q[1], 12))
	_list(bad, d, "events", false, func(q): return q is Dictionary and _num(q.get("b"), 0, d.last_beat) and q.get("t") is String and THINGS.has(q.t) and THINGS[q.t].keys().all(func(f): return _num(q.get(f, THINGS[q.t][f][2]), THINGS[q.t][f][0], THINGS[q.t][f][1])), false)
	if bad.is_empty():
		var top := 0.0
		for q in d.speed: top = maxf(top, q[1])
		if d.last_beat * d.metres_per_beat * top > MOST.metres: bad.append("the course is too long")
		if d.sections[0].b != 0: bad.append("the first part has to start on beat 0")
	return bad
static func _list(bad: PackedStringArray, d: Dictionary, k: String, needed: bool, fine: Callable, sorted := true) -> void:
	var a: Variant = d.get(k, null if needed else []); var last := -1.0
	if not a is Array or a.size() > MOST.items or (needed and a.is_empty()): bad.append("%s is missing or too long" % k); return
	for i in a.size():
		if not fine.call(a[i]): bad.append("%s: number %d is not right" % [k, i + 1]); return
		var b: float = a[i].b if a[i] is Dictionary else a[i][0]
		if sorted and b < last: bad.append("%s: number %d comes before the one in front of it" % [k, i + 1]); return
		last = b
## Only what we know, with everything optional filled in.
static func _fill(d: Dictionary, from: String) -> Dictionary:
	var o := {"format": FORMAT, "artist": "", "author": "", "piste": "blue", "music": "", "gain": -3.0, "offset": 0.0, "jump_beats": Track.JUMP_BEATS, "energy": [[0, 0.7]], "events": [], "tips": [], "do": []}
	for k in ABOUT + COURSE: if d.has(k): o[k] = d[k]
	if o.energy.is_empty(): o.energy = [[0, 0.7]]
	if from != MAIN: o.events = o.events.duplicate(true)
	for e in o.events: for f in THINGS[e.t]: if not e.has(f): e[f] = THINGS[e.t][f][2]
	return o
