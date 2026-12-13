class_name AircraftDamageFeedback
extends Node
## Réaction visuelle PROVISOIRE de l'avion aux dégâts, pilotée uniquement par les
## signaux d'AircraftHealth : clignotement à l'impact, fumée en état DAMAGED,
## modèle masqué en état DESTROYED (l'explosion est gérée par la scène).

@export var health_path: NodePath = ^"../Health"
@export var visual_path: NodePath = ^"../Visual"
@export var hit_blink_duration: float = 0.35
@export var hit_blink_hz: float = 16.0

var _health: AircraftHealth
var _visual: Node3D
var _smoke: TrailEffect
var _blink_left: float = 0.0


func _ready() -> void:
	_health = get_node(health_path) as AircraftHealth
	_visual = get_node(visual_path) as Node3D
	_smoke = TrailEffect.new()
	_smoke.name = &"DamageSmoke"
	# Fumée noire épaisse d'avion touché : s'élargit et dérive au vent.
	_smoke.color = Color(0.16, 0.15, 0.15, 0.75)
	_smoke.start_size = 0.35
	_smoke.end_size = 1.8
	_smoke.segment_count = 20
	_smoke.sample_interval = 0.04
	_smoke.jitter = 0.4
	_smoke.drift_with_wind = true
	_smoke.disable_fog = false
	_visual.add_child(_smoke)
	_smoke.emitting = false
	_health.damaged.connect(_on_damaged)
	_health.state_changed.connect(_on_state_changed)


func is_smoking() -> bool:
	return _smoke.emitting


func is_blinking() -> bool:
	return _blink_left > 0.0


func _process(delta: float) -> void:
	if _blink_left <= 0.0:
		return
	_blink_left -= delta
	if _blink_left <= 0.0 or _health.is_destroyed():
		_blink_left = 0.0
		_visual.visible = not _health.is_destroyed()
	else:
		_visual.visible = fmod(_blink_left * hit_blink_hz, 1.0) < 0.5


func _on_damaged(_amount: float, _resistance: float, _source: Node) -> void:
	_blink_left = hit_blink_duration


func _on_state_changed(_previous: AircraftHealth.State, current: AircraftHealth.State) -> void:
	_smoke.emitting = current == AircraftHealth.State.DAMAGED
	_visual.visible = current != AircraftHealth.State.DESTROYED
	if current == AircraftHealth.State.NORMAL:
		_blink_left = 0.0
