class_name ResultScreen
extends Screen

func build() -> void:
	var r := app.game.result; head("run complete", 64, 14.0)
	var facts := [["attempts", str(r.tries)], ["on beat", "%d%%" % int(r.on_beat * 100.0)]]
	if r.flat: facts.append(["snowmen harmed", str(r.flat)])
	if r.gates.y: facts.append(["gates", "%d of %d" % [r.gates.x, r.gates.y]])
	for q in facts: var i := Item.make(q[0], Callable(), 19, 340.0).with(q[1]); i.focus_mode = Control.FOCUS_NONE; i.mouse_filter = Control.MOUSE_FILTER_IGNORE; add(i)
	add(Ui.space(20.0)); var next := Library.after(app.game.level)
	if next and app.home == "levels": add(Item.make("next level", app.ride.bind(next)))
	add(Item.make("ride again", app.game.restart)); add(Item.make("back to the editor" if app.home == "editor" else "levels", app.leave))
func cancel() -> void: app.leave()
func paint() -> void: Ui.shade(self, Rect2(0, 0, size.x * 0.62, size.y), 0.72, 0.0, true)
