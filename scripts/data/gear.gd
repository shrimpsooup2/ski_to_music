class_name Gear
## Everything the rider can wear. A new look is one line here; a new kind of thing is a slot here plus the line in Skier.wear() that puts it on.
## "needs" is optional: the key of the level you have to finish first, for example "main/shiawase".
## Skis may set anything that is in Ski.LOOK, what they leave out stays as it is there.

const SLOTS := {"body": "colour", "skis": "skis"}       ## slot -> what the screen calls it
const ITEMS := {
	"body": [{"id": "orange", "name": "orange", "color": Color(1.0, 0.33, 0.05)}],
	"skis": [{"id": "standard", "name": "standard", "tint": Color(1.0, 0.33, 0.05)}],
}

static func worn(slot: String) -> Dictionary:           ## what you have on. Falls back to the first item if yours is gone
	for q in ITEMS[slot]: if q.id == Profile.data.wear.get(slot, "") and is_open(q): return q
	return ITEMS[slot][0]
static func outfit() -> Dictionary:
	var o := {}
	for s in SLOTS: o[s] = worn(s)
	return o
static func is_open(item: Dictionary) -> bool:
	if not item.has("needs"): return true
	var l := Library.find(item.needs); return l != null and Profile.run(l).done
static func wear(slot: String, id: String) -> void: Profile.data.wear[slot] = id; Profile.save()
