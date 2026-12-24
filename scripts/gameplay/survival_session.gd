class_name SurvivalSession
extends Node
## Déroulement d'une partie de Survie : RUNNING -> ENDING -> ENDED.
## Relie les événements de jeu au score (ScoreTracker) et au directeur d'apparition,
## déclenche la fin de partie à la destruction de l'avion et fige le résultat.
## Ne connaît ni l'UI ni GameManager : la scène réagit à `run_ended`.
##
## Séquence de fin (validée le 2026-11-28) : destruction -> ENDING (directeur arrêté,
## score figé, résultat calculé une fois) -> `ending_delay` s d'explosion -> menaces
## nettoyées -> ENDED (`run_ended`). Le compte à rebours avance dans `_process` :
## arbre en pause (interruption mobile), il s'interrompt et reprend à la reprise.
##
## Missions (Phase 6) : avec une mission (`set_mission`), un MissionTracker suit
## l'objectif. L'objectif atteint termine la partie aussitôt (réussite, sans délai
## d'explosion) ; la destruction avant l'objectif, ou la limite de temps, est un échec.
## Chaque partie reçoit un `run_id` unique : la clé d'attribution unique des récompenses.

enum Phase { IDLE, RUNNING, ENDING, ENDED }

signal run_started
signal run_ending(result: Dictionary)
signal run_ended(result: Dictionary)
## Bonus attribué (points, total) : retour visuel éventuel du HUD.
signal bonus_awarded(points: int, score: int)

@export var score_profile: ScoreProfile
@export_range(0.0, 10.0, 0.1) var ending_delay: float = 1.5
@export var aircraft_path: NodePath
@export var health_path: NodePath
@export var threats_path: NodePath
@export var director_path: NodePath

var phase: Phase = Phase.IDLE
var tracker: ScoreTracker
## Mission en cours (null = Survie libre) et son suivi.
var mission: MissionDefinition
var mission_tracker: MissionTracker
## Identifiant unique de la partie courante.
var run_id: String = ""
## Médailles gagnées, fournies par l'opération en cours (Callable -> int). Facultatif.
var medal_provider: Callable
## Jour du contrat joué ("" hors contrat du jour).
var daily_day: String = ""
## Missiles (air-air et sol-air) évités pendant la partie.
var missiles_avoided: int = 0
## Résultat figé de la dernière partie (vide tant qu'aucune n'est terminée).
var result: Dictionary = {}

var aircraft: Node3D
var health: AircraftHealth
var threats: ThreatManager
var director: ThreatDirector

var _ending_left: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
## id d'instance de menace -> ThreatManager.Type.
var _threat_types: Dictionary = {}

static var _run_counter: int = 0


func _ready() -> void:
	tracker = ScoreTracker.new(score_profile)
	aircraft = get_node(aircraft_path) as Node3D
	health = get_node(health_path) as AircraftHealth
	threats = get_node(threats_path) as ThreatManager
	director = get_node(director_path) as ThreatDirector
	health.destroyed.connect(_on_destroyed)
	health.impact_avoided.connect(_on_impact_avoided)
	threats.threat_spawned.connect(_on_threat_spawned)
	threats.threat_impacted.connect(_on_threat_impacted)
	threats.threat_expired.connect(_on_threat_expired)


## Choisit la mission de la prochaine partie (null = Survie libre). Sans effet en cours de partie.
func set_mission(definition: MissionDefinition) -> void:
	if phase == Phase.RUNNING or phase == Phase.ENDING:
		return
	mission = definition


## Démarre une partie neuve (le monde doit déjà être remis à zéro par la scène).
func start_run() -> void:
	tracker.reset()
	result = {}
	missiles_avoided = 0
	_run_counter += 1
	run_id = "%d-%d" % [Time.get_unix_time_from_system() * 1000.0, _run_counter]
	if mission_tracker != null:
		mission_tracker.completed.disconnect(_on_mission_completed)
		mission_tracker.failed.disconnect(_on_mission_failed)
	mission_tracker = null
	if mission != null:
		mission_tracker = MissionTracker.new(mission)
		mission_tracker.completed.connect(_on_mission_completed)
		mission_tracker.failed.connect(_on_mission_failed)
	_ending_left = 0.0
	director.reset()
	director.start()
	phase = Phase.RUNNING
	run_started.emit()
	_last_position = aircraft.global_position


