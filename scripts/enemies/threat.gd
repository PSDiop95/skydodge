class_name Threat
extends Area3D
## Base commune des menaces poolées (missiles, drones).
## Cycle : activate() -> step() chaque frame -> impact ou expiration -> deactivate().
## La poursuite est arcade : virage borné (turn_rate) et perte de verrouillage
## définitive quand la cible sort du cône, ce qui rend chaque menace évitable.
## Les sous-classes surchargent `_on_activated`, `_update_behaviour` et `_update_visual`.

signal impacted(threat: Threat)
signal expired(threat: Threat)
## Détournée par un leurre (Phase 4).
signal decoyed(threat: Threat, flare: Flare)

## Les menaces qui finissent plus de cette distance derrière la cible sont retirées.
const BEHIND_CLEANUP_DISTANCE: float = 40.0
const MIN_ALTITUDE: float = -1.0

@export var profile: ThreatProfile
## Échelle du modèle visuel (exagération arcade pour la lisibilité à distance).
## N'affecte pas la zone d'impact, réglée par `profile.hit_radius`.
@export_range(0.5, 5.0, 0.1) var visual_scale: float = 2.0
## Marqueur de détection : point lumineux de taille CONSTANTE à l'écran
## (indépendant de la distance et du brouillard), masqué quand la menace est proche
## et donc lisible par son modèle. Permet de repérer la menace tôt sans agrandir le modèle.
@export var marker_color: Color = Color(1.0, 0.2, 0.15)
## Diamètre apparent du marqueur, en fraction de la hauteur d'écran (≈ 0,015 = 16 px en 1080p).
@export_range(0.002, 0.05, 0.001) var marker_screen_size: float = 0.015
## Distance à la cible en dessous de laquelle le marqueur est masqué.
@export_range(0.0, 200.0, 1.0) var marker_hide_distance: float = 45.0

## Cible poursuivie : le joueur, ou un leurre après détournement.
var target: Node3D
## Cible d'origine (joueur), conservée pendant un détournement. Sert au nettoyage,
## au marqueur et à la reprise de poursuite quand le leurre disparaît.
var primary_target: Node3D
## Leurre qui détourne actuellement la menace (null sinon).
var decoy: Flare
## Vrai si la menace a explosé sur un leurre (pour l'effet visuel de la scène).
var detonated_on_decoy: bool = false
var velocity: Vector3 = Vector3.ZERO
## Cap de poursuite (unitaire), distinct de `velocity` : un décalage visuel ou une
## oscillation ajoutés à la vitesse ne modifient jamais le cap.
var heading: Vector3 = Vector3.FORWARD
var speed: float = 0.0
var age: float = 0.0
var active: bool = false
var has_lock: bool = false

var _armed: bool = false
var _shape: CollisionShape3D
var _marker: MeshInstance3D
var _decoy_serial: int = 0
## Largages déjà évalués avec succès : un même largage ne détourne qu'une fois.
var _decoy_history: PackedInt64Array = PackedInt64Array()


func _ready() -> void:
	collision_layer = CollisionLayers.THREATS
	collision_mask = 0
	monitoring = false
	_shape = CollisionShape3D.new()
	_shape.name = &"CollisionShape3D"
	var sphere := SphereShape3D.new()
	sphere.radius = profile.hit_radius
	_shape.shape = sphere
	add_child(_shape)
	_marker = ThreatVisuals.build_marker(self, marker_color, marker_screen_size)
	_set_enabled(false)


## (Ré)initialise la menace depuis le pool.
func activate(start: Vector3, direction: Vector3, new_target: Node3D) -> void:
	global_position = start
	target = new_target
	primary_target = new_target
	decoy = null
	detonated_on_decoy = false
	_decoy_history.clear()
	speed = profile.initial_speed
	heading = direction.normalized()
	velocity = heading * speed
	age = 0.0
	has_lock = true
	_armed = true
	active = true
	_set_enabled(true)
	_on_activated()
	_orient()
	_update_marker()


## Rend la menace au pool (invisible, sans traitement, sans collision).
func deactivate() -> void:
	active = false
	_armed = false
	target = null
	primary_target = null
	decoy = null
	_set_enabled(false)


## Appelé par la cible touchée. Retourne les dégâts et désarme : un seul impact possible.
func consume_impact() -> float:
	if not _armed or not active:
		return 0.0
	_armed = false
	set_deferred(&"monitorable", false)
	impacted.emit(self)
	return profile.damage


