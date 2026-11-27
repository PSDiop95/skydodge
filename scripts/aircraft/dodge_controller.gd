class_name DodgeController
extends Node
## Logique de l'esquive (sans visuel ni UI) : poussée rapide dans une direction
## choisie à l'activation, profil en sinus (départ et arrivée doux), puis cooldown.
## La poussée est une vitesse AJOUTÉE au pilotage : le joystick reste actif, les
## limites de vol s'appliquent (PlayerAircraft) et le boost ne la multiplie pas.
## Protection : uniquement pendant la fenêtre `invulnerability_duration` centrée.

signal started(direction: Vector2)
signal finished
signal ready_again
signal activation_refused

@export var profile: DodgeProfile

var active: bool = false
var elapsed: float = 0.0
var cooldown_left: float = 0.0
## Direction de la manœuvre (unitaire, Y+ = monter).
var direction: Vector2 = Vector2.RIGHT


func _ready() -> void:
	assert(profile != null, "DodgeController: profile requis")


func reset() -> void:
	active = false
	elapsed = 0.0
	cooldown_left = 0.0


func is_available() -> bool:
	return not active and cooldown_left <= 0.0


## Tente une esquive. `input` = entrée joystick, `bank` = roulis courant (rad,
## négatif en virage à droite) utilisé si le joystick est au neutre.
func try_dodge(input: Vector2, bank: float) -> bool:
	if not is_available():
		activation_refused.emit()
		return false
	direction = resolve_direction(input, bank)
	active = true
	elapsed = 0.0
	started.emit(direction)
	return true


func resolve_direction(input: Vector2, bank: float) -> Vector2:
	if input.length() >= profile.input_threshold:
		return input.normalized()
	# Roulis négatif = incliné à droite (convention PlayerAircraft). À plat : droite.
	return Vector2.LEFT if bank > 0.0 else Vector2.RIGHT


func step(delta: float) -> void:
	if active:
		elapsed += delta
		if elapsed >= profile.duration:
			var overshoot: float = elapsed - profile.duration
			active = false
			elapsed = profile.duration
			cooldown_left = maxf(profile.cooldown - overshoot, 0.0)
			finished.emit()
			if cooldown_left <= 0.0:
				ready_again.emit()
		return
	if cooldown_left > 0.0:
		cooldown_left -= delta
		if cooldown_left <= 0.0:
			cooldown_left = 0.0
			ready_again.emit()


## Vitesse ajoutée (X/Y) par la manœuvre, nulle hors manœuvre.
func thrust_velocity() -> Vector3:
	if not active:
		return Vector3.ZERO
	var s: float = profile.thrust_speed * sin(PI * elapsed / profile.duration)
	return Vector3(direction.x * s, direction.y * s, 0.0)


func is_invulnerable() -> bool:
	if not active:
		return false
	var half: float = minf(profile.invulnerability_duration, profile.duration) * 0.5
	return absf(elapsed - profile.duration * 0.5) <= half


## Roulis visuel additionnel (rad) : un tonneau complet dans le sens de la manœuvre.
func roll_angle() -> float:
	if not active or absf(direction.x) < 0.01:
		return 0.0
	return -signf(direction.x) * deg_to_rad(profile.roll_degrees) * (elapsed / profile.duration)


## Disponibilité pour l'UI : 0 pendant la manœuvre, remonte à 1 pendant le cooldown.
func availability() -> float:
	if active:
		return 0.0
	if profile.cooldown <= 0.0:
		return 1.0
	return 1.0 - cooldown_left / profile.cooldown
