class_name UiKit
extends RefCounted
## Style commun à tous les écrans : couleurs, police, panneaux à coins coupés, boutons.
## La police est dérivée de celle du moteur : aucun fichier externe.

const INK := Color("#071424")
const PANEL := Color("#0d2038f2")
const LINE := Color("#2c5674")
const TEXT := Color("#eef6ff")
const DIM := Color("#9abbd1")
const GOLD := Color("#ffbd55")
const CYAN := Color("#42e5ff")
const MINT := Color("#63f3d2")
const RED := Color("#ff5a52")

static var _fonts: Dictionary = {}


## `kind` : "title" (gras, espacé), "strong" (gras) ou "body".
static func font(kind: String = "body") -> Font:
	if not _fonts.has(kind):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		if kind != "body":
			f.variation_embolden = 0.75 if kind == "title" else 0.5
		f.spacing_glyph = 4 if kind == "title" else 0
		_fonts[kind] = f
	return _fonts[kind]


static func box(color: Color, corner: int = 16, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_detail = 1
	s.corner_radius_top_left = corner
	s.corner_radius_bottom_right = corner
	s.corner_radius_top_right = 2
	s.corner_radius_bottom_left = 2
	if width > 0:
		s.border_color = border
		s.set_border_width_all(width)
	return s


static func panel() -> StyleBoxFlat:
	var s := box(PANEL, 26, LINE, 2)
	s.set_content_margin_all(24)
	return s


static func label(text: String, size: int, color: Color = TEXT, kind: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## `style` : "primary" (or), "secondary" (bleu nuit), "quiet" (transparent).
static func button(text: String, size: int, style: String = "secondary", height: float = 84.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = height
	dress(b, style, size)
	return b


static func dress(b: Button, style: String, size: int) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font("strong"))
	b.add_theme_font_size_override("font_size", size)
	var base: Color = {"primary": GOLD, "secondary": Color("#173553"), "quiet": Color("#0d203880")}[style]
	var ink: Color = INK if style == "primary" else TEXT
	var edge: Color = GOLD.lightened(0.35) if style == "primary" else LINE
	var tones: Dictionary = {"normal": base, "hover": base.lightened(0.08), "pressed": base.darkened(0.22),
		"hover_pressed": base.darkened(0.22), "disabled": Color("#12263c")}
	for state: String in tones:
		b.add_theme_stylebox_override(state, box(tones[state], 18, edge if state != "disabled" else Color("#1d3a54"), 2))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", Color("#7f98ad"))


## Bouton à bascule : or quand il est choisi.
static func toggle(text: String, size: int, height: float = 74.0) -> Button:
	var b := button(text, size, "secondary", height)
	b.toggle_mode = true
	for state: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, box(GOLD, 18, GOLD.lightened(0.35), 2))
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, INK)
	return b


## Médaille : hexagone plein (gagnée) ou creux.
static func draw_medal(canvas: CanvasItem, center: Vector2, radius: float, won: bool, color: Color = GOLD) -> void:
	var points := PackedVector2Array()
	for i: int in 7:
		points.append(center + Vector2.from_angle(TAU * i / 6.0 - PI * 0.5) * radius)
	canvas.draw_colored_polygon(points.slice(0, 6), color if won else Color("#0a1a2ccc"))
	canvas.draw_polyline(points, color.lightened(0.4) if won else Color("#54718a"), maxf(2.0, radius * 0.09), true)
	if won:
		var inner := PackedVector2Array()
		for i: int in 10:
			var r := radius * (0.52 if i % 2 == 0 else 0.22)
			inner.append(center + Vector2.from_angle(TAU * i / 10.0 - PI * 0.5) * r)
		canvas.draw_colored_polygon(inner, INK)