## Tente un détournement par `flare`. Conditions : menace active, à guidage thermique,
## verrouillée, leurre dans SA portée et SON cône (ThreatProfile), largage jamais
## utilisé sur cette menace. Retourne true si la menace poursuit désormais le leurre.
func try_decoy(flare: Flare) -> bool:
	if not active or not profile.heat_seeking or not has_lock:
		return false
	if flare == null or not flare.active or _decoy_history.has(flare.serial):
		return false
	var to_flare: Vector3 = flare.global_position - global_position
	if to_flare.length() > profile.tracking_range 			or heading.angle_to(to_flare) > deg_to_rad(profile.lock_cone_degrees):
		return false
	_decoy_history.append(flare.serial)
	decoy = flare
	_decoy_serial = flare.serial
	target = flare
	decoyed.emit(self, flare)
	return true


func is_decoyed() -> bool:
	return decoy != null


func is_armed() -> bool:
	return _armed and active


func _process(delta: float) -> void:
	if active:
		step(delta)


## Avance la simulation de `delta` s. Appelée par `_process` et par les tests.
func step(delta: float) -> void:
	age += delta
	_update_decoy()
	speed = minf(speed + profile.acceleration * delta, profile.max_speed)
	_update_behaviour(delta)
	global_position += velocity * delta
	_orient()
	_update_marker()
	_update_visual(delta)
	if decoy and global_position.distance_to(decoy.global_position) <= decoy.profile.detonation_radius:
		detonated_on_decoy = true
		_armed = false
		expired.emit(self)
		return
	if _should_expire():
		_armed = false
		expired.emit(self)


## Vire vers la cible d'au plus turn_rate * delta ; perd le verrouillage hors cône/portée.
func pursue(delta: float) -> void:
	var dir: Vector3 = heading
	if has_lock and is_instance_valid(target):
		var to_target: Vector3 = target.global_position - global_position
		var dist: float = to_target.length()
		if dist > profile.tracking_range \
				or dir.angle_to(to_target) > deg_to_rad(profile.lock_cone_degrees):
			has_lock = false
		elif dist > 0.001:
			var desired: Vector3 = to_target / dist
			var angle: float = dir.angle_to(desired)
			var max_turn: float = deg_to_rad(profile.turn_rate_degrees) * delta
			if angle > 0.0001:
				var axis: Vector3 = dir.cross(desired)
				if axis.length_squared() < 0.000001:
					axis = Vector3.UP
				dir = dir.rotated(axis.normalized(), minf(angle, max_turn)).normalized()
	heading = dir
	velocity = dir * speed


## Leurre éteint (ou recyclé pour un autre largage) : retour vers la cible d'origine.
## Le verrouillage est réévalué normalement par `pursue` (portée, cône) : si le joueur
## est hors du cône, la menace perd définitivement le verrouillage, sinon elle reprend.
func _update_decoy() -> void:
	if decoy and (not decoy.active or decoy.serial != _decoy_serial):
		decoy = null
		target = primary_target


func is_marker_visible() -> bool:
	return _marker.visible


func _update_marker() -> void:
	_marker.visible = not is_instance_valid(primary_target) 		or global_position.distance_to(primary_target.global_position) > marker_hide_distance


func _should_expire() -> bool:
	if age >= profile.lifetime or global_position.y < MIN_ALTITUDE:
		return true
	if is_instance_valid(primary_target):
		# Axe d'avancement -Z : derrière la cible = z plus grand.
		return global_position.z > primary_target.global_position.z + BEHIND_CLEANUP_DISTANCE
	return false


func _orient() -> void:
	if velocity.length_squared() < 0.0001:
		return
	var fwd: Vector3 = velocity.normalized()
	var up: Vector3 = Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.99 else Vector3.BACK
	global_basis = Basis.looking_at(fwd, up)


## Crée le nœud racine du modèle visuel, mis à l'échelle `visual_scale`.
func _make_visual_root() -> Node3D:
	var visual := Node3D.new()
	visual.name = &"Visual"
	visual.scale = Vector3.ONE * visual_scale
	add_child(visual)
	return visual


func _set_enabled(enabled: bool) -> void:
	visible = enabled
	set_process(enabled)
	set_deferred(&"monitorable", enabled)
	if _shape:
		_shape.set_deferred(&"disabled", not enabled)


func _on_activated() -> void:
	pass


func _update_behaviour(delta: float) -> void:
	pursue(delta)


func _update_visual(_delta: float) -> void:
	pass
