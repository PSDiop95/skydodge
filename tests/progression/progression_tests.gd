extends SceneTree
## Tests headless Phase 6 (logique pure) : missions, récompenses, économie, avions,
## amélioration du moteur, sauvegarde (absente, corrompue, migration, redémarrage).
##   Godot --headless --path . --script res://tests/progression/progression_tests.gd
## Code de sortie 0 = succès, 1 = au moins un échec.
## Les fichiers de sauvegarde de test vivent sous user://test_* et sont supprimés.

const AIRCRAFT_CATALOG: String = "res://resources/aircraft/aircraft_catalog.tres"
const MISSION_CATALOG: String = "res://resources/missions/mission_catalog.tres"
const ECONOMY: String = "res://resources/economy/economy_profile.tres"
const FLIGHT_PROFILE: String = "res://resources/aircraft/f16_flight_profile.tres"
const TEST_PATH: String = "user://test_save.json"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_mission_data()
	_test_mission_survive()
	_test_mission_missiles()
	_test_mission_distance()
	_test_mission_failure_and_limits()
	_test_run_rewards()
	_test_mission_rewards_and_economy_data()
	_test_inventory()
	_test_aircraft_data_and_selection()
	_test_unlock_and_locked_selection()
	_test_engine_upgrade()
	_test_engine_limits()
	_test_apply_run_result()
	_test_single_reward_per_run()
	_test_mission_paid_once()
	_test_save_roundtrip_and_restart()
	_test_save_absent()
	_test_save_corrupt_and_backup()
	_test_save_sanitizing()
	_test_save_versions_and_migration()
	_test_save_failure()
	_test_save_after_transactions()
	_cleanup()
	print("PROGRESSION: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


# --- Aides ---------------------------------------------------------------------

func _eco() -> EconomyProfile:
	return load(ECONOMY) as EconomyProfile


func _missions() -> MissionCatalog:
	return load(MISSION_CATALOG) as MissionCatalog


func _aircraft() -> AircraftCatalog:
	return load(AIRCRAFT_CATALOG) as AircraftCatalog


func _mission(id: StringName) -> MissionDefinition:
	return _missions().find(id)


func _new_service(path: String = "") -> ProgressionService:
	var data: PlayerData = PlayerData.create_default("f16")
	var saver: Callable = Callable()
	if path != "":
		var store := SaveStore.new(path, "f16")
		saver = func() -> bool: return store.save(data)
	return ProgressionService.new(data, _aircraft(), _missions(), _eco(), saver)


func _result(run_id: String, time: float, score: int = 100, mission: String = "", status: String = "none") -> Dictionary:
	return {"run_id": run_id, "time": time, "score": score, "distance": time * 40.0,
		"mission_id": mission, "mission_status": status}


func _cleanup() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".corrupt", ".newer"]:
		var p: String = TEST_PATH + suffix
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# --- Missions -------------------------------------------------------------------

func _test_mission_data() -> void:
	var ms: Array[MissionDefinition] = _missions().missions
	_expect(ms.size() == 11 and _mission(&"spectre").night and _mission(&"minuit").night and _mission(&"sillage").track_carrier and _mission(&"prisme").objective == MissionDefinition.Objective.PHOTO and _mission(&"eclipse").objective == MissionDefinition.Objective.STRIKE, "trois missions classiques et huit opérations")
	var objectives: Array = []
	var all_valid: bool = true
	for m: MissionDefinition in ms:
		objectives.append(m.objective)
		all_valid = all_valid and m.is_valid()
	_expect(all_valid, "missions valides (id, cible > 0)")
	_expect(objectives.has(MissionDefinition.Objective.SURVIVE_TIME)
		and objectives.has(MissionDefinition.Objective.AVOID_MISSILES)
		and objectives.has(MissionDefinition.Objective.TRAVEL_DISTANCE),
		"les trois objectifs sont couverts : survie, missiles, distance")
	_expect(_mission(&"survive_90s").target == 90.0 and _mission(&"avoid_6_missiles").target == 6.0
		and _mission(&"fly_5km").target == 5000.0, "cibles configurées dans les ressources")
	_expect(_mission(&"fly_5km").difficulty == MissionDefinition.Difficulty.HARD
		and _mission(&"survive_90s").difficulty == MissionDefinition.Difficulty.NORMAL, "difficultés : normale / difficile")
	_expect(_missions().find(&"inconnue") == null, "mission inconnue : null")
	_expect(_mission(&"survive_90s").objective_text() == "Survivre 90 s"
		and _mission(&"fly_5km").objective_text() == "Parcourir 5,00 km"
		and _mission(&"avoid_6_missiles").objective_text() == "Éviter 6 missiles", "textes d'objectif")


