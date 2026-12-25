class_name GearScreen
extends Screen
## What the rider wears. Every slot in Gear shows up here by itself.

var rows := {}                        ## slot -> its line
func build() -> void:
	app.game.near = true; head("customize")
	for s: String in Gear.SLOTS:
		var i := Item.make(Gear.SLOTS[s].name, Callable(), 26, 310.0 if Touch.on else 400.0).with("", true); i.span = 130.0; rows[s] = i; add(i)
		i.turned.connect(func(way): var all := _all(s); _put(s, wrapi(all.find(Gear.worn(s)) + way, 0, all.size()))); i.picked.connect(func(k): _put(s, k)); i.focus_entered.connect(func(): app.game.near_ride = s not in ["shape", "body"])
	add(Item.make("back", app.back)); _show()
func _all(slot: String) -> Array: return Gear.ITEMS[slot].filter(Gear.is_open)      # locked things are not there
func _put(slot: String, k: int) -> void:
	var q: Dictionary = _all(slot)[k]; if q == Gear.worn(slot): return
	Gear.wear(slot, q.id); app.game.skier.wear(Gear.outfit()); app.game.skier.knock(Vector3(0.0, 5.0 if slot in ["shape", "ride"] else 2.5, 0.0)); _show(); app.tick()
func _show() -> void:
	for s in rows:
		var all := _all(s); var q := Gear.worn(s); var i: Item = rows[s]; i.visible = Gear.shown(s); i.turns = all.size() > 1; i.set_value(q.name)
		i.choices(PackedColorArray(all.map(func(o): return Gear.swatch(s, o) if Gear.SLOTS[s].has("swatch") else Color(1, 1, 1, 0.45))), all.find(q))
func _exit_tree() -> void: if is_instance_valid(app.game): app.game.near = false; app.game.near_ride = false
func paint() -> void: Ui.shade(self, Rect2(0, 0, size.x * 0.62, size.y), 0.68, 0.0, true)
