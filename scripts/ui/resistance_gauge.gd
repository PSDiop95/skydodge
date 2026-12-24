class_name ResistanceGauge
extends ProgressBar
## Jauge de résistance du HUD : fond sombre arrondi, remplissage coloré selon l'état.
## Lit uniquement les signaux d'AircraftHealth.

const COLORS: Dictionary = {
	AircraftHealth.State.NORMAL: Color(0.3, 0.85, 0.4),
	AircraftHealth.State.DAMAGED: Color(0.95, 0.6, 0.15),
	AircraftHealth.State.DESTROYED: Color(0.9, 0.15, 0.1),
}

const CORNER: int = 14
const BACK_COLOR := Color(0.04, 0.08, 0.14, 0.72)

var _fill := StyleBoxFlat.new()
var _back := StyleBoxFlat.new()


func bind(health: AircraftHealth) -> void:
	show_percentage = false
	for style: StyleBoxFlat in [_fill, _back]:
		style.corner_detail = 1
		style.corner_radius_top_left = CORNER
		style.corner_radius_bottom_right = CORNER
	_back.bg_color = BACK_COLOR
	_back.set_border_width_all(2)
	_back.border_color = Color(1, 1, 1, 0.35)
	add_theme_stylebox_override(&"fill", _fill)
	add_theme_stylebox_override(&"background", _back)
	health.damaged.connect(func(_a: float, r: float, _s: Node) -> void: value = r)
	health.state_changed.connect(func(_p: AircraftHealth.State, c: AircraftHealth.State) -> void:
		value = health.resistance
		_fill.bg_color = COLORS[c])
	refresh(health)


## Relit la résistance maximale : elle dépend de l'avion et de son blindage.
func refresh(health: AircraftHealth) -> void:
	max_value = health.profile.max_resistance
	value = health.resistance
	_fill.bg_color = COLORS[health.state]
