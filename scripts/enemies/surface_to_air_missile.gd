class_name SurfaceToAirMissile
extends Threat
## Missile sol-air : un lanceur au sol signale l'attaque (feu clignotant) pendant
## `arming_delay`, puis le missile monte verticalement pendant `climb_duration`
## avant de poursuivre le joueur (poursuite arcade, virage borné).

enum Phase { WARNING, CLIMB, PURSUIT }

@export var body_color: Color = Color(0.95, 0.6, 0.1)
## Durée de la montée verticale après le lancement (s).
@export_range(0.0, 5.0, 0.05) var climb_duration: float = 0.6
## Fréquence de clignotement de l'alerte (Hz).
@export var warning_blink_hz: float = 5.0

var phase: Phase = Phase.WARNING
var launch_position: Vector3 = Vector3.ZERO

var _launcher: Node3D
var _warning_light: MeshInstance3D
var _trail: TrailEffect


func _ready() -> void:
	super._ready()
	var visual: Node3D = _make_visual_root()
	ThreatVisuals.build_missile(visual, body_color, 2.0)
	_trail = TrailEffect.new()
	_trail.start_size = 0.8
	_trail.segment_count = 14
	_trail.name = &"Trail"
	add_child(_trail)
	# Le lanceur reste fixe au sol pendant que le missile vole.
	_launcher = Node3D.new()
	_launcher.name = &"Launcher"
	_launcher.top_level = true
	add_child(_launcher)
	_warning_light = ThreatVisuals.build_launcher(_launcher)


func _on_activated() -> void:
	launch_position = global_position
	_launcher.global_position = Vector3(global_position.x, 0.0, global_position.z)
	phase = Phase.WARNING
	speed = 0.0
	heading = Vector3.UP
	velocity = Vector3.UP * 0.001  # orientation verticale sur la rampe
	_trail.clear()
	_trail.emitting = false
	_warning_light.visible = true


func _update_behaviour(delta: float) -> void:
	match phase:
		Phase.WARNING:
			speed = 0.0
			velocity = Vector3.UP * 0.001
			if age >= profile.arming_delay:
				phase = Phase.CLIMB
				speed = profile.initial_speed
				_trail.emitting = true
		Phase.CLIMB:
			velocity = Vector3.UP * speed
			if age >= profile.arming_delay + climb_duration:
				phase = Phase.PURSUIT
		Phase.PURSUIT:
			pursue(delta)


func _update_visual(_delta: float) -> void:
	if phase == Phase.WARNING:
		_warning_light.visible = fmod(age * warning_blink_hz, 1.0) < 0.5
	else:
		_warning_light.visible = false
