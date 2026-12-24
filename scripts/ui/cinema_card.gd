class_name CinemaCard
extends Control
## Bandes de cinéma et titre de mission pendant le plan d'ouverture et le plan final.
## N'arrête jamais le jeu et ne reçoit aucun toucher.

const BAR := 0.105

var _title := ""
var _subtitle := ""
var _tint := UiKit.GOLD
var _left := 0.0
var _duration := 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func play(title: String, subtitle: String, seconds: float, tint: Color = UiKit.GOLD) -> void:
	_title = title
	_subtitle = subtitle
	_tint = tint
	_duration = seconds
	_left = seconds
	show()


func stop() -> void:
	_left = 0.0
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_left -= delta
	if _left <= 0.0:
		hide()
	queue_redraw()


func _draw() -> void:
	var age := _duration - _left
	var ease_in := smoothstep(0.0, 0.3, age) * smoothstep(0.0, 0.45, _left)
	var h := size.y * BAR * ease_in
	draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
	draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	var x := 120.0 - 60.0 * (1.0 - smoothstep(0.1, 0.7, age))
	var y := size.y * 0.66
	draw_rect(Rect2(x, y - 92, 10, 152), Color(_tint, ease_in))
	var font := UiKit.font("title")
	draw_string_outline(font, Vector2(x + 38, y), _title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 200, 104, 16, Color(0, 0.02, 0.06, 0.7 * ease_in))
	draw_string(font, Vector2(x + 38, y), _title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 200, 104, Color(1, 1, 1, ease_in))
	draw_string_outline(UiKit.font("strong"), Vector2(x + 42, y + 56), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 10, Color(0, 0.02, 0.06, 0.7 * ease_in))
	draw_string(UiKit.font("strong"), Vector2(x + 42, y + 56), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(_tint, ease_in))