func _test_mission_survive() -> void:
	var t := MissionTracker.new(_mission(&"survive_90s"))
	var done: Array = []
	t.completed.connect(func() -> void: done.append(1))
	t.update_totals(30.0, 1200.0)
	_expect(t.status == MissionTracker.Status.ACTIVE and _near(t.progress_ratio(), 1.0 / 3.0, 0.01),
		"survie : 30 s = actif, 33 %")
	t.update_totals(89.99, 3600.0)
	_expect(t.status == MissionTracker.Status.ACTIVE, "survie : 89,99 s = encore actif")
	t.update_totals(90.0, 3600.0)
	_expect(t.status == MissionTracker.Status.COMPLETED and done.size() == 1, "survie : 90 s = réussie, signal émis")
	t.update_totals(200.0, 9000.0)
	t.fail()
	_expect(t.status == MissionTracker.Status.COMPLETED and done.size() == 1, "réussite définitive : ni échec ni second signal")
	t.reset()
	_expect(t.status == MissionTracker.Status.ACTIVE and t.time == 0.0 and t.progress_ratio() == 0.0,
		"réinitialisation entre deux parties")
	_expect(_mission(&"survive_90s").progress_text(45.0) == "45 / 90 s", "texte de progression survie")


func _test_mission_missiles() -> void:
	var t := MissionTracker.new(_mission(&"avoid_6_missiles"))
	var done: Array = []
	t.completed.connect(func() -> void: done.append(1))
	for i: int in 5:
		t.add_missile_avoided()
	_expect(t.status == MissionTracker.Status.ACTIVE and t.missiles_avoided == 5, "missiles : 5/6 = actif")
	t.update_totals(500.0, 20000.0)
	_expect(t.status == MissionTracker.Status.ACTIVE, "missiles : le temps et la distance n'accomplissent pas l'objectif")
	t.add_missile_avoided()
	_expect(t.status == MissionTracker.Status.COMPLETED and done.size() == 1, "missiles : 6e missile = réussite")
	t.add_missile_avoided()
	_expect(t.missiles_avoided == 6 and done.size() == 1, "missiles : compteur figé après la réussite")


func _test_mission_distance() -> void:
	var t := MissionTracker.new(_mission(&"fly_5km"))
	t.update_totals(100.0, 4999.0)
	_expect(t.status == MissionTracker.Status.ACTIVE, "distance : 4 999 m = actif")
	t.update_totals(101.0, 5000.0)
	_expect(t.status == MissionTracker.Status.COMPLETED, "distance : 5 000 m = réussie")
	_expect(_mission(&"fly_5km").progress_text(2500.0) == "2,50 km / 5,00 km", "texte de progression distance")


func _test_mission_failure_and_limits() -> void:
	var t := MissionTracker.new(_mission(&"survive_90s"))
	var failed: Array = []
	t.failed.connect(func() -> void: failed.append(1))
	t.update_totals(40.0, 1600.0)
	t.fail()
	_expect(t.status == MissionTracker.Status.FAILED and failed.size() == 1, "destruction avant l'objectif = échec")
	t.update_totals(500.0, 20000.0)
	t.fail()
	_expect(t.status == MissionTracker.Status.FAILED and failed.size() == 1, "échec définitif : jamais réussie après coup, un seul signal")
	var limited := MissionDefinition.new()
	limited.id = &"limited"
	limited.objective = MissionDefinition.Objective.TRAVEL_DISTANCE
	limited.target = 1000.0
	limited.time_limit = 30.0
	var lt := MissionTracker.new(limited)
	lt.update_totals(29.0, 900.0)
	_expect(lt.status == MissionTracker.Status.ACTIVE, "limite de temps : avant l'échéance = actif")
	lt.update_totals(30.0, 900.0)
	_expect(lt.status == MissionTracker.Status.FAILED, "limite de temps : échéance sans objectif = échec")
	var lt2 := MissionTracker.new(limited)
	lt2.update_totals(30.0, 1000.0)
	_expect(lt2.status == MissionTracker.Status.COMPLETED, "limite de temps : objectif et échéance ensemble = réussite")


# --- Récompenses et économie ---------------------------------------------------------

func _test_run_rewards() -> void:
	var e: EconomyProfile = _eco()
	_expect(e.is_valid(), "profil économique valide")
	var cases: Array = [[5.0, 0], [9.99, 0], [10.0, 50], [59.9, 50], [60.0, 100], [119.9, 100],
		[120.0, 150], [149.9, 150], [150.0, 175], [240.0, 250], [600.0, 250]]
	for c: Array in cases:
		var got: int = RewardCalculator.run_reward(e, c[0])["credits"]
		_expect(got == c[1], "partie de %s s = %d crédits (obtenu %d)" % [c[0], c[1], got])
	_expect(RewardCalculator.run_reward(e, 30.0)["materials"] == {"turbine": 1}
		and RewardCalculator.run_reward(e, 130.0)["materials"] == {"turbine": 2}
		and RewardCalculator.run_reward(e, 3.0)["materials"].is_empty(), "matériaux par partie : 1 / 1 / 2, rien sous le minimum")
	var other := EconomyProfile.new()
	other.run_tier_min_seconds = PackedFloat32Array([0.0, 30.0])
	other.run_tier_credits = PackedInt32Array([10, 20])
	other.run_tier_materials = PackedInt32Array([0, 0])
	other.long_bonus_credits = 0
	_expect(RewardCalculator.run_reward(other, 1000.0)["credits"] == 20, "valeurs configurables : autre profil, autres montants")


