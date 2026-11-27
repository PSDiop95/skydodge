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
	_trail.start_size = 0.8
	_trail.segment_count = 20
	_trail.sample_interval = 0.05
	_trail.color = Color(1.0, 0.97, 0.9, 0.9)
	_trail.name = &"Trail"
	add_child(_trail)


func _on_activated() -> void:
	_trail.clear()
