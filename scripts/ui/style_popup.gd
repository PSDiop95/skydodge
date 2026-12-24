class_name StylePopup
extends Control
## Annonce des prises de risque : nom, points et multiplicateur, au-dessus de l'avion.

const NAMES: Dictionary = {
	StyleMeter.Kind.NEAR_MISS: "FRÔLÉ", StyleMeter.Kind.DODGE: "ESQUIVE PARFAITE",
	StyleMeter.Kind.DECOY: "LEURRÉ", StyleMeter.Kind.SIGNAL: "SIGNAL", StyleMeter.Kind.LOW_PASS: "RASE-MER",
}
const DURATION := 1.3

var meter: StyleMeter
var _title := ""
var _combo := 1
var _age := DURATION


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -400.0
	offset_right = 400.0
	offset_top = 344.0
	offset_bottom = 474.0


func show_style(kind: StyleMeter.Kind, points: int, combo: int) -> void:
	_title = "%s  +%d" % [NAMES[kind], points]
	_combo = combo
	_age = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _age < DURATION or (meter and meter.left > 0.0):
		_age += delta
		queue_redraw()


func _draw() -> void:
	if meter == null or (_age >= DURATION and meter.left <= 0.0):
		return
	var font := UiKit.font("title")
	if _age < DURATION:
		var pop := 1.0 + 0.45 * maxf(0.0, 1.0 - _age / 0.14)
		var alpha := clampf((DURATION - _age) / 0.35, 0.0, 1.0)
		var tint := UiKit.CYAN.lerp(UiKit.GOLD, (_combo - 1) / 4.0)
		draw_set_transform(Vector2(size.x * 0.5, 44), 0.0, Vector2.ONE * pop)
		draw_string_outline(font, Vector2(-400, 0), _title, HORIZONTAL_ALIGNMENT_CENTER, 800, 42, 12, Color(0, 0.03, 0.08, 0.8 * alpha))
		draw_string(font, Vector2(-400, 0), _title, HORIZONTAL_ALIGNMENT_CENTER, 800, 42, Color(tint, alpha))
		draw_set_transform(Vector2.ZERO)
	if meter.combo > 1 and meter.left > 0.0:
		var share := meter.left / meter.profile.combo_window
		var label := "COMBO ×%d" % meter.combo
		draw_string_outline(font, Vector2(0, 92), label, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, 10, Color(0, 0.03, 0.08, 0.8))
		draw_string(font, Vector2(0, 92), label, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, UiKit.GOLD)
		draw_rect(Rect2(size.x * 0.5 - 110, 104, 220, 6), Color("#0a2238cc"))
		draw_rect(Rect2(size.x * 0.5 - 110, 104, 220 * share, 6), UiKit.GOLD)
