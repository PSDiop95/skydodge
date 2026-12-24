extends SceneTree
## Tests headless de la V2 : style, furtivité, médailles, contrat du jour, flotte, livrées,
## anciennes sauvegardes, écoute, filature, frappe finale et équipement appliqué en vol.
##   Godot --headless --path . --script res://tests/gameplay/v2_tests.gd

const TEST_PATH := "user://test_v2.json"
const DAY := "2026-12-24"
const NEXT_DAY := "2026-12-25"

var checks := 0
var failures := 0
var pm: Node


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	root.get_node("SaveManager").configure(TEST_PATH)
	root.get_node("SaveManager").store.delete_all()
	root.get_node("SaveManager").configure(TEST_PATH)
	pm = root.get_node("ProgressionManager")
	pm.reload()
	_test_style()
	_test_daily_contract()
	_test_daily_streak()
	_test_medals_and_fleet()
	_test_liveries_and_settings()
	_test_old_save()
	_test_courier()
	await _test_sentinel()
	await _test_routes()
	await _test_listen()
	await _test_tail()
	await _test_zenith()
	await _test_loadout()
	root.get_node("SaveManager").store.delete_all()
	print("V2: %d vérifications, %d échecs" % [checks, failures])
	quit(int(failures > 0))


func _service() -> ProgressionService:
	return ProgressionService.new(PlayerData.create_default("f16"), pm.service.aircraft_catalog, pm.service.mission_catalog, pm.service.economy)


func _result(id: String, mission: String, medals: int, day: String = "", status: String = "completed") -> Dictionary:
	return {"run_id": id, "time": 60.0, "score": 100, "distance": 1000.0, "mission_id": mission,
		"mission_status": status, "medals": medals, "daily_day": day}


## Relit vraiment le fichier : ProgressionManager.reload() seul garde les données en mémoire.
func _reread() -> void:
	root.get_node("SaveManager").configure(TEST_PATH)
	pm.reload()


# --- Logique pure -------------------------------------------------------------

func _test_style() -> void:
	var p := StyleProfile.new()
	var meter := StyleMeter.new(p)
	check(meter.register(StyleMeter.Kind.NEAR_MISS) == p.near_miss_points, "premier frôlement sans multiplicateur")
	check(meter.register(StyleMeter.Kind.DODGE) == p.dodge_points * 2, "combo x2")
	for i in 10:
		meter.register(StyleMeter.Kind.SIGNAL)
	check(meter.combo == p.max_combo, "combo plafonné")
	meter.step(p.combo_window + 0.1)
	check(meter.combo == 1 and meter.best_combo == p.max_combo, "fenêtre fermée, meilleur combo gardé")
	meter.reset()
	check(meter.total == 0 and meter.best_combo == 1, "style remis à zéro")


func _test_daily_contract() -> void:
	check(DailyContract.previous_day("2027-01-01") == "2026-12-31", "veille au changement d'année")
	check(DailyContract.previous_day("2028-03-01") == "2028-02-29", "veille en année bissextile")
	var a := DailyContract.build(DAY)
	var b := DailyContract.build(DAY)
	check(a.title == b.title and a.objective == b.objective and a.signals == b.signals, "même date, même contrat")
	var seen: Dictionary = {}
	var day := "2027-12-31"
	var valid := true
	for i in 365:
		var m := DailyContract.build(day)
		seen["%s/%d" % [m.title, m.objective]] = true
		valid = valid and m.is_operation() and m.id == DailyContract.ID and m.time_limit > 0.0 and m.orders != "" \
			and not (m.objective == MissionDefinition.Objective.TAIL and (m.night or m.sentinels > 0))
		day = DailyContract.previous_day(day)
	check(valid, "365 contrats jouables")
	check(seen.size() > 30, "contrats variés (%d)" % seen.size())
	check((load("res://resources/missions/prisme.tres") as MissionDefinition).id == &"prisme", "dossier d'origine intact")


