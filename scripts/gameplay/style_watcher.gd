class_name StyleWatcher
extends Node
## Observe la partie et traduit les prises de risque en points de style.
## Ne modifie aucune menace ni aucun dégât.

signal styled(kind: StyleMeter.Kind, points: int, combo: int)

const PROFILE := preload("res://resources/gameplay/style_profile.tres")

var meter := StyleMeter.new(PROFILE)
var _session: SurvivalSession
var _aircraft: PlayerAircraft
## Menaces actuellement dans le rayon de frôlement (id -> vrai).
var _close: Dictionary = {}
## Menaces déjà récompensées ou consommées pendant leur passage.
var _spent: Dictionary = {}
var _low: float = 0.0


func bind(session: SurvivalSession) -> void:
	_session = session
	_aircraft = session.aircraft as PlayerAircraft
	session.run_started.connect(reset)
	session.threats.threat_spawned.connect(func(t: Threat, _type: ThreatManager.Type) -> void: _forget(t))
	session.threats.threat_impacted.connect(_on_impacted)
	session.threats.threat_expired.connect(_on_expired)
	session.health.impact_avoided.connect(_on_dodged)


func reset() -> void:
	meter.reset()
	_close.clear()
	_spent.clear()
	_low = 0.0


func _process(delta: float) -> void:
	if _session == null or not _session.is_running():
		return
	meter.step(delta)
	_check_threats()
	_check_altitude(delta)


func _check_threats() -> void:
	var here := _aircraft.global_position
	for t: Threat in _session.threats.active_threats():
		var id := t.get_instance_id()
		if _spent.has(id):
			continue
		if t.global_position.distance_to(here) <= PROFILE.near_miss_radius:
			_close[id] = true
		elif _close.has(id):
			_close.erase(id)
			_spent[id] = true
			award(StyleMeter.Kind.NEAR_MISS)


func _check_altitude(delta: float) -> void:
	if _aircraft.position.y > PROFILE.low_altitude:
		_low = 0.0
		return
	_low += delta
	if _low >= PROFILE.low_seconds:
		_low = 0.0
		award(StyleMeter.Kind.LOW_PASS)


func award(kind: StyleMeter.Kind) -> void:
	if not _session.is_running():
		return
	var points := meter.register(kind)
	_session.tracker.add_style(points)
	styled.emit(kind, points, meter.combo)


func _forget(threat: Threat) -> void:
	_close.erase(threat.get_instance_id())
	_spent.erase(threat.get_instance_id())


func _on_impacted(threat: Threat) -> void:
	_forget(threat)
	_spent[threat.get_instance_id()] = true
	meter.break_combo()


func _on_dodged(source: Node) -> void:
	if source is Threat and not _spent.has(source.get_instance_id()):
		_spent[source.get_instance_id()] = true
		award(StyleMeter.Kind.DODGE)


func _on_expired(threat: Threat) -> void:
	if threat.detonated_on_decoy:
		award(StyleMeter.Kind.DECOY)
	_forget(threat)
