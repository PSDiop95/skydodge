class_name ThreatManager
extends Node3D
## Gère l'apparition, le pooling et le nettoyage des menaces.
## Chaque type a un pool pré-instancié (aucune instanciation pendant le jeu).
## Ne connaît ni les dégâts ni l'UI : il émet des signaux, la scène les relie.

enum Type { AIR_TO_AIR, SURFACE_TO_AIR, KAMIKAZE }

signal threat_spawned(threat: Threat, type: Type)
signal threat_impacted(threat: Threat)
signal threat_expired(threat: Threat)

@export var air_to_air_scene: PackedScene
@export var surface_to_air_scene: PackedScene
@export var kamikaze_scene: PackedScene
@export var schedule: ThreatSpawnSchedule
@export var target_path: NodePath
@export_range(1, 16, 1) var pool_size_per_type: int = 4
## Apparition automatique selon `schedule`. Désactivable (tests, destruction du joueur).
@export var auto_spawn: bool = true

var target: Node3D
## Plafond de menaces actives (tous types). Initialisé depuis `schedule.max_active` ;
## modifiable en jeu (difficulté progressive), jamais au-delà de la taille des pools.
var max_active: int = 6

var _pools: Dictionary = {}  # Type -> Array[Threat]
var _timers: Dictionary = {}  # Type -> float (temps restant)
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if not target_path.is_empty():
		target = get_node(target_path) as Node3D
	var scenes: Dictionary = {
		Type.AIR_TO_AIR: air_to_air_scene,
		Type.SURFACE_TO_AIR: surface_to_air_scene,
		Type.KAMIKAZE: kamikaze_scene,
	}
	for type: Type in scenes:
		var pool: Array[Threat] = []
		var packed: PackedScene = scenes[type]
		if packed:
			for i: int in pool_size_per_type:
				var t: Threat = packed.instantiate()
				t.impacted.connect(_on_threat_impacted)
				t.expired.connect(_on_threat_expired)
				add_child(t)
				pool.append(t)
		_pools[type] = pool
	max_active = schedule.max_active
	reset_timers()


## Graine du tirage des positions d'apparition (tests reproductibles).
func set_seed(value: int) -> void:
	_rng.seed = value


func reset_timers() -> void:
	for type: Type in Type.values():
		_timers[type] = schedule.initial_delay + _interval(type) * 0.5 * float(type)


func _process(delta: float) -> void:
	if not auto_spawn or not is_instance_valid(target):
		return
	for type: Type in Type.values():
		if _interval(type) <= 0.0:
			continue
		_timers[type] -= delta
		if _timers[type] <= 0.0:
			_timers[type] = _interval(type)
			spawn_default(type)


## Fait apparaître une menace à l'emplacement prévu par `schedule` autour de la cible.
func spawn_default(type: Type) -> Threat:
	if not is_instance_valid(target):
		return null
	var plan: Array[Vector3] = plan_spawn(type)
	return spawn(type, plan[0], plan[1])


## Position de départ et direction initiale prévues par `schedule` pour `type`,
## sans rien activer : [départ, direction]. `side` force le flanc de l'air-air
## (+1 droite, -1 gauche) ; 0 = tirage aléatoire.
func plan_spawn(type: Type, side: float = 0.0) -> Array[Vector3]:
	var p: Vector3 = target.global_position
	# Repère horizontal du cap de la cible : les décalages du planning (X droite,
	# Y haut, Z négatif = devant) suivent l'orientation du joueur.
	var hb: Basis = heading_basis()
	match type:
		Type.AIR_TO_AIR:
			var o: Vector3 = schedule.air_to_air_offset
			if side == 0.0:
				side = 1.0 if _rng.randf() < 0.5 else -1.0
			var start: Vector3 = p + hb * Vector3(o.x * signf(side), o.y, o.z)
			return [start, p - start]
		Type.SURFACE_TO_AIR:
			var x: float = _rng.randf_range(-schedule.surface_to_air_spread, schedule.surface_to_air_spread)
			var ground: Vector3 = p + hb * Vector3(x, 0.0, -schedule.surface_to_air_distance)
			return [Vector3(ground.x, 1.5, ground.z), Vector3.UP]
		_:
			var s: Vector2 = schedule.kamikaze_spread
			var start: Vector3 = p + hb * Vector3(_rng.randf_range(-s.x, s.x), _rng.randf_range(-s.y, s.y),
				-schedule.kamikaze_distance)
			start.y = maxf(start.y, 3.0)
			return [start, p - start]


## Rotation horizontale correspondant au cap de la cible (avant = -Z local).
func heading_basis() -> Basis:
	var f: Vector3 = -target.global_basis.z
	f.y = 0.0
	if f.length_squared() < 0.0001:
		return Basis.IDENTITY
	return Basis.looking_at(f.normalized(), Vector3.UP)


## Active une menace libre du pool. Retourne null si le pool ou le plafond est atteint.
func spawn(type: Type, start: Vector3, direction: Vector3) -> Threat:
	if active_count() >= max_active:
		return null
	for t: Threat in _pools[type]:
		if not t.active:
			t.activate(start, direction, target)
			threat_spawned.emit(t, type)
			return t
	return null


## Vrai si le pool de `type` contient une menace libre.
func has_free(type: Type) -> bool:
	for t: Threat in _pools[type]:
		if not t.active:
			return true
	return false


func active_count() -> int:
	var n: int = 0
	for type: Type in _pools:
		for t: Threat in _pools[type]:
			n += 1 if t.active else 0
	return n


func active_threats() -> Array[Threat]:
	var out: Array[Threat] = []
	for type: Type in _pools:
		for t: Threat in _pools[type]:
			if t.active:
				out.append(t)
	return out


func pool(type: Type) -> Array[Threat]:
	return _pools[type]


## Retire immédiatement toutes les menaces actives (sans explosion).
func clear_all() -> void:
	for t: Threat in active_threats():
		t.deactivate()


func _interval(type: Type) -> float:
	match type:
		Type.AIR_TO_AIR:
			return schedule.air_to_air_interval
		Type.SURFACE_TO_AIR:
			return schedule.surface_to_air_interval
		_:
			return schedule.kamikaze_interval


func _on_threat_impacted(t: Threat) -> void:
	threat_impacted.emit(t)
	t.deactivate()


func _on_threat_expired(t: Threat) -> void:
	threat_expired.emit(t)
	t.deactivate()
