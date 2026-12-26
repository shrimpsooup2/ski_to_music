class_name Screen
extends Control
## One page of the menus. Make a new one by extending this, filling in build(), and naming it in App.SCREENS.
## A page is built fresh each time it is shown; what it wants to remember goes into `args`, which stays with it while you are elsewhere.

var app: App; var args := {}; var t := 0.0
var col := VBoxContainer.new()        ## most pages are one column in the bottom left corner

func build() -> void: pass            ## override: put the page together
func paint() -> void: pass            ## override: shading and loose text, behind the controls
func cancel() -> void: app.back()     ## override: what esc does
func working() -> bool: return false  ## override: true while building the page again would lose what it is doing

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; modulate.a = 0.0
	col.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); col.grow_vertical = GROW_DIRECTION_BEGIN; col.offset_left = Ui.M; col.offset_bottom = -minf(Ui.M, Ui.MARGIN) + 10.0; col.add_theme_constant_override("separation", 0); add_child(col)
	build(); _fingers(); _pick.call_deferred()
func add(i: Control) -> Control: col.add_child(i); return i
func head(s: String, px := 64, gap := 18.0) -> void: var l := Ui.label(s, px); col.add_child(l); col.add_child(Ui.space(gap))
func _fingers() -> void:              # lines are taller for fingers (see Item), but the column has to fit
	if not Touch.on: return
	var all := col.get_children().filter(func(i): return i is Item and i.visible and i.focus_mode != FOCUS_NONE); var h := 0.0
	if all.is_empty(): return
	for i in all: h += i.custom_minimum_size.y
	var most := (get_viewport_rect().size.y + col.offset_bottom - 14.0 - (col.get_combined_minimum_size().y - h)) / all.size()
	for i in col.get_children(): if i is Item and i.focus_mode != FOCUS_NONE: i.custom_minimum_size.y = minf(i.custom_minimum_size.y, maxf(most, 34.0))
func items() -> Array: return find_children("*", "Item", true, false).filter(func(i): return i.focus_mode != FOCUS_NONE)
func _pick() -> void:                 # back on the line you left from
	if not is_inside_tree(): return
	var all := items(); if all.is_empty(): return
	var n := clampi(args.get("line", 0), 0, all.size() - 1); while n < all.size() - 1 and not all[n].visible: n += 1
	all[n].grab_focus()
	for k in all.size(): all[k].focus_entered.connect(func(): args.line = k; app.tick())
func _process(dt: float) -> void:
	t += dt; var e := 1.0 - pow(1.0 - minf(1.0, t / 0.22), 3.0); modulate.a = e; position.x = -14.0 * (1.0 - e); queue_redraw()
func _draw() -> void: paint()
