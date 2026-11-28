class_name FlareController
extends Node
## Logique des leurres (stock, recharge, largage). Les leurres sont pré-instanciés
## (pool, `top_level`) : aucune instanciation pendant le jeu. Au largage, chaque menace
## active décide elle-même si elle est détournée (`Threat.try_decoy`) : la logique de
## poursuite reste dans le système de menaces. Indépendant du boost et de l'esquive.

signal deployed(flare: Flare, diverted: int)
signal stock_changed(stock: int)
signal activation_refused

@export var profile: FlareProfile
## Avion porteur (position et vitesse au largage).
@export var aircraft_path: NodePath = ^".."
## Taille du pool : leurres visibles simultanément au maximum.
@export_range(1, 16, 1) var pool_size: int = 4

## Fournisseur des menaces actives (ThreatManager), injecté par la scène.
var threat_source: ThreatManager
var stock: int = 0
var recharge_elapsed: float = 0.0

var _aircraft: PlayerAircraft
var _pool: Array[Flare] = []
var _next_serial: int = 1


func _ready() -> void:
	assert(profile != null, "FlareController: profile requis")
	_aircraft = get_node_or_null(aircraft_path) as PlayerAircraft
	for i: int in pool_size:
		var f := Flare.new()
		f.name = &"Flare%d" % i
		add_child(f)
		_pool.append(f)
	reset()


func reset() -> void:
	recharge_elapsed = 0.0
	for f: Flare in _pool:
		f.deactivate()
	_set_stock(profile.max_stock)


func _process(delta: float) -> void:
	step(delta)


## Recharge progressive : un leurre toutes les `recharge_interval` s, jamais au-delà du stock max.
func step(delta: float) -> void:
	if stock >= profile.max_stock:
		recharge_elapsed = 0.0
		return
	recharge_elapsed += delta
	while recharge_elapsed >= profile.recharge_interval and stock < profile.max_stock:
		recharge_elapsed -= profile.recharge_interval
		_set_stock(stock + 1)
	if stock >= profile.max_stock:
		recharge_elapsed = 0.0


## Largue un leurre. Retourne le leurre, ou null si le stock est vide.
func deploy() -> Flare:
	if stock <= 0:
		activation_refused.emit()
		return null
	_set_stock(stock - 1)
	var flare: Flare = _free_flare()
	# Repère de trajectoire (cap + assiette, sans roulis) : comme la caméra, le leurre
	# reste « sous et derrière » l'avion quel que soit son cap.
	var frame: Basis = _aircraft.flight_basis() if _aircraft else Basis.IDENTITY
	var origin: Vector3 = (_aircraft.global_position if _aircraft else Vector3.ZERO) + frame * profile.eject_offset
	var inherited: Vector3 = (_aircraft.velocity if _aircraft else Vector3.ZERO) * profile.inherit_velocity
	flare.launch(origin, inherited + frame * profile.eject_velocity, _next_serial, profile)
	_next_serial += 1
	var diverted: int = 0
	if threat_source:
		for t: Threat in threat_source.active_threats():
			if t.try_decoy(flare):
				diverted += 1
	deployed.emit(flare, diverted)
	return flare


## Progression de la recharge du prochain leurre (0..1), 1 si le stock est plein.
func recharge_progress() -> float:
	if stock >= profile.max_stock:
		return 1.0
	return recharge_elapsed / profile.recharge_interval


func pool() -> Array[Flare]:
	return _pool


func _free_flare() -> Flare:
	var oldest: Flare = _pool[0]
	for f: Flare in _pool:
		if not f.active:
			return f
		if f.age > oldest.age:
			oldest = f
	oldest.deactivate()  # pool plein : le plus ancien est recyclé (ses missiles reprennent la poursuite)
	return oldest


func _set_stock(value: int) -> void:
	value = clampi(value, 0, profile.max_stock)
	if value == stock:
		return
	stock = value
	stock_changed.emit(stock)
