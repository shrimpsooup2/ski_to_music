class_name TitleScreen
extends Screen

func build() -> void:
	var short := Touch.on and not OS.has_feature("web") and get_viewport_rect().size.y < 560.0      # off the web there are two more lines, under fingers they need the room of a big name
	head("ski to music", 52 if short else 84, 8.0 if short else 14.0)
	add(Item.make("play", play))
	if not OS.has_feature("web"): add(Item.make("make a map", app.go.bind("make")))      # needs your files, so not in a browser
	add(Item.make("customize", app.go.bind("gear")))
	add(Item.make("editor", app.go.bind("editor")))
	add(Item.make("online", app.go.bind("levels", {"tab": Level.ONLINE})))
	add(Item.make("settings", app.go.bind("settings")))
	if not OS.has_feature("web"): add(Item.make("quit", app.quit))
func play() -> void:                       ## the very first time straight into the first level, after that you choose
	app.go("levels", {"tab": Level.MAIN})
	if Profile.data.runs.is_empty(): app.ride(Library.list(Level.MAIN)[0])
func cancel() -> void: pass
func paint() -> void:
	Ui.shade(self, Rect2(0, size.y * 0.30, size.x, size.y * 0.70), 0.0, 0.66); Ui.shade(self, Rect2(0, 0, size.x * 0.5, size.y), 0.42, 0.0, true)
	if app.game: var l := app.game.level; Ui.text(self, Ui.font(), Vector2(size.x - Ui.M, size.y - Ui.M), "  ".join([l.about("artist"), l.title()]), 15, 0.7, 1.0)
