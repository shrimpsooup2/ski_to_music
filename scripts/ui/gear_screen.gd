class_name GearScreen
extends Screen
## What the rider wears. Every slot in Gear shows up here by itself.

func build() -> void:
	app.game.near = true; head("customize")
	for s: String in Gear.SLOTS:
		var i := Item.make(Gear.SLOTS[s], Callable(), 26, 400.0).with(Gear.worn(s).name, Gear.ITEMS[s].size() > 1); i.turned.connect(_next.bind(s, i)); add(i)
	add(Item.make("back", app.back))
func _next(way: int, slot: String, i: Item) -> void:      # locked things are skipped
	var all: Array = Gear.ITEMS[slot].filter(Gear.is_open); var q: Dictionary = all[wrapi(all.find(Gear.worn(slot)) + way, 0, all.size())]
	Gear.wear(slot, q.id); app.game.skier.wear(Gear.outfit()); i.set_value(q.name); app.tick()
func _exit_tree() -> void: if is_instance_valid(app.game): app.game.near = false
func paint() -> void: Ui.shade(self, Rect2(0, 0, size.x * 0.55, size.y), 0.62, 0.0, true)
