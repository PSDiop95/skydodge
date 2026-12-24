class_name MissionTracker
extends RefCounted
## Suivi d'une mission pendant une partie. Pur et déterministe : alimenté avec les
## totaux de la partie (temps, distance) et les missiles évités. Un statut final
## (COMPLETED / FAILED) est définitif : plus rien ne le modifie.

enum Status { ACTIVE, COMPLETED, FAILED }

signal completed
signal failed

var mission: MissionDefinition
var status: Status = Status.ACTIVE
var time: float = 0.0
var distance: float = 0.0
var missiles_avoided: int = 0
var stage: int = 0


func _init(definition: MissionDefinition) -> void:
	assert(definition != null, "MissionTracker: mission requise")
	mission = definition


func reset() -> void:
	status = Status.ACTIVE
	time = 0.0
	distance = 0.0
	missiles_avoided = 0
	stage = 0


## Totaux courants de la partie (valeurs absolues, pas des incréments).
func update_totals(total_time: float, total_distance: float) -> void:
	if status != Status.ACTIVE:
		return
	time = maxf(total_time, time)
	distance = maxf(total_distance, distance)
	_evaluate()


func add_missile_avoided() -> void:
	if status != Status.ACTIVE:
		return
	missiles_avoided += 1
	_evaluate()


## L'avion est détruit avant la réussite.
func fail() -> void:
	if status == Status.ACTIVE:
		_set_status(Status.FAILED)


func advance_operation(expected_stage: int) -> void:
	if mission.is_operation() and status == Status.ACTIVE and stage == expected_stage:
		stage += 1
		_evaluate()


func current_value() -> float:
	if mission.is_operation():
		return float(stage)
	match mission.objective:
		MissionDefinition.Objective.SURVIVE_TIME:
			return time
		MissionDefinition.Objective.AVOID_MISSILES:
			return float(missiles_avoided)
		_:
			return distance


func progress_ratio() -> float:
	return clampf(current_value() / mission.target, 0.0, 1.0)


func _evaluate() -> void:
	# La réussite l'emporte sur la limite de temps si les deux surviennent ensemble.
	if current_value() >= mission.target:
		_set_status(Status.COMPLETED)
	elif mission.time_limit > 0.0 and time >= mission.time_limit:
		_set_status(Status.FAILED)


func _set_status(new_status: Status) -> void:
	status = new_status
	if new_status == Status.COMPLETED:
		completed.emit()
	else:
		failed.emit()
