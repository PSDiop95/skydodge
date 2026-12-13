class_name PlayerAircraft
extends Node3D
## Avion du joueur en vol libre 3D à 360° (arcade).
## Le joystick (`input_vector`, -1..1) commande des vitesses de rotation :
## X = virage (cap), Y = montée/descente (assiette, Y+ = monter sauf `invert_vertical`).
## L'avion avance toujours selon son axe avant local (-Z) à sa vitesse de croisière.
## Le roulis est réel (le nœud entier s'incline) et suit le virage.
## L'entrée est fournie de l'extérieur : pilotage découplé de sa source (joystick, clavier, tests).

## Premier contact avec l'eau (et à chaque dégât répété tant que le contact dure).
signal water_contact(damage: float)

@export var profile: AircraftFlightProfile
@export var zone: FlightZone
## Commandes verticales inversées (haut = descendre). Préparé pour une option joueur.
@export var invert_vertical: bool = false
## Modèle visuel : reçoit uniquement le tonneau d'esquive (le roulis de virage est
## appliqué au nœud entier).
@export var visual_path: NodePath = ^"Visual"

var input_vector: Vector2 = Vector2.ZERO
var velocity: Vector3 = Vector3.ZERO
## Cap (rad, lacet autour de +Y). 0 = vers -Z monde.
var heading: float = 0.0
## Assiette de trajectoire (rad, + = montée).
var pitch: float = 0.0
## Roulis réel (rad, négatif = aile droite basse = virage à droite). Lu par la caméra.
var bank: float = 0.0
var speed: float = 0.0
var yaw_rate: float = 0.0
var pitch_rate: float = 0.0
var touching_water: bool = false

## Systèmes de survie optionnels (enfants `Boost` / `Dodge`), avancés dans `step()`
## avant le déplacement : aucun décalage d'une frame, ordre déterministe pour les tests.
var boost: BoostController
var dodge: DodgeController
var health: AircraftHealth

## Décalage de rotation purement visuel du modèle (secousses de vent, WindBuffet).
## N'affecte ni la trajectoire ni les collisions.
var visual_offset: Vector3 = Vector3.ZERO

var _visual: Node3D
var _water_cooldown: float = 0.0


func _ready() -> void:
	assert(profile != null and zone != null, "PlayerAircraft: profile et zone requis")
	_visual = get_node_or_null(visual_path) as Node3D
	boost = get_node_or_null(^"Boost") as BoostController
	dodge = get_node_or_null(^"Dodge") as DodgeController
	health = get_node_or_null(^"Health") as AircraftHealth
	reset_orientation(position, 0.0)


func _process(delta: float) -> void:
	step(delta)


## Place l'avion à plat, cap `new_heading`, vitesses de rotation nulles.
func reset_orientation(new_position: Vector3, new_heading: float) -> void:
	position = new_position
	heading = new_heading
	pitch = 0.0
	bank = 0.0
	yaw_rate = 0.0
	pitch_rate = 0.0
	speed = profile.forward_speed
	velocity = forward() * speed
	touching_water = false
	_water_cooldown = 0.0
	_apply_orientation()


## Avance la simulation de `delta` secondes. Appelée par `_process` et par les tests.
func step(delta: float) -> void:
	var forward_mult: float = 1.0
	var agility: float = 1.0
	if boost:
		boost.step(delta)
		forward_mult = boost.forward_multiplier()
		agility = boost.move_multiplier()
	if dodge:
		dodge.step(delta)
	var input: Vector2 = _steered_input(input_vector.limit_length(1.0))
	_update_rotation(input, agility, delta)
	speed = profile.forward_speed * forward_mult
	velocity = forward() * speed
	# Poussée d'esquive ajoutée APRÈS le boost : jamais multipliée par lui.
	position += (velocity + dodge_velocity()) * delta
	_apply_vertical_limits(delta)
	_apply_orientation()


## Entrée joueur + corrections progressives de la zone (virage de retour, plafond).
func _steered_input(input: Vector2) -> Vector2:
	if invert_vertical:
		input.y = -input.y
	var w: float = zone.steer_weight(position)
	if w > 0.0:
		input.x = lerpf(input.x, zone.steer_input(position, heading), w)
	var c: float = zone.ceiling_weight(position)
	if c > 0.0:
		input.y = lerpf(input.y, -1.0, c)
	return input


func _update_rotation(input: Vector2, agility: float, delta: float) -> void:
	var k: float = 1.0 - exp(-profile.rate_responsiveness * delta)
	# Virage à droite (X+) = cap décroissant (rotation horaire vue de dessus).
	yaw_rate = lerpf(yaw_rate, -input.x * deg_to_rad(profile.turn_rate_degrees) * agility, k)
	pitch_rate = lerpf(pitch_rate, input.y * deg_to_rad(profile.pitch_rate_degrees) * agility, k)
	heading = wrapf(heading + yaw_rate * delta, -PI, PI)
	var max_climb: float = deg_to_rad(profile.max_climb_degrees)
	pitch = clampf(pitch + pitch_rate * delta, -max_climb, max_climb)
	if absf(input.y) < profile.input_deadzone:
		# Retour progressif à l'horizontale, seulement sans commande verticale.
		pitch = move_toward(pitch, 0.0, deg_to_rad(profile.level_rate_degrees) * delta)
	var kb: float = 1.0 - exp(-profile.bank_responsiveness * delta)
	var bank_target: float = -input.x * deg_to_rad(profile.max_bank_degrees)
	bank = lerpf(bank, bank_target, kb)


## Eau (dégâts, jamais traversée) et plafond (infranchissable).
func _apply_vertical_limits(delta: float) -> void:
	if position.y >= zone.ceiling:
		position.y = zone.ceiling
		pitch = minf(pitch, 0.0)
		pitch_rate = minf(pitch_rate, 0.0)
	var floor_y: float = zone.min_altitude()
	_water_cooldown = maxf(_water_cooldown - delta, 0.0)
	if position.y <= floor_y:
		position.y = floor_y
		# L'avion glisse à la surface : aucune remontée imposée, l'assiette reste au joueur.
		pitch = maxf(pitch, 0.0)
		pitch_rate = maxf(pitch_rate, 0.0)
		# Cooldown seul : un rebond (sortie d'une frame puis retour) ne relance pas les dégâts.
		if _water_cooldown <= 0.0:
			_water_cooldown = zone.water_damage_interval
			if health:
				health.apply_damage(zone.water_damage, self)
			water_contact.emit(zone.water_damage)
		touching_water = true
	else:
		touching_water = false


func _apply_orientation() -> void:
	basis = Basis.from_euler(Vector3(pitch, heading, bank))
	if _visual:
		_visual.rotation = Vector3(0.0, 0.0, dodge.roll_angle() if dodge else 0.0) + visual_offset


## Axe avant local en coordonnées monde.
func forward() -> Vector3:
	return Basis.from_euler(Vector3(pitch, heading, 0.0)) * Vector3.FORWARD


## Repère de trajectoire (cap + assiette, SANS roulis) : axes de l'esquive et de la caméra.
func flight_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, heading, 0.0))


## Poussée d'esquive en coordonnées monde, selon les axes droite/haut de la trajectoire.
func dodge_velocity() -> Vector3:
	return flight_basis() * dodge.thrust_velocity() if dodge else Vector3.ZERO


func is_boosting() -> bool:
	return boost != null and boost.active