func _test_mission_rewards_and_economy_data() -> void:
	var e: EconomyProfile = _eco()
	var normal: Dictionary = RewardCalculator.mission_reward(e, _mission(&"survive_90s"))
	var hard: Dictionary = RewardCalculator.mission_reward(e, _mission(&"fly_5km"))
	_expect(normal["credits"] == 150 and hard["credits"] == 300, "mission normale 150, difficile 300 crédits")
	_expect(normal["materials"] == {"turbine": 2} and hard["materials"] == {"turbine": 4}, "matériaux de mission 2 / 4")
	_expect(RewardCalculator.pilot_level(e, 0) == 1 and RewardCalculator.pilot_level(e, 499) == 1
		and RewardCalculator.pilot_level(e, 500) == 2 and RewardCalculator.pilot_level(e, 1500) == 3,
		"niveau pilote : seuils 0 / 500 / 1 500")
	_expect(RewardCalculator.pilot_level(e, 2000000000) == e.pilot_max_level, "niveau pilote plafonné")


func _test_inventory() -> void:
	var d: PlayerData = PlayerData.create_default("f16")
	var inv := Inventory.new(d)
	_expect(inv.credits() == 0 and inv.material(&"turbine") == 0, "inventaire neuf : 0 crédit, 0 turbine")
	_expect(inv.add(100, {"turbine": 3}) and inv.credits() == 100 and inv.material(&"turbine") == 3, "ajout crédits + matériaux")
	_expect(not inv.spend(101) and inv.credits() == 100, "dépense > solde refusée, solde intact")
	_expect(not inv.spend(50, {"turbine": 4}) and inv.credits() == 100 and inv.material(&"turbine") == 3,
		"matériau insuffisant : transaction refusée en entier (crédits intacts)")
	_expect(inv.spend(40, {"turbine": 1}) and inv.credits() == 60 and inv.material(&"turbine") == 2, "dépense valide")
	_expect(inv.spend(60, {"turbine": 2}) and inv.credits() == 0 and inv.material(&"turbine") == 0, "dépense du solde exact : 0, jamais négatif")
	_expect(not inv.add(-5) and not inv.spend(-5) and inv.credits() == 0, "montants négatifs refusés")
	_expect(not inv.add(0, {"turbine": -1}) and inv.material(&"turbine") == 0, "matériau négatif refusé")
	_expect(inv.spend(0) and inv.can_afford(0), "dépense nulle autorisée")
	_expect(not inv.can_afford(0, {"inconnu": 1}), "matériau inconnu : insuffisant")


# --- Avions ---------------------------------------------------------------------------

func _test_aircraft_data_and_selection() -> void:
	var cat: AircraftCatalog = _aircraft()
	var f16: AircraftDefinition = cat.find(&"f16")
	_expect(f16 != null and f16.is_valid() and cat.default_aircraft_id == &"f16", "F-16 au catalogue, avion par défaut")
	_expect(f16.unlocked_by_default and f16.display_name.begins_with("F-16"), "F-16 débloqué par défaut")
	var in_range: bool = true
	for stat: StringName in AircraftDefinition.STAT_IDS:
		var v: int = f16.stat_value(stat, {})
		in_range = in_range and v >= 0 and v <= 100
	_expect(in_range and AircraftDefinition.STAT_IDS.size() == 6, "six statistiques, toutes sur 100")
	_expect(cat.find(&"inconnu") == null, "avion inconnu : null")
	var s: ProgressionService = _new_service()
	_expect(s.is_unlocked(&"f16") and s.data.selected_aircraft == "f16" and s.selected_aircraft() == f16,
		"sauvegarde neuve : F-16 débloqué et sélectionné")
	_expect(s.select_aircraft(&"f16"), "F-16 sélectionnable")
	_expect(not s.select_aircraft(&"mig29") and s.data.selected_aircraft == "f16", "avion inconnu : sélection refusée")
	_expect(f16.flight_profile.forward_speed == 40.0, "profil de base du F-16 : 40 m/s")


func _fake_catalog() -> AircraftCatalog:
	var base: AircraftDefinition = _aircraft().find(&"f16")
	var second := AircraftDefinition.new()
	second.id = &"test_jet"
	second.display_name = "AVION DE TEST"
	second.flight_profile = base.flight_profile
	second.unlock_cost_credits = 500
	var free := AircraftDefinition.new()
	free.id = &"free_jet"
	free.display_name = "AVION NON ACHETABLE"
	free.flight_profile = base.flight_profile
	var cat := AircraftCatalog.new()
	var list: Array[AircraftDefinition] = [base, second, free]
	cat.aircraft = list
	return cat