func _test_daily_streak() -> void:
	var s := _service()
	var eco := s.economy
	check(not s.is_daily_done(DAY) and s.next_streak(DAY) == 1, "premier contrat")
	s.apply_run_result(_result("d0", "", 0, DAY, "failed"))
	check(not s.is_daily_done(DAY), "un échec ne valide pas le contrat")
	var r := s.apply_run_result(_result("d1", "", 0, DAY))
	check(r["daily_credits"] == eco.daily_credits and s.data.daily_streak == 1, "prime du jour")
	r = s.apply_run_result(_result("d2", "", 0, DAY))
	check(r["daily_credits"] == 0 and s.data.daily_streak == 1, "prime versée une seule fois")
	r = s.apply_run_result(_result("d3", "", 0, NEXT_DAY))
	check(r["daily_credits"] == eco.daily_credits + eco.daily_streak_credits and s.data.daily_streak == 2, "série de deux jours")
	r = s.apply_run_result(_result("d4", "", 0, "2026-12-28"))
	check(s.data.daily_streak == 1 and s.data.daily_best_streak == 2, "série rompue, record gardé")
	s.data.daily_day = "2026-12-27"
	s.data.daily_streak = 90
	check(s.daily_reward("2026-12-28")["credits"] == eco.daily_credits + (eco.daily_streak_cap - 1) * eco.daily_streak_credits, "prime de série plafonnée")


func _test_medals_and_fleet() -> void:
	var s := _service()
	var r := s.apply_run_result(_result("m1", "prisme", 1))
	check(r["new_medals"] == 1 and s.medal_count() == 1, "première médaille")
	r = s.apply_run_result(_result("m2", "prisme", 5))
	check(r["new_medals"] == 4 and s.medals(&"prisme") == 5, "seule la médaille nouvelle est payée")
	r = s.apply_run_result(_result("m3", "prisme", 7, "", "failed"))
	check(s.medals(&"prisme") == 5, "aucune médaille en cas d'échec")
	r = s.apply_run_result(_result("m1", "sillage", 7))
	check(r["duplicate"] and s.medal_count() == 2, "partie déjà créditée ignorée")
	var fleet := s.aircraft_catalog.aircraft
	check(fleet.size() == 4, "quatre avions")
	for def: AircraftDefinition in fleet:
		check(def.model != null and not def.engines.is_empty() and def.upgrades.size() == 5 and def.specialty != "", "%s complet" % def.display_name)
	var raptor := s.aircraft_catalog.find(&"raptor")
	s.data.credits = 100000
	s.data.medals = {}
	check(s.unlock_aircraft(&"raptor") == ProgressionService.UnlockResult.NEED_MEDALS and s.data.credits == 100000, "médailles requises, rien de dépensé")
	for m: MissionDefinition in s.mission_catalog.campaign():
		s.data.medals[String(m.id)] = 7
	check(s.unlock_aircraft(&"raptor") == ProgressionService.UnlockResult.OK and s.data.credits == 100000 - raptor.unlock_cost_credits, "achat")
	check(s.unlock_aircraft(&"raptor") == ProgressionService.UnlockResult.ALREADY_UNLOCKED, "pas de double achat")
	s.data.credits = 0
	check(s.unlock_aircraft(&"blackbird") == ProgressionService.UnlockResult.INSUFFICIENT, "crédits insuffisants")
	check(s.next_goal(DAY) != "", "un prochain objectif est proposé")
	check(s.mission_catalog.campaign().size() == 8, "huit chapitres")


func _test_liveries_and_settings() -> void:
	var s := _service()
	check(s.livery(&"f16") == Livery.DEFAULT and not s.select_livery(&"f16", &"legende"), "livrée verrouillée par le niveau")
	s.data.pilot_xp = RewardCalculator.xp_for_level(s.economy, 14)
	check(s.select_livery(&"f16", &"legende") and s.livery(&"f16") == &"legende", "livrée gagnée")
	check(not s.select_livery(&"raptor", &"sable"), "pas de livrée sur un avion non possédé")
	check(not Livery.is_unlocked(&"inconnue", 99), "livrée inconnue refusée")
	s.set_setting("vibration", false)
	check(s.setting("vibration", true) == false and s.setting("absent", true) == true, "réglages et valeur par défaut")
	s.data.settings["vibration"] = "oui"
	check(s.setting("vibration", true) == true, "réglage de mauvais type ignoré")
	check(is_equal_approx(RewardCalculator.level_progress(s.economy, RewardCalculator.xp_for_level(s.economy, 3)), 0.0), "progression au seuil du niveau")


