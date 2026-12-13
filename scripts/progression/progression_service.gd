class_name ProgressionService
extends RefCounted
## Règles de progression : déblocage et sélection des avions, améliorations,
## récompenses de fin de partie, missions terminées, records. Logique pure : aucune
## dépendance à l'arbre de scène. La persistance passe par `saver` (Callable -> bool),
## appelé après chaque transaction importante.

enum UpgradeResult { OK, UNKNOWN, LOCKED, MAX_LEVEL, INSUFFICIENT }
enum UnlockResult { OK, UNKNOWN, ALREADY_UNLOCKED, NOT_PURCHASABLE, INSUFFICIENT }

signal changed

var data: PlayerData
var aircraft_catalog: AircraftCatalog
var mission_catalog: MissionCatalog
var economy: EconomyProfile
var inventory: Inventory

var _saver: Callable
## Parties déjà récompensées pendant cette exécution (en plus de `last_rewarded_run_id`).
var _rewarded_runs: Dictionary = {}


func _init(player_data: PlayerData, aircraft: AircraftCatalog, missions: MissionCatalog,
		economy_profile: EconomyProfile, saver: Callable = Callable()) -> void:
	data = player_data
	aircraft_catalog = aircraft
	mission_catalog = missions
	economy = economy_profile
	_saver = saver
	inventory = Inventory.new(data)
	_sanitize_against_catalog()


## Remplace les données (rechargement). Les parties déjà récompensées restent connues.
func set_data(player_data: PlayerData) -> void:
	data = player_data
	inventory = Inventory.new(data)
	_sanitize_against_catalog()
	changed.emit()


# --- Avions -------------------------------------------------------------------

func is_unlocked(aircraft_id: StringName) -> bool:
	return data.unlocked_aircraft.has(String(aircraft_id))


func selected_aircraft() -> AircraftDefinition:
	return aircraft_catalog.find(StringName(data.selected_aircraft))


## Sélectionne un avion DÉBLOQUÉ. Retourne `false` sinon (sélection inchangée).
func select_aircraft(aircraft_id: StringName) -> bool:
	if aircraft_catalog.find(aircraft_id) == null or not is_unlocked(aircraft_id):
		return false
	if data.selected_aircraft != String(aircraft_id):
		data.selected_aircraft = String(aircraft_id)
		_commit()
	return true


func unlock_aircraft(aircraft_id: StringName) -> UnlockResult:
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	if def == null:
		return UnlockResult.UNKNOWN
	if is_unlocked(aircraft_id):
		return UnlockResult.ALREADY_UNLOCKED
	if def.unlock_cost_credits <= 0:
		return UnlockResult.NOT_PURCHASABLE
	if not inventory.spend(def.unlock_cost_credits):
		return UnlockResult.INSUFFICIENT
	data.unlocked_aircraft.append(String(aircraft_id))
	_commit()
	return UnlockResult.OK


# --- Améliorations ------------------------------------------------------------

func upgrade_level(aircraft_id: StringName, upgrade_id: StringName) -> int:
	var levels: Dictionary = data.upgrades.get(String(aircraft_id), {})
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	var upgrade: UpgradeDefinition = def.find_upgrade(upgrade_id) if def else null
	if upgrade == null:
		return 0
	return clampi(int(levels.get(String(upgrade_id), 0)), 0, upgrade.max_level)


func upgrade_levels(aircraft_id: StringName) -> Dictionary:
	return (data.upgrades.get(String(aircraft_id), {}) as Dictionary).duplicate()


## Coût du prochain niveau ({} si niveau maximal ou amélioration inconnue).
func next_upgrade_cost(aircraft_id: StringName, upgrade_id: StringName) -> Dictionary:
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	var upgrade: UpgradeDefinition = def.find_upgrade(upgrade_id) if def else null
	if upgrade == null:
		return {}
	return upgrade.cost_for(upgrade_level(aircraft_id, upgrade_id))


func purchase_upgrade(aircraft_id: StringName, upgrade_id: StringName) -> UpgradeResult:
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	var upgrade: UpgradeDefinition = def.find_upgrade(upgrade_id) if def else null
	if upgrade == null:
		return UpgradeResult.UNKNOWN
	if not is_unlocked(aircraft_id):
		return UpgradeResult.LOCKED
	var level: int = upgrade_level(aircraft_id, upgrade_id)
	var cost: Dictionary = upgrade.cost_for(level)
	if cost.is_empty():
		return UpgradeResult.MAX_LEVEL
	if not inventory.spend(cost["credits"], cost["materials"]):
		return UpgradeResult.INSUFFICIENT
	var levels: Dictionary = data.upgrades.get(String(aircraft_id), {})
	levels[String(upgrade_id)] = level + 1
	data.upgrades[String(aircraft_id)] = levels
	_commit()
	return UpgradeResult.OK


func stat_value(aircraft_id: StringName, stat_id: StringName) -> int:
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	return def.stat_value(stat_id, upgrade_levels(aircraft_id)) if def else 0