func _test_unlock_and_locked_selection() -> void:
	var s := ProgressionService.new(PlayerData.create_default("f16"), _fake_catalog(), _missions(), _eco())
	_expect(not s.is_unlocked(&"test_jet"), "second avion verrouillé au départ")
	_expect(not s.select_aircraft(&"test_jet") and s.data.selected_aircraft == "f16", "sélection d'un avion verrouillé refusée")
	_expect(s.unlock_aircraft(&"test_jet") == ProgressionService.UnlockResult.INSUFFICIENT and not s.is_unlocked(&"test_jet"),
		"déblocage sans crédits refusé")
	_expect(s.unlock_aircraft(&"free_jet") == ProgressionService.UnlockResult.NOT_PURCHASABLE, "avion sans prix : non achetable")
	_expect(s.unlock_aircraft(&"nope") == ProgressionService.UnlockResult.UNKNOWN, "déblocage d'un avion inconnu refusé")
	s.inventory.add(600)
	_expect(s.unlock_aircraft(&"test_jet") == ProgressionService.UnlockResult.OK and s.is_unlocked(&"test_jet")
		and s.inventory.credits() == 100, "déblocage payé : 600 - 500 = 100")
	_expect(s.unlock_aircraft(&"test_jet") == ProgressionService.UnlockResult.ALREADY_UNLOCKED and s.inventory.credits() == 100,
		"second déblocage : refusé, aucun débit")
	_expect(s.select_aircraft(&"test_jet") and s.data.selected_aircraft == "test_jet", "avion débloqué sélectionnable")
	_expect(s.purchase_upgrade(&"test_jet", &"engine") == ProgressionService.UpgradeResult.UNKNOWN, "avion sans moteur : amélioration inconnue")
	var bad: PlayerData = PlayerData.create_default("f16")
	bad.selected_aircraft = "test_jet"
	var s2 := ProgressionService.new(bad, _fake_catalog(), _missions(), _eco())
	_expect(s2.data.selected_aircraft == "f16", "sélection invalide au chargement : retour à l'avion par défaut")


# --- Amélioration du moteur ---------------------------------------------------------------

func _test_engine_upgrade() -> void:
	var s: ProgressionService = _new_service()
	var up: UpgradeDefinition = s.selected_aircraft().find_upgrade(&"engine")
	_expect(up != null and up.is_valid() and up.max_level == 10, "moteur : 10 niveaux, coûts complets")
	_expect(up.credit_costs.size() == 10 and up.material_costs.size() == 10, "dix coûts de crédits et dix coûts de matériaux")
	_expect(s.upgrade_level(&"f16", &"engine") == 0 and s.stat_value(&"f16", &"speed") == 55, "niveau 0 : vitesse 55/100")
	_expect(s.purchase_upgrade(&"f16", &"engine") == ProgressionService.UpgradeResult.INSUFFICIENT
		and s.upgrade_level(&"f16", &"engine") == 0, "amélioration sans ressources refusée")
	s.inventory.add(100, {})
	_expect(s.purchase_upgrade(&"f16", &"engine") == ProgressionService.UpgradeResult.INSUFFICIENT and s.inventory.credits() == 100,
		"crédits suffisants mais pas de turbine : refusée, aucun débit")
	s.inventory.add(1000, {"turbine": 5})
	var credits_before: int = s.inventory.credits()
	var cost: Dictionary = s.next_upgrade_cost(&"f16", &"engine")
	_expect(cost == {"credits": 100, "materials": {"turbine": 1}}, "coût du niveau 1 : 100 crédits + 1 turbine")
	_expect(s.purchase_upgrade(&"f16", &"engine") == ProgressionService.UpgradeResult.OK, "amélioration niveau 1 réussie")
	_expect(s.upgrade_level(&"f16", &"engine") == 1 and s.inventory.credits() == credits_before - 100
		and s.inventory.material(&"turbine") == 4, "niveau 1 : crédits et turbine débités exactement")
	_expect(s.stat_value(&"f16", &"speed") == 57, "statistique vitesse mise à jour : 57/100")
	var profile: AircraftFlightProfile = s.build_flight_profile(&"f16")
	_expect(_near(profile.forward_speed, 41.2), "profil de vol : 40 × 1,03 = 41,2 m/s (%.3f)" % profile.forward_speed)
	_expect((load(FLIGHT_PROFILE) as AircraftFlightProfile).forward_speed == 40.0, "ressource de base non modifiée par l'amélioration")
	_expect(profile.turn_rate_degrees == 70.0 and profile.max_climb_degrees == 70.0, "autres réglages de pilotage inchangés")


