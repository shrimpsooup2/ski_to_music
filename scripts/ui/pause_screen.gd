class_name PauseScreen
extends Screen

func build() -> void:
	head("paused"); add(Item.make("resume", app.game.resume)); add(Item.make("start over", app.game.restart)); add(Item.make("settings", app.go.bind("settings"))); add(Item.make("back to the editor" if app.home == "editor" else "leave", app.leave))
func cancel() -> void: app.game.resume()
func paint() -> void: draw_rect(Rect2(Vector2(-20, 0), size + Vector2(40, 0)), Color(Ui.INK, 0.62))
