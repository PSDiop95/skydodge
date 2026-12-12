class_name ThreatDirector
extends Node
## Rythme des apparitions du mode Survie. Lit la difficulté (`DifficultyCurve`) et
## demande les apparitions au `ThreatManager` (pools, placement, poursuite inchangés).
## Le ThreatManager doit avoir `auto_spawn = false` : le directeur le remplace.
##
## Règles d'équité (validées le 2026-11-28) :
## - au moins `min_spawn_gap` s entre deux apparitions, tous types confondus ;
## - plafond atteint ou pool vide : l'apparition est reportée (jamais perdue) ;
## - pas d'apparition à moins de `min_separation` m d'une menace active (l'air-air
##   essaie l'autre flanc, sinon report de `retry_delay`) ;
## - pas de sol-air si le joueur vole au-dessus de `sam_max_altitude` (report) ;
## - aucune apparition hors partie (`running` faux), ni sans cible.

signal threat_directed(threat: Threat, type: ThreatManager.Type)

## Types gérés (ordre de ThreatManager.Type) : constante, aucune allocation par frame.
const TYPES: Array[int] = [ThreatManager.Type.AIR_TO_AIR, ThreatManager.Type.SURFACE_TO_AIR,
	ThreatManager.Type.KAMIKAZE]

@export var curve: DifficultyCurve
@export var manager_path: NodePath
@export_range(0.0, 10.0, 0.1) var min_spawn_gap: float = 1.5
@export_range(0.0, 200.0, 1.0) var min_separation: float = 40.0
@export_range(0.0, 1000.0, 1.0) var sam_max_altitude: float = 250.0
@export_range(0.05, 5.0, 0.05) var retry_delay: float = 0.5

var manager: ThreatManager
var running: bool = false
## Temps de partie écoulé (s) : pilote la difficulté.
var elapsed: float = 0.0
var spawned_count: int = 0

## Type -> temps restant avant l'apparition prévue (<= 0 : due).
var _timers: Dictionary = {}
## Type -> le type était actif au palier précédent (pour l'introduire en cours de partie).
var _enabled: Dictionary = {}
var _gap_left: float = 0.0
## Palier pour lequel le plafond a été appliqué (recalcul seulement au changement).
var _cap_level: int = -1


func _ready() -> void:
	if manager == null and not manager_path.is_empty():
		manager = get_node(manager_path) as ThreatManager
	reset()


## Remet le directeur à l'état de début de partie, à l'arrêt.
func reset() -> void:
	running = false
	elapsed = 0.0
	spawned_count = 0
	_gap_left = 0.0
	_cap_level = -1
	for type: int in TYPES:
		var interval: float = curve.interval_at(type, 0.0)
		_enabled[type] = interval > 0.0
		# Premières apparitions décalées par type (comme le planning de test).
		_timers[type] = curve.initial_delay + interval * 0.5 * float(type)
	_apply_cap()


func start() -> void:
	running = true
	_apply_cap()


## Arrêt définitif pour la partie en cours (fin de partie) : plus aucune apparition.
func stop() -> void:
	running = false


func level() -> int:
	return curve.level_at(elapsed)


func _process(delta: float) -> void:
	step(delta)


## Avance le directeur de `delta` s. Appelée par `_process` et par les tests.
func step(delta: float) -> void:
	if not running or manager == null or not is_instance_valid(manager.target):
		return
	elapsed += delta
	_gap_left = maxf(_gap_left - delta, 0.0)
	_apply_cap()
	for type: int in TYPES:
		var interval: float = curve.interval_at(type, elapsed)
		if interval <= 0.0:
			_enabled[type] = false
			continue
		if not _enabled[type]:
			# Type introduit par un nouveau palier : première apparition à mi-intervalle.
			_enabled[type] = true
			_timers[type] = interval * 0.5
		_timers[type] -= delta
	if _gap_left > 0.0:
		return
	var type: int = _most_overdue()
	if type >= 0:
		_try_spawn(type)


## Type dû depuis le plus longtemps parmi ceux dont le pool a une menace libre
## (-1 si aucun). Un pool plein ne bloque jamais les autres types.
func _most_overdue() -> int:
	var best: int = -1
	var best_t: float = 0.0
	for type: int in TYPES:
		if _enabled[type] and _timers[type] <= best_t and manager.has_free(type):
			if best == -1 or _timers[type] < best_t:
				best = type
				best_t = _timers[type]
	return best


func _try_spawn(type: int) -> void:
	# Plafond ou pool vide : reste dû, nouvel essai à la frame suivante.
	if manager.active_count() >= manager.max_active or not manager.has_free(type):
		return
	if type == ThreatManager.Type.SURFACE_TO_AIR \
			and manager.target.global_position.y > sam_max_altitude:
		_timers[type] = retry_delay
		return
	var plan: Array[Vector3] = manager.plan_spawn(type)
	if not _is_clear(plan[0]) and type == ThreatManager.Type.AIR_TO_AIR:
		# Autre flanc : décalage X opposé à celui tiré.
		var to_start: Vector3 = plan[0] - manager.target.global_position
		var right: Vector3 = manager.heading_basis() * Vector3.RIGHT
		plan = manager.plan_spawn(type, -signf(to_start.dot(right)))
	if not _is_clear(plan[0]):
		_timers[type] = retry_delay
		return
	var threat: Threat = manager.spawn(type, plan[0], plan[1])
	if threat == null:
		return
	spawned_count += 1
	_timers[type] = curve.interval_at(type, elapsed)
	_gap_left = min_spawn_gap
	threat_directed.emit(threat, type)


func _is_clear(point: Vector3) -> bool:
	var min_sq: float = min_separation * min_separation
	for t: Threat in manager.active_threats():
		if t.global_position.distance_squared_to(point) < min_sq:
			return false
	return true


## Le plafond suit la difficulté, borné par la capacité réelle des pools.
func _apply_cap() -> void:
	if manager == null or not manager.is_node_ready():
		return
	var lvl: int = curve.level_at(elapsed)
	if lvl == _cap_level:
		return
	_cap_level = lvl
	var capacity: int = 0
	for type: int in TYPES:
		capacity += manager.pool(type).size()
	manager.max_active = mini(curve.max_active_at(elapsed), capacity)