func _test_engine_limits() -> void:
	var s: ProgressionService = _new_service()
	s.inventory.add(1000000, {"turbine": 1000})
	var spent_credits: int = 0
	var spent_turbines: int = 0
	var up: UpgradeDefinition = s.selected_aircraft().find_upgrade(&"engine")
	for level: int in 10:
		spent_credits += up.credit_costs[level]
		spent_turbines += up.material_costs[level]
		_expect(s.purchase_upgrade(&"f16", &"engine") == ProgressionService.UpgradeResult.OK, "niveau %d acheté" % (level + 1))
	_expect(s.upgrade_level(&"f16", &"engine") == 10, "niveau 10 atteint")
	_expect(s.inventory.credits() == 1000000 - spent_credits and s.inventory.material(&"turbine") == 1000 - spent_turbines,
		"coût cumulé exact : %d crédits, %d turbines" % [spent_credits, spent_turbines])
	var credits_at_max: int = s.inventory.credits()
	_expect(s.purchase_upgrade(&"f16", &"engine") == ProgressionService.UpgradeResult.MAX_LEVEL, "11e niveau refusé")
	_expect(s.upgrade_level(&"f16", &"engine") == 10 and s.inventory.credits() == credits_at_max, "niveau 10 conservé, aucun débit")
	_expect(s.next_upgrade_cost(&"f16", &"engine").is_empty(), "plus de coût au niveau maximal")
	_expect(s.stat_value(&"f16", &"speed") == 75 and _near(s.build_flight_profile(&"f16").forward_speed, 52.0),
		"niveau 10 : vitesse 75/100, 52 m/s")
	_expect(s.purchase_upgrade(&"f16", &"inconnue") == ProgressionService.UpgradeResult.UNKNOWN, "amélioration inconnue refusée")
	var d: PlayerData = PlayerData.create_default("f16")
	d.upgrades = {"f16": {"engine": 99}}
	var s2 := ProgressionService.new(d, _aircraft(), _missions(), _eco())
	_expect(s2.upgrade_level(&"f16", &"engine") == 10, "niveau 99 en sauvegarde : borné à 10")
	var coarse: PlayerData = PlayerData.create_default("f16")
	coarse.upgrades = {"f16": {"engine": -4, "fantome": 3}, "avion_fantome": {"engine": 2}}
	var s3 := ProgressionService.new(coarse, _aircraft(), _missions(), _eco())
	_expect(s3.upgrade_level(&"f16", &"engine") == 0 and not coarse.upgrades.has("avion_fantome")
		and not (coarse.upgrades["f16"] as Dictionary).has("fantome"), "niveau négatif, amélioration et avion inconnus : assainis")


# --- Fin de partie et récompenses ----------------------------------------------------------

func _test_apply_run_result() -> void:
	var s: ProgressionService = _new_service()
	var r: Dictionary = s.apply_run_result(_result("run-a", 75.0, 640))
	_expect(not r["duplicate"] and r["credits"] == 100 and r["materials"] == {"turbine": 1},
		"partie de 75 s : 100 crédits + 1 turbine")
	_expect(s.inventory.credits() == 100 and s.inventory.material(&"turbine") == 1, "inventaire crédité du reçu exact")
	_expect(s.data.best_score == 640 and _near(s.data.best_time, 75.0) and s.data.runs_played == 1, "records et compteur de parties")
	_expect(s.data.pilot_xp == 640 and r["xp"] == 640 and r["new_best"], "XP = score, nouveau record")
	var r2: Dictionary = s.apply_run_result(_result("run-b", 20.0, 200))
	_expect(r2["credits"] == 50 and not r2["new_best"] and s.data.best_score == 640 and s.inventory.credits() == 150,
		"partie courte : 50 crédits, record inchangé")
	var r3: Dictionary = s.apply_run_result(_result("run-c", 5.0, 40))
	_expect(r3["credits"] == 0 and s.inventory.credits() == 150, "partie trop courte : aucune récompense")
	var r4: Dictionary = s.apply_run_result(_result("run-d", 130.0, 1500))
	_expect(r4["credits"] == 150 and r4["materials"] == {"turbine": 2} and r4["level_up"] and r4["pilot_level"] == 3,
		"partie longue : 150 crédits + 2 turbines, niveau pilote 3 (obtenu %d)" % r4["pilot_level"])
	_expect(s.inventory.credits() == 300 and s.inventory.material(&"turbine") == 4, "total cumulé exact")


