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
## Résultat figé de la dernière partie (vide tant qu'aucune n'est terminée).
var result: Dictionary = {}

var aircraft: Node3D
var health: AircraftHealth
var threats: ThreatManager
var director: ThreatDirector

var _ending_left: float = 0.0
var _last_position: Vector3 = Vector3.ZERO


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


## Démarre une partie neuve (le monde doit déjà être remis à zéro par la scène).
func start_run() -> void:
	tracker.reset()
	result = {}
	_ending_left = 0.0
	_last_position = aircraft.global_position
	director.reset()
	director.start()
	phase = Phase.RUNNING
	run_started.emit()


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
		Phase.ENDING:
			_ending_left -= delta
			if _ending_left <= 0.0:
				_finish()


func _on_destroyed() -> void:
	if phase != Phase.RUNNING:
		return
	phase = Phase.ENDING
	director.stop()
	tracker.freeze()
	result = {
		"score": tracker.score(),
		"time": tracker.time,
		"distance": tracker.distance,
		"level": director.level(),
		"max_level": director.curve.max_level(),
		"avoided": tracker.avoided_count,
		"dodged": tracker.dodged_count,
	}
	result.make_read_only()
	_ending_left = ending_delay
	run_ending.emit(result)


func _finish() -> void:
	phase = Phase.ENDED
	threats.clear_all()
	run_ended.emit(result)


func _on_threat_spawned(threat: Threat, _type: ThreatManager.Type) -> void:
	if phase == Phase.RUNNING:
		tracker.begin_threat(threat.get_instance_id())


func _on_threat_impacted(threat: Threat) -> void:
	tracker.mark_impacted(threat.get_instance_id())


func _on_threat_expired(threat: Threat) -> void:
	_award(tracker.resolve_avoided(threat.get_instance_id()))


func _on_impact_avoided(source: Node) -> void:
	if source is Threat:
		_award(tracker.mark_dodged(source.get_instance_id()))


func _award(points: int) -> void:
	if points > 0:
		bonus_awarded.emit(points, tracker.score())
