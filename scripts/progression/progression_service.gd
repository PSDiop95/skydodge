class_name ProgressionService
extends RefCounted
## Règles de progression : déblocage et sélection des avions, améliorations,
## récompenses de fin de partie, missions terminées, records. Logique pure : aucune
## dépendance à l'arbre de scène. La persistance passe par `saver` (Callable -> bool),
## appelé après chaque transaction importante.

enum UpgradeResult { OK, UNKNOWN, LOCKED, MAX_LEVEL, INSUFFICIENT }
enum UnlockResult { OK, UNKNOWN, ALREADY_UNLOCKED, NOT_PURCHASABLE, INSUFFICIENT, NEED_MEDALS }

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
	if medal_count() < def.unlock_medals:
		return UnlockResult.NEED_MEDALS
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


func medals(mission_id: StringName) -> int:
	return int(data.medals.get(String(mission_id), 0))


## Total des médailles de campagne. Une ancienne réussite sans médaille compte pour une.
func medal_count() -> int:
	var total: int = 0
	for m: MissionDefinition in mission_catalog.campaign():
		total += medal_bits(medals(m.id) | (1 if is_mission_completed(m.id) else 0))
	return total


static func medal_bits(mask: int) -> int:
	return (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)


func pilot_level() -> int:
	return RewardCalculator.pilot_level(economy, data.pilot_xp)


# --- Contrat du jour ------------------------------------------------------------

func is_daily_done(day: String) -> bool:
	return data.daily_day == day


## Série qui serait atteinte en réussissant le contrat de `day`.
func next_streak(day: String) -> int:
	return data.daily_streak + 1 if data.daily_day == DailyContract.previous_day(day) else 1


func daily_reward(day: String) -> Dictionary:
	var bonus: int = mini(next_streak(day) - 1, economy.daily_streak_cap - 1) * economy.daily_streak_credits
	return {"credits": economy.daily_credits + bonus,
		"materials": {String(economy.material_id): economy.daily_materials}}


# --- Livrées --------------------------------------------------------------------

func livery(aircraft_id: StringName) -> StringName:
	var id := StringName(data.liveries.get(String(aircraft_id), Livery.DEFAULT))
	return id if Livery.is_unlocked(id, pilot_level()) else Livery.DEFAULT


func select_livery(aircraft_id: StringName, livery_id: StringName) -> bool:
	if not is_unlocked(aircraft_id) or not Livery.is_unlocked(livery_id, pilot_level()):
		return false
	data.liveries[String(aircraft_id)] = String(livery_id)
	_commit()
	return true


func setting(key: String, fallback: Variant) -> Variant:
	var value: Variant = data.settings.get(key, fallback)
	return value if typeof(value) == typeof(fallback) else fallback


func set_setting(key: String, value: Variant) -> void:
	data.settings[key] = value
	_commit()


## Prochain but concret à montrer au joueur, "" si tout est acquis.
func next_goal(day: String) -> String:
	for def: AircraftDefinition in aircraft_catalog.aircraft:
		if is_unlocked(def.id) or def.unlock_cost_credits <= 0:
			continue
		var missing: int = def.unlock_medals - medal_count()
		if missing > 0:
			return "%s : encore %d médaille%s" % [def.display_name, missing, "s" if missing > 1 else ""]
		var short: int = def.unlock_cost_credits - inventory.credits()
		if short > 0:
			return "%s : encore %d crédits" % [def.display_name, short]
		return "%s disponible au hangar" % def.display_name
	if not is_daily_done(day):
		return "Contrat du jour disponible"
	for m: MissionDefinition in mission_catalog.campaign():
		if medal_bits(medals(m.id)) < 3:
			return "%s : %d médaille%s sur 3" % [m.title, medal_bits(medals(m.id)), "s" if medal_bits(medals(m.id)) > 1 else ""]
	return ""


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
	var new_medals: int = 0
	if mission != null and mission.chapter > 0 and mission_status == "completed":
		new_medals = int(result.get("medals", 0)) & 7 & ~medals(mission.id)
		data.medals[mission_id] = medals(mission.id) | new_medals
		total_credits += medal_bits(new_medals) * economy.medal_credits
	var daily_credits: int = 0
	var day: String = str(result.get("daily_day", ""))
	if day != "" and mission_status == "completed" and not is_daily_done(day):
		var daily: Dictionary = daily_reward(day)
		daily_credits = daily["credits"]
		total_credits += daily_credits
		for key: String in daily["materials"]:
			total_materials[key] = int(total_materials.get(key, 0)) + daily["materials"][key]
		data.daily_streak = next_streak(day)
		data.daily_best_streak = maxi(data.daily_best_streak, data.daily_streak)
		data.daily_day = day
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
		"new_best": new_best, "new_medals": new_medals,
		"daily_credits": daily_credits, "daily_streak": data.daily_streak,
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