## Une sauvegarde d'avant la V2 garde tout et reçoit des valeurs neutres.
func _test_old_save() -> void:
	var raw: Dictionary = PlayerData.create_default("f16").to_dict()
	for key in ["medals", "daily_day", "daily_streak", "daily_best_streak", "liveries", "settings"]:
		raw.erase(key)
	raw["credits"] = 4321
	raw["completed_missions"] = ["prisme", "sillage"]
	raw["upgrades"] = {"f16": {"engine": 4}}
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	_reread()
	var s: ProgressionService = pm.service
	check(s.data.credits == 4321 and s.upgrade_level(&"f16", &"engine") == 4, "ancienne sauvegarde : ressources intactes")
	check(s.is_mission_completed(&"sillage") and s.data.daily_streak == 0 and s.data.settings.is_empty(), "ancienne sauvegarde : champs neutres")
	s.data.medals = {"prisme": 7}
	s.data.liveries = {"f16": "sable"}
	s.data.daily_day = DAY
	s.data.daily_streak = 3
	s.set_setting("slow_motion", false)
	_reread()
	s = pm.service
	check(s.medals(&"prisme") == 7 and s.data.daily_streak == 3 and s.setting("slow_motion", true) == false and s.data.liveries["f16"] == "sable", "aller-retour des champs V2")
	var broken := PlayerData.from_dict({"medals": {"prisme": 99, "x": "a"}, "daily_streak": -4, "liveries": [1], "settings": 3}, "f16")
	check(broken.medals["prisme"] <= 7 and broken.daily_streak == 0 and broken.liveries.is_empty() and broken.settings.is_empty(), "champs V2 abîmés assainis")
	_reread()


func _test_courier() -> void:
	var c := Courier.new()
	root.add_child(c)
	c.reset()
	var back := c.position - c.forward * 140.0
	check(c.is_shadowed_by(back, 55, 240) and not c.sees(back, 55), "dans son dos")
	check(not c.is_shadowed_by(c.position - c.forward * 30.0, 55, 240) and c.sees(c.position - c.forward * 30.0, 55), "trop près")
	check(not c.is_shadowed_by(c.position - c.forward * 400.0, 55, 240), "trop loin")
	check(c.sees(c.position + c.forward * 150.0, 55), "devant lui")
	c.free()


# --- Scènes -------------------------------------------------------------------

func _test_sentinel() -> void:
	var drone := Sentinel.new(200.0, 0.0, 1.0)
	root.add_child(drone)
	drone.reset()
	await process_frame
	check(drone.sees(drone.global_position + drone.beam_axis() * 80.0), "vu dans le faisceau")
	check(not drone.sees(drone.global_position + drone.beam_axis() * (Sentinel.RANGE + 10.0)), "hors de portée")
	check(not drone.sees(drone.global_position - drone.beam_axis() * 50.0), "hors du faisceau")
	drone.destroy()
	check(not drone.sees(drone.global_position + drone.beam_axis() * 80.0), "drone détruit aveugle")
	drone.free()


func _open(mission: MissionDefinition) -> Node:
	var gm := root.get_node("GameManager")
	gm.current_state = gm.State.MAIN_MENU
	pm.pending_mission_id = mission.id
	var scene: Node = load("res://scenes/gameplay/survival_level.tscn").instantiate()
	root.add_child(scene)
	return scene


func _close(scene: Node) -> void:
	scene.free()
	paused = false


## Chaque chapitre : signaux hors du décor, zones dégagées au départ, essai propre.
func _test_routes() -> void:
	for m: MissionDefinition in pm.service.mission_catalog.campaign():
		var scene := _open(m)
		await process_frame
		var op: IslandOperation = scene.operation
		op._process(0.0)
		check(not op.watch.detected and op.watch.exposure == 0.0, "%s : départ hors de vue" % m.title)
		check(op.grid.pickets.size() == m.pickets and op.grid.sentinels.size() == m.sentinels, "%s : dispositif complet" % m.title)
		if op.trail:
			var clear := true
			for p: Vector3 in op.trail.points:
				clear = clear and scene.scenery.hit_test(p, 4.0) == "" and p.y > 15.0
			check(clear and op.trail.points.size() == m.signals, "%s : signaux accessibles" % m.title)
			op.pilot.global_position = op.trail.points[0]
			var before: int = op.session.score()
			op.trail.step(0.0, op.pilot.global_position)
			check(op.trail.count == 1 and op.session.score() > before, "%s : signal capté et récompensé" % m.title)
			scene.restart_run()
			check(op.trail.count == 0, "%s : signaux remis en place" % m.title)
		_close(scene)


