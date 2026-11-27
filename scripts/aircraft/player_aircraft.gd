class_name PlayerAircraft
extends Node3D
## Avion du joueur : avancement automatique constant + déplacement arcade X/Y borné.
## L'entrée est fournie de l'extérieur (`input_vector`, -1..1, Y+ = monter),
## ce qui découple le pilotage de sa source (joystick, clavier, tests).

signal bounds_hit(axis: StringName)

@export var profile: AircraftFlightProfile
@export var bounds: FlightBounds
## Nœud qui reçoit l'inclinaison visuelle (le modèle), séparé du déplacement.
@export var visual_path: NodePath = ^"Visual"

var input_vector: Vector2 = Vector2.ZERO
var velocity: Vector3 = Vector3.ZERO
## Roulis visuel courant en radians (lu par la caméra).
var bank: float = 0.0
var pitch: float = 0.0

## Systèmes de survie optionnels (enfants `Boost` / `Dodge`), avancés dans `step()`
## avant le déplacement : aucun décalage d'une frame, ordre déterministe pour les tests.
var boost: BoostController
var dodge: DodgeController

var _visual: Node3D
var _yaw: float = 0.0


func _ready() -> void:
	assert(profile != null and bounds != null, "PlayerAircraft: profile et bounds requis")
	_visual = get_node_or_null(visual_path) as Node3D
	boost = get_node_or_null(^"Boost") as BoostController
	dodge = get_node_or_null(^"Dodge") as DodgeController
	position = bounds.clamp_position(position)


func _process(delta: float) -> void:
	step(delta)


## Avance la simulation de `delta` secondes. Appelée par `_process` et par les tests.
func step(delta: float) -> void:
	var forward_mult: float = 1.0
	var move_mult: float = 1.0
	if boost:
		boost.step(delta)
		forward_mult = boost.forward_multiplier()
		move_mult = boost.move_multiplier()
	if dodge:
		dodge.step(delta)
	var input: Vector2 = input_vector.limit_length(1.0)
	var k: float = 1.0 - exp(-profile.responsiveness * delta)
	velocity.x = lerpf(velocity.x, input.x * profile.lateral_speed * move_mult, k)
	velocity.y = lerpf(velocity.y, input.y * profile.vertical_speed * move_mult, k)
	velocity.z = -profile.forward_speed * forward_mult
	# Poussée d'esquive ajoutée APRÈS le boost : jamais multipliée par lui.
	position += (velocity + dodge_velocity()) * delta
	_apply_bounds()
	_update_tilt(delta)


func _apply_bounds() -> void:
	var clamped: Vector3 = bounds.clamp_position(position)
	if clamped.x != position.x:
		velocity.x = 0.0
		bounds_hit.emit(&"x")
	if clamped.y != position.y:
		velocity.y = 0.0
		bounds_hit.emit(&"y")
	position = clamped


func _update_tilt(delta: float) -> void:
	# Basée sur la vitesse réelle : bloqué contre une limite, l'avion revient à plat.
	var lateral_ratio: float = clampf(velocity.x / profile.lateral_speed, -1.0, 1.0)
	var vertical_ratio: float = clampf(velocity.y / profile.vertical_speed, -1.0, 1.0)
	var k: float = 1.0 - exp(-profile.tilt_responsiveness * delta)
	bank = lerpf(bank, -lateral_ratio * deg_to_rad(profile.max_bank_degrees), k)
	pitch = lerpf(pitch, vertical_ratio * deg_to_rad(profile.max_pitch_degrees), k)
	_yaw = lerpf(_yaw, -lateral_ratio * deg_to_rad(profile.max_yaw_degrees), k)
	if _visual:
		_visual.rotation = Vector3(pitch, _yaw, bank + (dodge.roll_angle() if dodge else 0.0))


func dodge_velocity() -> Vector3:
	return dodge.thrust_velocity() if dodge else Vector3.ZERO


func is_boosting() -> bool:
	return boost != null and boost.active