## Profil de vol de l'avion (améliorations incluses) pour la partie.
func build_flight_profile(aircraft_id: StringName) -> AircraftFlightProfile:
	var def: AircraftDefinition = aircraft_catalog.find(aircraft_id)
	assert(def != null, "ProgressionService: avion inconnu %s" % aircraft_id)
	return def.build_flight_profile(upgrade_levels(aircraft_id))


# --- Missions -----------------------------------------------------------------

func is_mission_completed(mission_id: StringName) -> bool:
	return data.completed_missions.has(String(mission_id))


# --- Fin de partie ------------------------------------------------------------

## Crédite une partie terminée (résultat figé de SurvivalSession). N'est appliquée
## qu'UNE fois par `run_id`. Retourne un reçu :
## {duplicate, run_id, credits, materials, run_credits, mission_id, mission_status,
##  mission_credits, mission_first_completion, xp, pilot_level, level_up, new_best}.
func apply_run_result(result: Dictionary) -> Dictionary:
	var run_id: String = str(result.get("run_id", ""))
	if run_id == "" or _rewarded_runs.has(run_id) or data.last_rewarded_run_id == run_id:
		return {"duplicate": true, "run_id": run_id, "credits": 0, "materials": {}}
	_rewarded_runs[run_id] = true
	var time: float = maxf(float(result.get("time", 0.0)), 0.0)
	var score: int = maxi(int(result.get("score", 0)), 0)
	var distance: float = maxf(float(result.get("distance", 0.0)), 0.0)

	var run: Dictionary = RewardCalculator.run_reward(economy, time)
	var total_credits: int = run["credits"]
	var total_materials: Dictionary = (run["materials"] as Dictionary).duplicate()
	var mission_id: String = str(result.get("mission_id", ""))
	var mission_status: String = str(result.get("mission_status", "none"))
	var mission_credits: int = 0
	var first_completion: bool = false
	var mission: MissionDefinition = mission_catalog.find(StringName(mission_id)) if mission_id != "" else null
	if mission != null and mission_status == "completed" and not is_mission_completed(mission.id):
		var reward: Dictionary = RewardCalculator.mission_reward(economy, mission)
		mission_credits = reward["credits"]
		total_credits += mission_credits
		for key: String in reward["materials"]:
			total_materials[key] = int(total_materials.get(key, 0)) + reward["materials"][key]
		data.completed_missions.append(String(mission.id))
		first_completion = true
	inventory.add(total_credits, total_materials)

	var level_before: int = RewardCalculator.pilot_level(economy, data.pilot_xp)
	var xp: int = floori(score * economy.xp_per_score_point)
	data.pilot_xp += xp
	var level_after: int = RewardCalculator.pilot_level(economy, data.pilot_xp)
	var new_best: bool = score > data.best_score
	data.best_score = maxi(data.best_score, score)
	data.best_time = maxf(data.best_time, time)
	data.best_distance = maxf(data.best_distance, distance)
	data.runs_played += 1
	data.last_rewarded_run_id = run_id
	_commit()
	return {
		"duplicate": false, "run_id": run_id,
		"credits": total_credits, "materials": total_materials,
		"run_credits": run["credits"], "mission_id": mission_id,
		"mission_status": mission_status, "mission_credits": mission_credits,
		"mission_first_completion": first_completion,
		"xp": xp, "pilot_level": level_after, "level_up": level_after > level_before,
		"new_best": new_best,
	}


# --- Interne -------------------------------------------------------------------

func _commit() -> void:
	if _saver.is_valid():
		_saver.call()
	changed.emit()


## Garantit un état cohérent avec le catalogue : avion de départ débloqué, sélection
## valide, avions/améliorations inconnus retirés, niveaux bornés.
func _sanitize_against_catalog() -> void:
	var known: Array[String] = []
	for id: String in data.unlocked_aircraft:
		if aircraft_catalog.find(StringName(id)) != null:
			known.append(id)
	var default_id: String = String(aircraft_catalog.default_aircraft_id)
	if not known.has(default_id) and aircraft_catalog.find(aircraft_catalog.default_aircraft_id) != null:
		known.append(default_id)
	data.unlocked_aircraft = known
	if not known.has(data.selected_aircraft):
		data.selected_aircraft = default_id
	for aircraft_id: String in data.upgrades.keys():
		var def: AircraftDefinition = aircraft_catalog.find(StringName(aircraft_id))
		if def == null:
			data.upgrades.erase(aircraft_id)
			continue
		var levels: Dictionary = data.upgrades[aircraft_id]
		for upgrade_id: String in levels.keys():
			var upgrade: UpgradeDefinition = def.find_upgrade(StringName(upgrade_id))
			if upgrade == null:
				levels.erase(upgrade_id)
			else:
				levels[upgrade_id] = clampi(int(levels[upgrade_id]), 0, upgrade.max_level)