func _test_single_reward_per_run() -> void:
	var s: ProgressionService = _new_service()
	var res: Dictionary = _result("run-unique", 95.0, 800, "survive_90s", "completed")
	var first: Dictionary = s.apply_run_result(res)
	var credits_after: int = s.inventory.credits()
	var second: Dictionary = s.apply_run_result(res)
	_expect(not first["duplicate"] and second["duplicate"] and second["credits"] == 0, "même partie recréditée : doublon détecté")
	_expect(s.inventory.credits() == credits_after and s.data.runs_played == 1, "aucune seconde récompense, compteur inchangé")
	_expect(s.apply_run_result(_result("", 100.0))["duplicate"], "résultat sans run_id : refusé")
	_expect(s.apply_run_result({})["duplicate"] and s.inventory.credits() == credits_after, "résultat vide : refusé sans effet")
	var s2 := ProgressionService.new(PlayerData.from_dict(s.data.to_dict(), "f16"), _aircraft(), _missions(), _eco())
	_expect(s2.apply_run_result(res)["duplicate"], "après rechargement : la dernière partie reste refusée")


func _test_mission_paid_once() -> void:
	var s: ProgressionService = _new_service()
	var ok: Dictionary = s.apply_run_result(_result("m1", 95.0, 900, "survive_90s", "completed"))
	_expect(ok["mission_first_completion"] and ok["mission_credits"] == 150 and ok["credits"] == 100 + 150,
		"mission réussie : partie 100 + prime 150 = 250")
	_expect(ok["materials"] == {"turbine": 3}, "matériaux : 1 (partie) + 2 (mission)")
	_expect(s.is_mission_completed(&"survive_90s") and s.data.completed_missions == ["survive_90s"], "mission enregistrée terminée")
	var again: Dictionary = s.apply_run_result(_result("m2", 95.0, 900, "survive_90s", "completed"))
	_expect(not again["mission_first_completion"] and again["mission_credits"] == 0 and again["credits"] == 100,
		"seconde réussite : prime non reversée, partie payée normalement")
	_expect(s.data.completed_missions.size() == 1, "mission jamais enregistrée en double")
	var failed: Dictionary = s.apply_run_result(_result("m3", 40.0, 300, "fly_5km", "failed"))
	_expect(failed["mission_credits"] == 0 and not s.is_mission_completed(&"fly_5km") and failed["credits"] == 50,
		"mission échouée : aucune prime, partie payée, mission non terminée")
	var hard: Dictionary = s.apply_run_result(_result("m4", 130.0, 1200, "fly_5km", "completed"))
	_expect(hard["mission_credits"] == 300 and hard["credits"] == 150 + 300, "mission difficile : 300 de prime")
	var unknown: Dictionary = s.apply_run_result(_result("m5", 30.0, 100, "mission_fantome", "completed"))
	_expect(unknown["mission_credits"] == 0 and s.data.completed_missions.size() == 2, "mission inconnue : aucune prime")


# --- Sauvegarde ------------------------------------------------------------------------------

func _rich_service(path: String) -> ProgressionService:
	var s: ProgressionService = _new_service(path)
	s.inventory.add(5000, {"turbine": 20})
	s.purchase_upgrade(&"f16", &"engine")
	s.purchase_upgrade(&"f16", &"engine")
	s.apply_run_result(_result("rich-1", 130.0, 1500, "survive_90s", "completed"))
	s.data.settings["music_volume"] = 0.5
	return s


func _test_save_roundtrip_and_restart() -> void:
	_cleanup()
	var store := SaveStore.new(TEST_PATH, "f16")
	var s: ProgressionService = _rich_service(TEST_PATH)
	_expect(store.save(s.data), "sauvegarde écrite")
	var before: Dictionary = s.data.to_dict()
	# « Redémarrage » : tout est reconstruit depuis le fichier.
	var store2 := SaveStore.new(TEST_PATH, "f16")
	var loaded: PlayerData = store2.load_data()
	_expect(store2.last_status == SaveStore.LoadStatus.OK, "rechargement : statut OK")
	_expect(_same_dict(before, loaded.to_dict()), "progression restaurée intégralement")
	_expect(loaded.credits == s.data.credits and loaded.materials == s.data.materials
		and loaded.unlocked_aircraft == s.data.unlocked_aircraft and loaded.selected_aircraft == "f16"
		and loaded.completed_missions == ["survive_90s"] and loaded.best_score == 1500
		and loaded.pilot_xp == 1500 and loaded.settings.get("music_volume") == 0.5,
		"crédits, matériaux, avions, sélection, missions, records, XP, paramètres")
	var s2 := ProgressionService.new(loaded, _aircraft(), _missions(), _eco())
	_expect(s2.upgrade_level(&"f16", &"engine") == 2 and s2.stat_value(&"f16", &"speed") == 59, "niveau du moteur restauré, statistique recalculée")
	_expect(_near(s2.build_flight_profile(&"f16").forward_speed, 42.4), "vitesse améliorée restaurée : 42,4 m/s")
	_expect(s2.apply_run_result(_result("rich-1", 130.0, 1500, "survive_90s", "completed"))["duplicate"], "pas de re-récompense après redémarrage")


