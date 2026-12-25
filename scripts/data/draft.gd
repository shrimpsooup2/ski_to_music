class_name Draft
extends RefCounted
## A level being edited. All changes go through here, so undo, checks and saving work for whatever tools the editor gets.

const STEPS := 200
var level: Level; var changed := false
var _back: Array[Dictionary] = []; var _forth: Array[Dictionary] = []

static func fresh(title := "new level") -> Draft:        ## a straight, empty slope
	var d := Draft.new()
	d.level = Level.of({"id": Library.free_id(title), "title": title, "bpm": 120, "metres_per_beat": 16.0, "end_beat": 64, "last_beat": 90, "speed": [[0, 0.1], [4, 0.8], [66, 0.8], [76, 0.05]], "grade": [[0, 0.25], [62, 0.25], [74, 0.03]],
		"width": [[0, 9.0]], "center": [[0, 0.0]], "walls": [[0, "forest"]], "sections": [{"b": 0, "sky": "day"}], "events": [{"b": 64, "t": "finish"}]}, Level.MINE); return d
static func copy(l: Level) -> Draft:                     ## yours is opened as it is, anything else becomes a copy of your own
	var d := Draft.new(); var c := l.data.duplicate(true)
	if l.source != Level.MINE: c.id = Library.free_id(l.title()); c.music = c.music.get_file()
	d.level = Level.of(c, Level.MINE, l.path if l.source == Level.MINE else ""); return d

func put(lane: String, beat: float, value: Variant) -> void:      ## speed, grade, width, center, walls, energy: one value on one beat
	_step(); var a: Array = level.data[lane]; var i := 0
	while i < a.size() and a[i][0] < beat: i += 1
	if i < a.size() and is_equal_approx(a[i][0], beat): a[i] = [beat, value]
	else: a.insert(i, [beat, value])
	_look()
func take(lane: String, beat: float) -> void: _step(); level.data[lane] = level.data[lane].filter(func(q): return not is_equal_approx(q[0], beat)); _look()
func add(thing: Dictionary) -> void: _step(); level.data.events.append(thing); _look()
func remove(thing: Dictionary) -> void: _step(); level.data.events.erase(thing); _look()
func tell(what: String, value: Variant) -> void: _step(); level.data[what] = value; _look()      ## title, artist, bpm, sections ...
func undo() -> bool: return _swap(_back, _forth)
func redo() -> bool: return _swap(_forth, _back)
func save() -> bool:
	if not level.save(): return false
	changed = false; return true

func _step() -> void: _back.append(level.data.duplicate(true)); _forth.clear(); changed = true; if _back.size() > STEPS: _back.pop_front()
func _swap(from: Array[Dictionary], to: Array[Dictionary]) -> bool:
	if from.is_empty(): return false
	to.append(level.data.duplicate(true)); level.data = from.pop_back(); changed = true; _look(); return true
func _look() -> void: level.problems = Level.check(level.data, Level.MINE)
