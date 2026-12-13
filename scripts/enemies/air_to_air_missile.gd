class_name AirToAirMissile
extends Threat
## Missile air-air : lancé en vol autour du joueur, acquiert la cible et la poursuit
## avec un virage borné. Perte de verrouillage définitive hors cône : une esquive
## latérale franche au dernier moment le fait passer à côté.

@export var body_color: Color = Color(0.85, 0.15, 0.12)

var _trail: TrailEffect


func _ready() -> void:
	super._ready()
	var visual: Node3D = _make_visual_root()
	ThreatVisuals.build_missile(visual, body_color)
	_trail = TrailEffect.new()
	# Fumée de propulseur : volutes qui s'élargissent, dérivent au vent, ~1,6 s de long.
	_trail.start_size = 0.5
	_trail.end_size = 3.2
	_trail.segment_count = 36
	_trail.sample_interval = 0.045
	_trail.jitter = 0.35
	_trail.drift_with_wind = true
	_trail.color = Color(0.94, 0.94, 0.93, 0.8)
	_trail.name = &"Trail"
	add_child(_trail)


func _on_activated() -> void:
	_trail.clear()
