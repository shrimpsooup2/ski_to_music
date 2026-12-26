class_name Ui
## The look of every screen: one typeface, white on dark, lowercase, no boxes. Change it here and it changes everywhere.

const INK := Color(0.035, 0.045, 0.065); const MARGIN := 56.0        ## background, margin around every screen
static var M := MARGIN                                                ## the margin in use, wider next to a notch (see Touch.fit)
static var _fonts := {}

static func font(weight := 400, tracking := 0) -> FontVariation:
	var k := weight * 100 + tracking
	if not _fonts.has(k):
		var v := FontVariation.new(); v.base_font = preload("res://assets/fonts/Outfit.ttf"); v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}; v.spacing_glyph = tracking; _fonts[k] = v
	return _fonts[k]
static func width(f: Font, s: String, px: int) -> float: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
## s, or as much of its start as fits in w with dots after it
static func fit(f: Font, s: String, px: int, w: float) -> String:
	if width(f, s, px) <= w: return s
	var n := s.length()
	while n > 0 and width(f, s.left(n) + "...", px) > w: n -= 1
	return s.left(n).strip_edges() + "..."
static func text(on: CanvasItem, f: Font, at: Vector2, s: String, px: int, a := 1.0, align := 0.0) -> void:   # align: 0 left, 0.5 centred, 1 right
	on.draw_string(f, Vector2(at.x - width(f, s, px) * align, at.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1, 1, 1, a))
static func shade(on: CanvasItem, r: Rect2, a0: float, a1: float, across := false) -> void:   # soft gradient so white type reads on snow without outlines
	var p := [r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]; var c := [a0, a1, a1, a0] if across else [a0, a0, a1, a1]
	on.draw_polygon(PackedVector2Array(p), PackedColorArray(c.map(func(v): return Color(INK, v))))
static func dot(on: CanvasItem, at: Vector2, piste: String, a := 1.0) -> void:
	var c: Color = Level.PISTES.get(piste, Color.WHITE); on.draw_circle(at, 6.0, Color(c, a), true, -1.0, true)
	if piste == "black": on.draw_circle(at, 6.0, Color(1, 1, 1, 0.75 * a), false, 1.5, true)
static func clock(seconds: float) -> String: return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

static func label(s: String, px: int, a := 1.0, weight := 400) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_override("font", font(weight, 0)); l.add_theme_font_size_override("font_size", px); l.add_theme_color_override("font_color", Color(1, 1, 1, a)); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l
static func space(h: float) -> Control: var c := Control.new(); c.custom_minimum_size.y = h; c.mouse_filter = Control.MOUSE_FILTER_IGNORE; return c
