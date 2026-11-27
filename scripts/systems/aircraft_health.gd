class_name AircraftHealth
extends Node
## Point d'entrée UNIQUE des dégâts de l'avion joueur.
## Reçoit les impacts de la hurtbox, applique les dégâts et gère les états
## NORMAL -> DAMAGED -> DESTROYED. Aucun dégât n'est appliqué après destruction.

enum State { NORMAL, DAMAGED, DESTROYED }

signal damaged(amount: float, resistance: float, source: Node)
signal state_changed(previous: State, current: State)
signal destroyed

@export var profile: ResistanceProfile
## Area3D qui détecte les menaces (couche PLAYER_HURTBOX).
@export var hurtbox_path: NodePath = ^"../Hurtbox"

var resistance: float = 0.0
var state: State = State.NORMAL

var _hurtbox: Area3D


func _ready() -> void:
	assert(profile != null, "AircraftHealth: profile requis")
	reset()
	_hurtbox = get_node_or_null(hurtbox_path) as Area3D
	if _hurtbox:
		_hurtbox.collision_layer = CollisionLayers.PLAYER_HURTBOX
		_hurtbox.collision_mask = CollisionLayers.THREATS
		_hurtbox.area_entered.connect(_on_hurtbox_area_entered)


## Remet l'avion à pleine résistance (début de partie, réapparition de test).
func reset() -> void:
	resistance = profile.max_resistance
	_set_state(State.NORMAL)
	if _hurtbox:
		_hurtbox.set_deferred(&"monitoring", true)


func is_destroyed() -> bool:
	return state == State.DESTROYED


func ratio() -> float:
	return resistance / profile.max_resistance


## Applique des dégâts. Retourne les dégâts réellement appliqués (0 si détruit).
func apply_damage(amount: float, source: Node = null) -> float:
	if state == State.DESTROYED or amount <= 0.0:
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
