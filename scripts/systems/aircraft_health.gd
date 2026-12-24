class_name AircraftHealth
extends Node
## Point d'entrée UNIQUE des dégâts de l'avion joueur.
## Reçoit les impacts de la hurtbox, applique les dégâts et gère les états
## NORMAL -> DAMAGED -> DESTROYED. Aucun dégât n'est appliqué après destruction.

enum State { NORMAL, DAMAGED, DESTROYED }

signal damaged(amount: float, resistance: float, source: Node)
signal state_changed(previous: State, current: State)
signal destroyed
## Une menace a touché la hurtbox pendant la fenêtre de protection de l'esquive.
signal impact_avoided(source: Node)

@export var profile: ResistanceProfile
## Area3D qui détecte les menaces (couche PLAYER_HURTBOX).
@export var hurtbox_path: NodePath = ^"../Hurtbox"
## Esquive optionnelle : pendant SA fenêtre d'invulnérabilité (bornée par son profil),
## les menaces qui entrent dans la hurtbox passent sans être consommées.
@export var dodge_path: NodePath = ^"../Dodge"

var resistance: float = 0.0
var state: State = State.NORMAL
## Partie gagnée ou échue : plus aucun dégât pendant la scène de fin.
var sealed := false

var _hurtbox: Area3D
var _dodge: DodgeController
## Menaces entrées dans la hurtbox pendant la protection et pas encore ressorties.
var _shielded: Array[Threat] = []


func _ready() -> void:
	assert(profile != null, "AircraftHealth: profile requis")
	reset()
	_hurtbox = get_node_or_null(hurtbox_path) as Area3D
	_dodge = get_node_or_null(dodge_path) as DodgeController
	if _hurtbox:
		_hurtbox.collision_layer = CollisionLayers.PLAYER_HURTBOX
		_hurtbox.collision_mask = CollisionLayers.THREATS
		_hurtbox.area_entered.connect(_on_hurtbox_area_entered)


## Remet l'avion à pleine résistance (début de partie, réapparition de test).
func reset() -> void:
	resistance = profile.max_resistance
	sealed = false
	# Menaces protégées d'une partie précédente (pool réutilisé) : oubliées.
	_shielded.clear()
	_set_state(State.NORMAL)
	if _hurtbox:
		_hurtbox.set_deferred(&"monitoring", true)


func is_destroyed() -> bool:
	return state == State.DESTROYED


## À la fermeture de la fenêtre de protection, les menaces encore dans la hurtbox
## (entrées pendant la fenêtre, donc non consommées) frappent normalement :
## la protection ne dure jamais plus que la fenêtre configurée.
## Le chevauchement est vérifié géométriquement : ni get_overlapping_areas() ni
## area_exited ne sont fiables à cet instant (sorties fantômes constatées, test instable).
func _physics_process(_delta: float) -> void:
	if _shielded.is_empty() or is_protected():
		return
	var pending: Array[Threat] = _shielded.duplicate()
	_shielded.clear()
	for threat: Threat in pending:
		if is_instance_valid(threat) and threat.is_armed() and _overlaps(threat):
			_on_hurtbox_area_entered(threat)


## Sphère d'impact de la menace contre la boîte de la hurtbox (repère local).
func _overlaps(threat: Threat) -> bool:
	if _hurtbox == null:
		return false
	var shape_node := _hurtbox.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	var box := shape_node.shape as BoxShape3D if shape_node else null
	if box == null:
		return false
	var local: Vector3 = shape_node.global_transform.affine_inverse() * threat.global_position
	var half: Vector3 = box.size * 0.5
	var closest := Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y),
		clampf(local.z, -half.z, half.z))
	return local.distance_to(closest) <= threat.profile.hit_radius


func is_protected() -> bool:
	return _dodge != null and _dodge.is_invulnerable()


func ratio() -> float:
	return resistance / profile.max_resistance


## Applique des dégâts. Retourne les dégâts réellement appliqués (0 si détruit).
func apply_damage(amount: float, source: Node = null) -> float:
	if state == State.DESTROYED or sealed or amount <= 0.0:
		return 0.0
	var applied: float = minf(amount, resistance)
	resistance -= applied
	damaged.emit(applied, resistance, source)
	if resistance <= 0.0:
		resistance = 0.0
		_set_state(State.DESTROYED)
		if _hurtbox:
			_hurtbox.set_deferred(&"monitoring", false)
		destroyed.emit()
	elif ratio() <= profile.damaged_ratio:
		_set_state(State.DAMAGED)
	return applied


func _on_hurtbox_area_entered(area: Area3D) -> void:
	var threat := area as Threat
	if threat == null:
		return
	if is_protected():
		# Non consommée : la menace traverse et reste armée.
		if not _shielded.has(threat):
			_shielded.append(threat)
			impact_avoided.emit(threat)
		return
	# consume_impact() désarme la menace : un seul impact par menace.
	var amount: float = threat.consume_impact()
	if amount > 0.0:
		apply_damage(amount, threat)


func _set_state(next: State) -> void:
	if next == state:
		return
	var previous: State = state
	state = next
	state_changed.emit(previous, next)