func _test_listen() -> void:
	var m: MissionDefinition = pm.service.mission_catalog.find(&"murmure")
	var scene := _open(m)
	await process_frame
	var op: IslandOperation = scene.operation
	op.pilot.global_position = op.target + Vector3(m.action_range + 60.0, 0, 0)
	op._step_shadowing(5.0)
	check(op.focus == 0.0, "écoute impossible de loin")
	op.pilot.global_position = op.target + Vector3(m.action_range * 0.9, 0, 0)
	op._step_shadowing(2.0)
	var far_gain: float = op.focus
	op.pilot.global_position = op.target + Vector3(m.action_range * 0.3, 0, 0)
	op._step_shadowing(2.0)
	check(op.focus - far_gain > far_gain * 1.3, "plus près, plus rapide")
	op._step_shadowing(30.0)
	check(op.session.mission_tracker.stage == 1, "transmission captée")
	check(op.medals() & 3 == 3, "objectif et fantôme")
	op._process(0.0)
	check(op.action.visible, "extraction affichée")
	op.watch.expose(5.0)
	check(op.medals() & 2 == 0, "fantôme perdu si repéré")
	op.session.mission_tracker.advance_operation(1)
	op.session.step(0.1)
	check(op.session.health.apply_damage(1000.0) == 0.0, "aucun dégât après la réussite")
	scene.restart_run()
	check(not op.action.visible and op.session.health.apply_damage(1.0) > 0.0, "nouvel essai propre")
	_close(scene)


func _test_tail() -> void:
	var m: MissionDefinition = pm.service.mission_catalog.find(&"ombre")
	var scene := _open(m)
	await process_frame
	var op: IslandOperation = scene.operation
	var c := op.courier
	check(c.is_shadowed_by(op.pilot.global_position, m.tail_min, m.tail_max), "départ derrière le courrier")
	op._step_shadowing(4.0)
	var gained: float = op.focus
	check(gained > 0.0, "filature en cours")
	op.pilot.global_position = c.position - c.forward * 500.0
	op._step_shadowing(4.0)
	check(op.focus < gained and op.focus > 0.0, "la filature se perd peu à peu")
	op._step_shadowing(IslandOperation.TRACE_GRACE)
	check(op.medals() & 4 == 0, "médaille de trace perdue")
	op.pilot.global_position = c.position + c.forward * 100.0
	for i in 20:
		op._step_watch(0.1)
	check(op.watch.detected and op.session.director.running, "vu par le courrier : riposte")
	_close(scene)


func _test_zenith() -> void:
	var m: MissionDefinition = pm.service.mission_catalog.find(&"zenith")
	var scene := _open(m)
	await process_frame
	var op: IslandOperation = scene.operation
	# Un doigt sans joystick : le toucher et la souris émulée ne comptent qu'une fois.
	var at: Vector2 = op.ir_button.get_global_rect().get_center()
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform() * at
		touch.pressed = down
		Input.parse_input_event(touch)
		await process_frame
	await process_frame
	check(op.infrared, "un appui tactile active l'IR une seule fois")
	op._set_ir(true)
	op.pilot.reset_orientation(op.target - op.pilot.forward() * 200.0, op.pilot.heading)
	op.camera.snap()
	op._process(m.focus_seconds + 0.1)
	check(op.focus >= 1.0, "tir verrouillé")
	op.execute()
	check(op.session.mission_tracker.stage == 1 and not op.radar_on and op.scenery.carrier.visible, "navire touché, toujours à flot")
	check(op.approach_clear and op.medals() & 2 == 2, "frappe sans être repéré")
	check(op.session.director.running, "riposte après la frappe")
	_close(scene)


func _test_loadout() -> void:
	var s: ProgressionService = pm.service
	var shared: AircraftFlightProfile = load("res://resources/aircraft/f16_flight_profile.tres")
	var speed: float = shared.forward_speed
	for def: AircraftDefinition in s.aircraft_catalog.aircraft:
		s.data.unlocked_aircraft.assign(["f16", String(def.id)])
		s.data.selected_aircraft = String(def.id)
		s.data.upgrades = {String(def.id): {"engine": 5, "armor": 5, "dispenser": 5, "coating": 5, "optics": 5}}
		var scene := _open(s.mission_catalog.find(&"prisme"))
		await process_frame
		var op: IslandOperation = scene.operation
		check(op.pilot.profile.forward_speed == s.build_flight_profile(def.id).forward_speed, "%s : vitesse en vol" % def.display_name)
		check(op.exposure_rate < def.exposure_rate({}) and op.focus_rate < def.focus_rate({}), "%s : revêtement et capteurs" % def.display_name)
		check(scene.get_node("PlayerAircraft/Visual/F16Placeholder").get_child_count() > 0, "%s : modèle affiché" % def.display_name)
		_close(scene)
	check(shared.forward_speed == speed, "profil partagé jamais modifié")