func is_running() -> bool:
	return phase == Phase.RUNNING


func score() -> int:
	return tracker.score()


func _process(delta: float) -> void:
	step(delta)


## Avance la session de `delta` s. Appelée par `_process` et par les tests.
func step(delta: float) -> void:
	match phase:
		Phase.RUNNING:
			var p: Vector3 = aircraft.global_position
			tracker.advance(delta, p.distance_to(_last_position))
			_last_position = p
			if mission_tracker != null:
				mission_tracker.update_totals(tracker.time, tracker.distance)
		Phase.ENDING:
			_ending_left -= delta
			if _ending_left <= 0.0:
				_finish()


func _on_destroyed() -> void:
	_begin_ending("destroyed", ending_delay)


func _on_mission_completed() -> void:
	if phase != Phase.RUNNING:
		return
	# Réussite : pas d'explosion à laisser jouer ; `step` conclut à la prochaine image
	# (jamais depuis un signal de menace : `clear_all()` y serait réentrant).
	_begin_ending("mission_completed", 0.0)


func _on_mission_failed() -> void:
	# Déjà en fin de partie (destruction) : le statut est repris par `_begin_ending`.
	if phase != Phase.RUNNING:
		return
	_begin_ending("mission_failed", 0.0)


## Fige la partie et calcule le résultat UNE fois (`outcome` : destroyed,
## mission_completed, mission_failed).
func _begin_ending(outcome: String, delay: float) -> void:
	if phase != Phase.RUNNING:
		return
	phase = Phase.ENDING
	director.stop()
	tracker.freeze()
	var mission_status: String = "none"
	if mission_tracker != null:
		mission_tracker.fail()  # sans effet si la mission est déjà terminée
		mission_status = "completed" if mission_tracker.status == MissionTracker.Status.COMPLETED else "failed"
	result = {
		"run_id": run_id,
		"outcome": outcome,
		"score": tracker.score(),
		"time": tracker.time,
		"distance": tracker.distance,
		"level": director.level(),
		"max_level": director.curve.max_level(),
		"avoided": tracker.avoided_count,
		"dodged": tracker.dodged_count,
		"missiles_avoided": missiles_avoided,
		"mission_id": String(mission.id) if mission != null else "",
		"mission_status": mission_status,
		"operation_stage": mission_tracker.stage if mission_tracker else 0,
		"medals": int(medal_provider.call()) if medal_provider.is_valid() and mission_status == "completed" else 0,
		"daily_day": daily_day,
	}
	result.make_read_only()
	_ending_left = delay
	health.sealed = true
	run_ending.emit(result)


func _finish() -> void:
	phase = Phase.ENDED
	threats.clear_all()
	run_ended.emit(result)


func _on_threat_spawned(threat: Threat, type: ThreatManager.Type) -> void:
	_threat_types[threat.get_instance_id()] = type
	if phase == Phase.RUNNING:
		tracker.begin_threat(threat.get_instance_id())


func _on_threat_impacted(threat: Threat) -> void:
	tracker.mark_impacted(threat.get_instance_id())


func _on_threat_expired(threat: Threat) -> void:
	var points: int = tracker.resolve_avoided(threat.get_instance_id())
	_award(points)
	if points > 0:
		_count_missile(threat.get_instance_id())


func _on_impact_avoided(source: Node) -> void:
	if source is Threat:
		var points: int = tracker.mark_dodged(source.get_instance_id())
		_award(points)
		if points > 0:
			_count_missile(source.get_instance_id())


func _award(points: int) -> void:
	if points > 0:
		bonus_awarded.emit(points, tracker.score())


## Compte une menace évitée si c'est un missile (air-air ou sol-air, pas un drone).
func _count_missile(threat_id: int) -> void:
	var type: Variant = _threat_types.get(threat_id)
	if type != ThreatManager.Type.AIR_TO_AIR and type != ThreatManager.Type.SURFACE_TO_AIR:
		return
	missiles_avoided += 1
	if mission_tracker != null:
		mission_tracker.add_missile_avoided()