func _same_dict(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k: Variant in a:
		if not b.has(k):
			return false
		var x: Variant = a[k]
		var y: Variant = b[k]
		if x is Dictionary and y is Dictionary:
			if not _same_dict(x, y):
				return false
		elif (x is float or x is int) and (y is float or y is int):
			if not _near(float(x), float(y)):
				return false
		elif x != y:
			return false
	return true


func _test_save_absent() -> void:
	_cleanup()
	var store := SaveStore.new(TEST_PATH, "f16")
	var d: PlayerData = store.load_data()
	_expect(store.last_status == SaveStore.LoadStatus.NEW, "fichier absent : statut NEW")
	_expect(d.credits == 0 and d.unlocked_aircraft == ["f16"] and d.selected_aircraft == "f16" and d.materials.is_empty()
		and d.completed_missions.is_empty() and d.best_score == 0, "fichier absent : valeurs par défaut (F-16 débloqué)")
	_expect(not FileAccess.file_exists(TEST_PATH), "le chargement n'écrit rien")


func _test_save_corrupt_and_backup() -> void:
	_cleanup()
	var store := SaveStore.new(TEST_PATH, "f16")
	var s: ProgressionService = _new_service(TEST_PATH)
	s.inventory.add(111)
	store.save(s.data)
	s.inventory.add(222)
	store.save(s.data)
	_expect(FileAccess.file_exists(TEST_PATH + ".bak"), "ancienne sauvegarde conservée en .bak")
	_write(TEST_PATH, "{ ceci n'est pas du JSON")
	var st := SaveStore.new(TEST_PATH, "f16")
	var d: PlayerData = st.load_data()
	_expect(st.last_status == SaveStore.LoadStatus.RECOVERED_FROM_BACKUP and d.credits == 111,
		"fichier principal corrompu : reprise depuis .bak (111 crédits)")
	_expect(FileAccess.file_exists(TEST_PATH + ".corrupt"), "fichier corrompu conservé en .corrupt (jamais perdu)")
	_write(TEST_PATH + ".bak", "")
	var st2 := SaveStore.new(TEST_PATH, "f16")
	var d2: PlayerData = st2.load_data()
	_expect(st2.last_status == SaveStore.LoadStatus.RESET_AFTER_CORRUPTION and d2.credits == 0 and d2.selected_aircraft == "f16",
		"principal et secours illisibles : valeurs par défaut, statut RESET")
	for text: String in ["", "[]", "42", "null", "{\"credits\": 50}", "{\"version\": \"x\"}", "{\"version\": 0}"]:
		_write(TEST_PATH, text)
		if FileAccess.file_exists(TEST_PATH + ".bak"):
			DirAccess.remove_absolute(TEST_PATH + ".bak")
		var st3 := SaveStore.new(TEST_PATH, "f16")
		var d3: PlayerData = st3.load_data()
		_expect(st3.last_status == SaveStore.LoadStatus.RESET_AFTER_CORRUPTION and d3.credits == 0,
			"contenu invalide « %s » : valeurs par défaut sans plantage" % text)
	_cleanup()
	var s4: ProgressionService = _new_service(TEST_PATH)
	s4.inventory.add(777)
	_write(TEST_PATH + ".tmp", JSON.stringify(s4.data.to_dict()))
	var st4 := SaveStore.new(TEST_PATH, "f16")
	_expect(st4.load_data().credits == 777 and st4.last_status == SaveStore.LoadStatus.RECOVERED_FROM_BACKUP,
		"coupure pendant l'écriture : fichier temporaire complet récupéré")
	_cleanup()
	_write(TEST_PATH + ".tmp", "{\"version\": 1, \"credits\": 5")
	_expect(SaveStore.new(TEST_PATH, "f16").load_data().credits == 0, "temporaire tronqué : ignoré")


func _test_save_sanitizing() -> void:
	var hostile: Dictionary = {
		"version": 1, "credits": -50, "materials": {"turbine": "beaucoup", "alliage": -3, "ok": 4.0, 7: 1},
		"unlocked_aircraft": ["mig29", 5, "", "mig29", null], "selected_aircraft": "mig29",
		"upgrades": {"f16": {"engine": "x", "autre": 3.7}, "x": 5}, "completed_missions": ["a", "a", 3],
		"best_score": "NaN", "best_time": -1.0, "best_distance": INF, "runs_played": 2.9,
		"pilot_xp": [], "last_rewarded_run_id": 12, "settings": "oups", "champ_inconnu": {"a": 1},
	}
	var d: PlayerData = PlayerData.from_dict(hostile, "f16")
	_expect(d.credits == 0 and d.best_score == 0 and d.best_time == 0.0 and d.pilot_xp == 0, "nombres invalides : ramenés à 0")
	_expect(d.best_distance == 0.0 and d.runs_played == 2, "infini rejeté, flottant tronqué en entier")
	_expect(d.materials == {"turbine": 0, "alliage": 0, "ok": 4}, "matériaux assainis : texte et négatif -> 0")
	_expect(d.unlocked_aircraft == ["f16", "mig29"] and d.selected_aircraft == "mig29", "avions : non-textes et doublons retirés, F-16 toujours présent")
	_expect(d.completed_missions == ["a"], "missions : doublons et non-textes retirés")
	_expect(d.last_rewarded_run_id == "" and d.settings.is_empty(), "types incorrects : identifiant vide, paramètres vides")
	_expect(d.upgrades == {"f16": {"engine": 0, "autre": 3}}, "améliorations assainies")
	var again: PlayerData = PlayerData.from_dict(d.to_dict(), "f16")
	_expect(_same_dict(again.to_dict(), d.to_dict()), "données assainies : aller-retour stable")


func _migrate_credits(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["credits"] = int(out.get("coins", 0))
	out.erase("coins")
	return out


func _migrate_score(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	out["best_score"] = int(out.get("best_score", 0)) + 1
	return out


func _test_save_versions_and_migration() -> void:
	_cleanup()
	var newer: Dictionary = {"version": 99, "credits": 321, "futur": {"x": 1}}
	_write(TEST_PATH, JSON.stringify(newer))
	var st := SaveStore.new(TEST_PATH, "f16")
	var d: PlayerData = st.load_data()
	_expect(st.last_status == SaveStore.LoadStatus.FROM_NEWER_VERSION and d.credits == 321,
		"version future : lue avec les champs connus (321 crédits)")
	_expect(FileAccess.file_exists(TEST_PATH + ".newer"), "version future : copie conservée en .newer avant tout écrasement")
	_expect(d.to_dict()["version"] == PlayerData.CURRENT_VERSION, "réécriture au format courant")
	var steps: Dictionary = {1: Callable(self, "_migrate_credits"), 2: Callable(self, "_migrate_score")}
	var migrated: Dictionary = PlayerData.migrate({"version": 1, "coins": 88, "best_score": 4}, 3, steps)
	_expect(migrated.get("credits") == 88 and migrated.get("best_score") == 5 and migrated.get("version") == 3
		and not migrated.has("coins"), "migration v1 -> v3 : champs transformés dans l'ordre, version à jour")
	_expect(PlayerData.migrate({"version": 1}, 3, {1: Callable(self, "_migrate_credits")}).is_empty(),
		"étape de migration manquante : fichier refusé")
	_expect(PlayerData.migrate({"credits": 5}).is_empty() and PlayerData.migrate({"version": 0}).is_empty(), "version absente ou nulle : refusée")
	_expect(PlayerData.migrate({"version": 1, "credits": 9}).get("credits") == 9, "version courante : inchangée")
	var keys: Array = PlayerData.create_default("f16").to_dict().keys()
	_expect(keys.has("version") and keys.has("credits") and keys.has("materials") and keys.has("unlocked_aircraft")
		and keys.has("selected_aircraft") and keys.has("upgrades") and keys.has("completed_missions")
		and keys.has("best_score") and keys.has("settings") and keys.has("pilot_xp"), "format sauvegardé : tous les champs requis")
	_cleanup()


func _test_save_failure() -> void:
	var store := SaveStore.new("user://dossier_inexistant_xyz/save.json", "f16")
	_expect(not store.save(PlayerData.create_default("f16")), "écriture impossible : retourne false sans planter")


func _test_save_after_transactions() -> void:
	_cleanup()
	var s: ProgressionService = _new_service(TEST_PATH)
	s.apply_run_result(_result("t1", 70.0, 500))
	var on_disk: PlayerData = SaveStore.new(TEST_PATH, "f16").load_data()
	_expect(on_disk.credits == 100 and on_disk.runs_played == 1 and on_disk.last_rewarded_run_id == "t1",
		"récompense de fin de partie sauvegardée immédiatement")
	s.inventory.add(500, {"turbine": 3})
	s.purchase_upgrade(&"f16", &"engine")
	on_disk = SaveStore.new(TEST_PATH, "f16").load_data()
	_expect((on_disk.upgrades["f16"] as Dictionary)["engine"] == 1 and on_disk.credits == 100 + 500 - 100,
		"amélioration sauvegardée immédiatement, crédits débités sur disque")
	var d := PlayerData.create_default("f16")
	var store := SaveStore.new(TEST_PATH, "f16")
	var s2 := ProgressionService.new(d, _fake_catalog(), _missions(), _eco(), func() -> bool: return store.save(d))
	s2.inventory.add(600)
	s2.unlock_aircraft(&"test_jet")
	s2.select_aircraft(&"test_jet")
	on_disk = SaveStore.new(TEST_PATH, "f16").load_data()
	_expect(on_disk.unlocked_aircraft.has("test_jet") and on_disk.selected_aircraft == "test_jet",
		"déblocage et sélection sauvegardés immédiatement")
