class_name Gear
## Everything the rider can wear. A new look is one line here; a new kind of thing is a slot here plus the line in Skier.wear() that puts it on.
## "needs" is optional: the key of the level you have to finish first, for example "main/shiawase".
## Styles may set anything that is in Ski.LOOK, and their outline with "form" (see Ski.FORM). Paints set the colours of Ski.LOOK. What is left out stays as it is there.

## slot -> what the screen calls it. "with": only there while this is worn. "swatch": the colour to show for it
const SLOTS := {
	"shape": {"name": "shape"}, "body": {"name": "color", "swatch": "color"},
	"ride": {"name": "ride"}, "skis": {"name": "style", "with": ["ride", "skis"]}, "board": {"name": "style", "with": ["ride", "board"]}, "paint": {"name": "paint", "swatch": "tint"},
}
const ITEMS := {
	"shape": [{"id": "bean", "name": "bean"}, {"id": "box", "name": "box"}, {"id": "ball", "name": "ball"}, {"id": "can", "name": "can"}, {"id": "cone", "name": "cone"}, {"id": "gem", "name": "gem"}, {"id": "star", "name": "star"}, {"id": "ring", "name": "ring"}, {"id": "snowman", "name": "snowman"}],
	"body": [
		{"id": "orange", "name": "orange", "color": Color(1.0, 0.33, 0.05)}, {"id": "yellow", "name": "yellow", "color": Color(1.0, 0.74, 0.08)}, {"id": "lime", "name": "lime", "color": Color(0.62, 0.90, 0.12)}, {"id": "green", "name": "green", "color": Color(0.08, 0.62, 0.30)},
		{"id": "teal", "name": "teal", "color": Color(0.04, 0.68, 0.66)}, {"id": "blue", "name": "blue", "color": Color(0.08, 0.34, 0.96)}, {"id": "purple", "name": "purple", "color": Color(0.46, 0.22, 0.94)}, {"id": "pink", "name": "pink", "color": Color(1.0, 0.36, 0.66)},
		{"id": "red", "name": "red", "color": Color(0.88, 0.05, 0.08)}, {"id": "white", "name": "white", "color": Color(0.90, 0.92, 0.95)}, {"id": "gray", "name": "gray", "color": Color(0.36, 0.40, 0.46)}, {"id": "black", "name": "black", "color": Color(0.055, 0.060, 0.075)},
	],
	"ride": [{"id": "skis", "name": "skis"}, {"id": "board", "name": "snowboard"}],
	"skis": [
		{"id": "standard", "name": "standard"},
		{"id": "race", "name": "race", "graphic": Ski.SPEARS, "form": {"tip": -1.34, "nose": -1.12, "heel": 1.03, "tail": 1.08, "wide": Vector3(0.106, 0.0715, 0.100), "round": Vector4(2.6, 0.50, 5.0, 0.34), "rise": Vector3(-0.98, 0.120, 2.2), "kick": Vector3(0.90, 0.014, 2.0), "camber": 0.015}},
		{"id": "powder", "name": "powder", "graphic": Ski.CONTOURS, "form": {"tip": -1.32, "nose": -0.94, "heel": 0.84, "tail": 1.06, "wide": Vector3(0.150, 0.114, 0.134), "round": Vector4(2.0, 0.56, 2.2, 0.52), "rise": Vector3(-0.52, 0.205, 2.1), "kick": Vector3(0.56, 0.080, 2.1), "camber": 0.005}},
		{"id": "freestyle", "name": "freestyle", "graphic": Ski.BLOCKS, "form": {"tip": -1.24, "nose": -0.98, "heel": 0.86, "tail": 1.10, "wide": Vector3(0.122, 0.090, 0.116), "round": Vector4(2.2, 0.54, 2.2, 0.54), "rise": Vector3(-0.74, 0.175, 2.3), "kick": Vector3(0.66, 0.150, 2.3), "camber": 0.010}},
		{"id": "classic", "name": "classic", "graphic": Ski.STRIPES, "wood": 1.0, "dust": 0.3, "form": {"tip": -1.42, "nose": -1.16, "heel": 1.05, "tail": 1.10, "wide": Vector3(0.098, 0.078, 0.088), "round": Vector4(1.5, 0.80, 4.0, 0.40), "rise": Vector3(-0.98, 0.215, 2.0), "kick": Vector3(0.95, 0.010, 2.0), "ridge": 0.010}},
	],
	"board": [
		{"id": "standard", "name": "standard", "cut": Vector2(-0.56, 0.52), "slant": 0.55, "form": _BOARD},
		{"id": "carve", "name": "carve", "graphic": Ski.SPEARS, "form": {"tip": -1.20, "nose": -0.98, "heel": 1.08, "tail": 1.13, "wide": Vector3(0.166, 0.126, 0.158), "round": Vector4(2.4, 0.52, 5.0, 0.34), "rise": Vector3(-0.85, 0.105, 2.2), "kick": Vector3(0.96, 0.018, 2.0), "ridge": 0.0}},
		{"id": "freestyle", "name": "freestyle", "graphic": Ski.BLOCKS, "form": {"tip": -1.02, "nose": -0.76, "heel": 0.76, "tail": 1.02, "wide": Vector3(0.200, 0.168, 0.200), "round": Vector4(2.1, 0.54, 2.1, 0.54), "rise": Vector3(-0.65, 0.135, 2.2), "kick": Vector3(0.65, 0.135, 2.2), "camber": 0.008, "ridge": 0.0}},
		{"id": "powder", "name": "powder", "graphic": Ski.SUN, "form": {"tip": -1.20, "nose": -0.78, "heel": 0.87, "tail": 0.98, "wide": Vector3(0.226, 0.172, 0.176), "round": Vector4(1.9, 0.60, 3.4, 0.42), "rise": Vector3(-0.50, 0.170, 2.0), "kick": Vector3(0.72, 0.030, 2.0), "camber": 0.004, "ridge": 0.0, "fork": 0.20}},
		{"id": "classic", "name": "classic", "graphic": Ski.STRIPES, "wood": 1.0, "dust": 0.3, "form": {"tip": -1.16, "nose": -0.81, "heel": 0.98, "tail": 1.07, "wide": Vector3(0.198, 0.160, 0.176), "round": Vector4(1.7, 0.66, 3.6, 0.42), "rise": Vector3(-0.65, 0.160, 2.0), "kick": Vector3(0.85, 0.040, 2.0), "ridge": 0.0}},
	],
	"paint": [      # without a tint it takes the color of the rider
		{"id": "matching", "name": "matching"},
		{"id": "signal", "name": "signal", "tint": Color(0.86, 0.04, 0.06), "deck": Color(0.86, 0.87, 0.89), "line": Color(0.03, 0.03, 0.04), "base": Color(0.86, 0.87, 0.89)},
		{"id": "sunset", "name": "sunset", "tint": Color(1.0, 0.36, 0.34), "deck": Color(0.17, 0.06, 0.27), "line": Color(1.0, 0.78, 0.40), "base": Color(0.17, 0.06, 0.27), "trim": Color(0.40, 0.30, 0.50)},
		{"id": "gold", "name": "gold", "tint": Color(0.86, 0.60, 0.20), "deck": Color(0.030, 0.030, 0.034), "line": Color(0.98, 0.88, 0.64), "trim": Color(0.34, 0.30, 0.24)},
		{"id": "acid", "name": "acid", "tint": Color(0.74, 0.96, 0.08), "deck": Color(0.040, 0.044, 0.050), "line": Color(0.95, 0.97, 0.90)},
		{"id": "forest", "name": "forest", "tint": Color(0.04, 0.32, 0.20), "deck": Color(0.84, 0.78, 0.64), "line": Color(0.78, 0.36, 0.14), "base": Color(0.84, 0.78, 0.64), "trim": Color(0.62, 0.56, 0.44)},
		{"id": "mint", "name": "mint", "tint": Color(0.36, 0.88, 0.70), "deck": Color(0.07, 0.11, 0.17), "line": Color(0.94, 0.97, 0.97), "base": Color(0.07, 0.11, 0.17)},
		{"id": "glacier", "name": "glacier", "tint": Color(0.04, 0.50, 0.80), "deck": Color(0.82, 0.87, 0.92), "line": Color(0.03, 0.09, 0.18), "base": Color(0.04, 0.12, 0.22)},
		{"id": "violet", "name": "violet", "tint": Color(0.44, 0.22, 0.96), "deck": Color(0.90, 0.90, 0.95), "line": Color(0.10, 0.05, 0.22), "base": Color(0.10, 0.05, 0.22)},
		{"id": "snow", "name": "snow", "tint": Color(0.92, 0.94, 0.97), "deck": Color(0.66, 0.70, 0.76), "line": Color(0.10, 0.12, 0.16), "base": Color(0.90, 0.92, 0.95), "trim": Color(0.74, 0.76, 0.80)},
		{"id": "carbon", "name": "carbon", "tint": Color(0.17, 0.18, 0.20), "deck": Color(0.026, 0.028, 0.032), "line": Color(0.72, 0.75, 0.80), "trim": Color(0.22, 0.23, 0.25)},
	],
}
const _BOARD := {"tip": -1.11, "nose": -0.83, "heel": 0.83, "tail": 1.05, "wide": Vector3(0.196, 0.160, 0.188), "round": Vector4(2.1, 0.54, 2.3, 0.52), "rise": Vector3(-0.70, 0.135, 2.2), "kick": Vector3(0.72, 0.085, 2.2), "camber": 0.009, "ridge": 0.0}

static func worn(slot: String) -> Dictionary:           ## what you have on. Falls back to the first item if yours is gone
	for q in ITEMS[slot]: if q.id == str(Profile.data.wear.get(slot, "")) and is_open(q): return q
	return ITEMS[slot][0]
static func shown(slot: String) -> bool: return not SLOTS[slot].has("with") or worn(SLOTS[slot].with[0]).id == SLOTS[slot].with[1]
static func outfit() -> Dictionary:                     ## slot -> item
	var o := {}
	for s in SLOTS: o[s] = worn(s)
	return o
static func swatch(slot: String, item: Dictionary) -> Color: return item.get(SLOTS[slot].swatch, worn("body").color)
static func is_open(item: Dictionary) -> bool:
	if not item.has("needs"): return true
	var l := Library.find(item.needs); return l != null and Profile.run(l).done
static func wear(slot: String, id: String) -> void: Profile.data.wear[slot] = id; Profile.save()
