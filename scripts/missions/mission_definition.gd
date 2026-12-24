class_name MissionDefinition
extends Resource
## Mission configurable (données uniquement). La récompense dépend de la difficulté
## et vient de l'EconomyProfile : aucun montant ici.

## Ajouter les nouveaux objectifs à la fin : les ressources enregistrent leur numéro.
enum Objective { SURVIVE_TIME, AVOID_MISSILES, TRAVEL_DISTANCE, PHOTO, STRIKE, LISTEN, TAIL }
## Médailles d'une opération (masque de bits sauvegardé).
enum Medal { OBJECTIVE = 1, GHOST = 2, SIGNALS = 4 }
enum Difficulty { NORMAL, HARD }

@export var id: StringName = &""
@export var display_name: String = ""
@export var objective: Objective = Objective.SURVIVE_TIME
## Secondes (SURVIVE_TIME), nombre de missiles (AVOID_MISSILES) ou mètres (TRAVEL_DISTANCE).
@export_range(1.0, 100000.0, 1.0) var target: float = 60.0
@export var difficulty: Difficulty = Difficulty.NORMAL
## Échec si l'objectif n'est pas atteint dans ce délai (s). 0 = pas de limite.
@export_range(0.0, 3600.0, 1.0) var time_limit: float = 0.0


@export var night := false
@export var track_carrier := false
@export var action_range: float = 320.0
@export var focus_seconds: float = 1.0
@export var return_radius: float = 165.0
@export_range(100, 1200) var watch_radius := 560.0
@export_range(10, 150) var cover_altitude := 65.0
@export_range(1, 30) var detection_seconds := 7.0
@export var aim_degrees: float = 20.0

@export_group("Infiltration")
## Signaux à intercepter sur le trajet (médaille SIGNAUX).
@export_range(0, 12) var signals: int = 0
## Bouées radar entre le départ et la zone.
@export_range(0, 3) var pickets: int = 0
@export_range(50, 250) var picket_radius := 140.0
@export_range(10, 100) var picket_altitude := 42.0
## Drones à projecteur autour de la cible.
@export_range(0, 4) var sentinels: int = 0
## Distance de filature (m) : en dessous on est repéré, au-delà on perd la trace.
@export var tail_min := 55.0
@export var tail_max := 240.0

@export_group("Ambiance")
## "" (jour), "dawn" ou "dusk". La nuit dépend de `night`.
@export var mood: StringName = &""
@export var storm := false
## Disposition de l'océan imposée (-1 = déduite de l'identifiant).
@export_range(-1, 2) var variant: int = -1

@export_group("Récit")
## Rang dans la campagne (0 = hors campagne).
@export_range(0, 50) var chapter: int = 0
@export var title := ""
@export var subject := ""
@export_multiline var orders := ""
@export_multiline var report := ""
@export var radio_intro := PackedStringArray()
@export var radio_done := ""


func is_operation() -> bool:
	return objective >= Objective.PHOTO


## Objectif accompli en restant dans une zone, sans déclencheur.
func is_shadowing() -> bool:
	return objective == Objective.LISTEN or objective == Objective.TAIL


## Nom d'une médaille. Sans signaux (filature), la troisième récompense la trace gardée.
func medal_label(medal: Medal) -> String:
	match medal:
		Medal.OBJECTIVE: return "OBJECTIF"
		Medal.GHOST: return "FANTÔME"
		_: return "SIGNAUX" if signals > 0 else "TRACE GARDÉE"


func medal_hint(medal: Medal) -> String:
	match medal:
		Medal.OBJECTIVE: return "Réussir et rentrer"
		Medal.GHOST: return "Frapper sans être repéré" if objective == Objective.STRIKE else "Ne jamais être repéré"
		_: return "Capter les %d signaux" % signals if signals > 0 else "Ne jamais perdre le courrier"


func objective_text() -> String:
	if objective == Objective.LISTEN:
		return "Restez à moins de %d m du navire." % roundi(action_range)
	if objective == Objective.TAIL:
		return "Suivez le courrier entre %d et %d m." % [roundi(tail_min), roundi(tail_max)]
	if objective == Objective.STRIKE and track_carrier:
		return "Neutralisez le navire de commandement."
	if night:
		return "Photo IR du navire au zoom." if track_carrier else "Identifiez le radar en IR puis frappez."
	if track_carrier:
		return "Porte-avions • zoom ×2 ou ×4, suivi 3 s."
	match objective:
		Objective.PHOTO:
			return "Photo puis retour. Volez sous 65 m."
		Objective.STRIKE:
			return "Frappe puis retour • sous 65 m."
		Objective.SURVIVE_TIME:
			return "Survivre %d s" % roundi(target)
		Objective.AVOID_MISSILES:
			return "Éviter %d missiles" % roundi(target)
		_:
			return "Parcourir %s" % _distance_text(target)


## Progression affichable "valeur / cible" pour la valeur courante.
func progress_text(value: float) -> String:
	if is_operation():
		return ["REPÉRAGE", "RETOUR", "TERMINÉ"][clampi(int(value), 0, 2)]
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
	if is_operation() and (target != 2.0 or action_range <= 0 or focus_seconds <= 0 or return_radius <= 0 or detection_seconds <= 0 or watch_radius <= 0):
		return false
	return id != &"" and target > 0.0
