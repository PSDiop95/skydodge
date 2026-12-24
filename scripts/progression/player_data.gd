class_name PlayerData
extends RefCounted
## Progression persistante du joueur (données pures, sérialisables en JSON).
## Format versionné : `migrate()` fait évoluer un ancien dictionnaire pas à pas.
## `from_dict()` valide et assainit toute entrée (types, bornes) : un fichier
## modifié ou partiellement écrit ne peut pas produire d'état invalide.

const CURRENT_VERSION: int = 1
## Migrations : version source -> Callable(Dictionary) -> Dictionary (version + 1).
## Vide tant que le format n'a pas évolué ; ajouter une entrée à chaque changement.
const MIGRATIONS: Dictionary = {}

var credits: int = 0
## id de matériau -> quantité.
var materials: Dictionary = {}
var unlocked_aircraft: Array[String] = []
var selected_aircraft: String = ""
## id d'avion -> {id d'amélioration -> niveau}.
var upgrades: Dictionary = {}
var completed_missions: Array[String] = []
var best_score: int = 0
var best_time: float = 0.0
var best_distance: float = 0.0
var runs_played: int = 0
var pilot_xp: int = 0
## Dernière partie récompensée (anti double récompense, y compris après un crash).
var last_rewarded_run_id: String = ""
var settings: Dictionary = {}
## V2, champs facultatifs : une ancienne sauvegarde sans eux reste lisible telle quelle.
## id de mission -> masque MissionDefinition.Medal.
var medals: Dictionary = {}
## Dernier contrat du jour réussi ("AAAA-MM-JJ") et série de jours consécutifs.
var daily_day: String = ""
var daily_streak: int = 0
var daily_best_streak: int = 0
## id d'avion -> id de livrée.
var liveries: Dictionary = {}


static func create_default(default_aircraft: String) -> PlayerData:
	var d := PlayerData.new()
	if default_aircraft != "":
		d.unlocked_aircraft.append(default_aircraft)
		d.selected_aircraft = default_aircraft
	return d


func to_dict() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"credits": credits,
		"materials": materials.duplicate(),
		"unlocked_aircraft": unlocked_aircraft.duplicate(),
		"selected_aircraft": selected_aircraft,
		"upgrades": upgrades.duplicate(true),
		"completed_missions": completed_missions.duplicate(),
		"best_score": best_score,
		"best_time": best_time,
		"best_distance": best_distance,
		"runs_played": runs_played,
		"pilot_xp": pilot_xp,
		"last_rewarded_run_id": last_rewarded_run_id,
		"settings": settings.duplicate(true),
		"medals": medals.duplicate(),
		"daily_day": daily_day,
		"daily_streak": daily_streak,
		"daily_best_streak": daily_best_streak,
		"liveries": liveries.duplicate(),
	}


## Reconstruit des données valides depuis un dictionnaire (déjà migré).
## Toute valeur manquante ou invalide prend sa valeur par défaut.
static func from_dict(raw: Dictionary, default_aircraft: String) -> PlayerData:
	var d: PlayerData = create_default(default_aircraft)
	d.credits = _non_negative_int(raw.get("credits"))
	d.materials = _clean_counts(raw.get("materials"))
	var unlocked: Array[String] = _clean_strings(raw.get("unlocked_aircraft"))
	for id: String in unlocked:
		if not d.unlocked_aircraft.has(id):
			d.unlocked_aircraft.append(id)
	var selected: Variant = raw.get("selected_aircraft")
	if selected is String and d.unlocked_aircraft.has(selected):
		d.selected_aircraft = selected
	d.upgrades = _clean_upgrades(raw.get("upgrades"))
	d.completed_missions = _clean_strings(raw.get("completed_missions"))
	d.best_score = _non_negative_int(raw.get("best_score"))
	d.best_time = _non_negative_float(raw.get("best_time"))
	d.best_distance = _non_negative_float(raw.get("best_distance"))
	d.runs_played = _non_negative_int(raw.get("runs_played"))
	d.pilot_xp = _non_negative_int(raw.get("pilot_xp"))
	var run_id: Variant = raw.get("last_rewarded_run_id")
	d.last_rewarded_run_id = run_id if run_id is String else ""
	var s: Variant = raw.get("settings")
	d.settings = (s as Dictionary).duplicate(true) if s is Dictionary else {}
	d.medals = _clean_counts(raw.get("medals"))
	for id: String in d.medals:
		d.medals[id] = d.medals[id] & 7
	var day: Variant = raw.get("daily_day")
	d.daily_day = day if day is String else ""
	d.daily_streak = _non_negative_int(raw.get("daily_streak"))
	d.daily_best_streak = maxi(_non_negative_int(raw.get("daily_best_streak")), d.daily_streak)
	var paints: Variant = raw.get("liveries")
	if paints is Dictionary:
		for id: Variant in paints:
			if id is String and paints[id] is String:
				d.liveries[id] = paints[id]
	return d


## Applique les migrations de `from_version` jusqu'à `target`. Retourne {} si une
## étape manque ou échoue (fichier inexploitable).
static func migrate(raw: Dictionary, target: int = CURRENT_VERSION,
		migrations: Dictionary = MIGRATIONS) -> Dictionary:
	var version: int = _version_of(raw)
	if version < 1:
		return {}
	var current: Dictionary = raw
	while version < target:
		var step: Variant = migrations.get(version)
		if not (step is Callable):
			return {}
		var next: Variant = (step as Callable).call(current)
		if not (next is Dictionary):
			return {}
		current = next
		current["version"] = version + 1
		version += 1
	return current


static func version_of(raw: Dictionary) -> int:
	return _version_of(raw)


static func _version_of(raw: Dictionary) -> int:
	var v: Variant = raw.get("version")
	if v is int or v is float:
		return int(v)
	return 0


static func _non_negative_int(v: Variant) -> int:
	if v is int or v is float:
		var f: float = float(v)
		if is_nan(f) or is_inf(f):
			return 0
		return maxi(int(f), 0)
	return 0


static func _non_negative_float(v: Variant) -> float:
	if v is int or v is float:
		var f: float = float(v)
		if is_nan(f) or is_inf(f):
			return 0.0
		return maxf(f, 0.0)
	return 0.0


static func _clean_strings(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for item: Variant in v:
			if item is String and item != "" and not out.has(item):
				out.append(item)
	return out


static func _clean_counts(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for key: Variant in v:
			if key is String:
				out[key] = _non_negative_int(v[key])
	return out


static func _clean_upgrades(v: Variant) -> Dictionary:
	var out: Dictionary = {}
	if v is Dictionary:
		for aircraft_id: Variant in v:
			if aircraft_id is String and v[aircraft_id] is Dictionary:
				out[aircraft_id] = _clean_counts(v[aircraft_id])
	return out
