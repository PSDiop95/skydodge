class_name MissionDefinition
extends Resource
## Mission configurable (données uniquement). La récompense dépend de la difficulté
## et vient de l'EconomyProfile : aucun montant ici.

enum Objective { SURVIVE_TIME, AVOID_MISSILES, TRAVEL_DISTANCE }
enum Difficulty { NORMAL, HARD }

@export var id: StringName = &""
@export var display_name: String = ""
@export var objective: Objective = Objective.SURVIVE_TIME
## Secondes (SURVIVE_TIME), nombre de missiles (AVOID_MISSILES) ou mètres (TRAVEL_DISTANCE).
@export_range(1.0, 100000.0, 1.0) var target: float = 60.0
@export var difficulty: Difficulty = Difficulty.NORMAL
## Échec si l'objectif n'est pas atteint dans ce délai (s). 0 = pas de limite.
@export_range(0.0, 3600.0, 1.0) var time_limit: float = 0.0


func objective_text() -> String:
	match objective:
		Objective.SURVIVE_TIME:
			return "Survivre %d s" % roundi(target)
		Objective.AVOID_MISSILES:
			return "Éviter %d missiles" % roundi(target)
		_:
			return "Parcourir %s" % _distance_text(target)


## Progression affichable "valeur / cible" pour la valeur courante.
func progress_text(value: float) -> String:
	var v: float = minf(value, target)
	match objective:
		Objective.SURVIVE_TIME:
			return "%d / %d s" % [floori(v), roundi(target)]
		Objective.AVOID_MISSILES:
			return "%d / %d" % [floori(v), roundi(target)]
		_:
			return "%s / %s" % [_distance_text(v), _distance_text(target)]


static func _distance_text(meters: float) -> String:
	if meters < 1000.0:
		return "%d m" % floori(meters)
	return ("%.2f km" % (meters / 1000.0)).replace(".", ",")


func is_valid() -> bool:
	return id != &"" and target > 0.0
