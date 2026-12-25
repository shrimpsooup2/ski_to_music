class_name SettingsScreen
extends Screen

const KEYS := [["a  d", "turn"], ["shift + a  d", "turn harder"], ["space", "jump"], ["w  a  s  d", "steer in the air"], ["shift + w  s  a  d", "dive, float, drop to a side"], ["space + s", "double jump"], ["space + w  a  d", "slam, slam to a side"], ["r", "start over"], ["m", "mute"]]
const THUMBS := [["left thumb", "drag to turn"], ["further out", "turn harder"], ["right thumb", "tap to jump"], ["swipe up", "jump again in the air"], ["swipe down", "slam"], ["swipe sideways", "slam to a side"], ["hold", "float"]]
func build() -> void:
	head("settings")
	_level("music", "music"); _level("effects", "effects"); _switch("soft", "soft flashes"); if not OS.has_feature("web"): _switch("full", "full screen")
	add(Item.make("back", app.back))
func _level(k: String, name_: String) -> void:
	var i: Item = add(Item.make(name_, Callable(), 26, 400.0).with(_pc(k), true)); i.turned.connect(func(way): _put(k, clampf(snappedf(Profile.setting(k) + way * 0.1, 0.1), 0.0, 1.0)); i.set_value(_pc(k)))
func _switch(k: String, name_: String) -> void:
	var i: Item = add(Item.make(name_, Callable(), 26, 400.0).with(_on(k), true)); i.turned.connect(func(_way): _put(k, not Profile.setting(k)); i.set_value(_on(k)))
func _pc(k: String) -> String: return "%d%%" % roundi(Profile.setting(k) * 100.0)
func _on(k: String) -> String: return "on" if Profile.setting(k) else "off"
func _put(k: String, v: Variant) -> void: Profile.set_setting(k, v); app.settle(); app.tick()
func paint() -> void:
	draw_rect(Rect2(Vector2(-20, 0), size + Vector2(40, 0)), Color(Ui.INK, 0.78)); var x := size.x - Ui.M; var y := size.y - Ui.M - (KEYS.size() - 1) * 34.0
	if Touch.on: _table(THUMBS, x, Ui.M + 84.0 if size.x < size.y else size.y - Ui.M - (THUMBS.size() - 1) * 34.0, 300.0); return
	_table(KEYS, x, y, 420.0)
func _table(what: Array, x: float, y: float, w: float) -> void:
	for i in what.size(): var yy := y + i * 34.0; draw_rect(Rect2(x - w, yy - 23, w, 1), Color(1, 1, 1, 0.14)); Ui.text(self, Ui.font(500), Vector2(x - w, yy), what[i][0], 17, 0.95); Ui.text(self, Ui.font(), Vector2(x, yy), what[i][1], 17, 0.65, 1.0)
