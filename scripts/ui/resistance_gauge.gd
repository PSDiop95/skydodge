class_name ResistanceGauge
extends ProgressBar
## Jauge de résistance PROVISOIRE (le HUD définitif arrive avec l'interface).
## Lit uniquement les signaux d'AircraftHealth.

const COLORS: Dictionary = {
	AircraftHealth.State.NORMAL: Color(0.3, 0.85, 0.4),
	AircraftHealth.State.DAMAGED: Color(0.95, 0.6, 0.15),
	AircraftHealth.State.DESTROYED: Color(0.9, 0.15, 0.1),
}

var _fill := StyleBoxFlat.new()


func bind(health: AircraftHealth) -> void:
	max_value = health.profile.max_resistance
	show_percentage = false
	add_theme_stylebox_override(&"fill", _fill)
	health.damaged.connect(func(_a: float, r: float, _s: Node) -> void: value = r)
	health.state_changed.connect(func(_p: AircraftHealth.State, c: AircraftHealth.State) -> void:
		value = health.resistance
		_fill.bg_color = COLORS[c])
	value = health.resistance
	_fill.bg_color = COLORS[health.state]
