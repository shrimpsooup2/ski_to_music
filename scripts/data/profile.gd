class_name Profile
## What the game remembers about you: settings, what you wear, how far you got. One small file.

const VERSION := 1
const FRESH := {"version": VERSION, "last": "main/black_snow", "settings": {"music": 1.0, "effects": 1.0, "soft": false, "full": false}, "wear": {}, "runs": {}, "folder": "", "piste": "blue"} ## folder: where you last picked a song. piste: how hard you last made a map
static var data := FRESH.duplicate(true)
static var frozen := false          ## films and tests: always a fresh player, nothing is written

static func path() -> String: return Library.root.path_join("profile.json")
static func read() -> void:
	data = FRESH.duplicate(true)
	var d: Variant = null if frozen else Store.read(path())
	if not d is Dictionary: return
	for k in data: if d.has(k) and typeof(d[k]) == typeof(data[k]) and k not in ["version", "settings"]: data[k] = d[k]
	for k in data.settings: if d.get("settings") is Dictionary and typeof(d.settings.get(k)) == typeof(data.settings[k]): data.settings[k] = d.settings[k]
static func save() -> void: if not frozen: Store.write(path(), data)

static func setting(k: String) -> Variant: return data.settings[k]
static func set_setting(k: String, v: Variant) -> void: data.settings[k] = v; save()

## Your record on a level. A changed course starts from nothing again.
static func run(l: Level) -> Dictionary:
	var r: Variant = data.runs.get(l.key()); var none := {"mark": l.mark(), "best": 0.0, "done": false, "tries": 0, "on_beat": 0.0}
	return none.merged(r, true) if r is Dictionary and r.get("mark") == none.mark else none
static func rode(l: Level, got: float, done: bool, on_beat := 0.0) -> void:
	var r := run(l); r.tries += 1; r.best = maxf(r.best, 1.0 if done else minf(got, 0.99)); r.done = r.done or done
	if done: r.on_beat = maxf(r.on_beat, on_beat)
	data.runs[l.key()] = r; save()
