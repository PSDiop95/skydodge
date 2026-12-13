extends SceneTree
## Tests headless Phase 6 (scènes) : missions dans la boucle de Survie, récompenses,
## et parcours complet Menu -> Hangar -> Partie -> Résultats -> Récompenses ->
## Amélioration -> Nouvelle partie, puis redémarrage.
##   Godot --headless --path . --script res://tests/progression/phase6_flow_tests.gd

const BOOT_SCENE: String = "res://scenes/main/boot.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"
const TEST_PATH: String = "user://test_flow_save.json"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_fresh_progression()
	await _test_mission_runs()
	await _test_full_journey()
	_cleanup()
	print("PHASE6_FLOW: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _cleanup() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".corrupt", ".newer"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func _fresh_progression() -> void:
	_cleanup()
	var save: Node = root.get_node("SaveManager")
	save.configure(TEST_PATH)
	root.get_node("ProgressionManager").reload()
	root.get_node("ProgressionManager").pending_mission_id = &""


func _service() -> ProgressionService:
	return root.get_node("ProgressionManager").service


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


## Charge la scène de Survie avec la mission demandée ("" = Survie libre).
func _start_level(mission_id: StringName) -> Node:
	root.get_node("ProgressionManager").pending_mission_id = mission_id
	var gm: Node = root.get_node("GameManager")
	gm.current_state = gm.State.MAIN_MENU
	var scene: Node = (load(SURVIVAL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(3)
	return scene


func _drop(scene: Node) -> void:
	root.remove_child(scene)
	scene.free()
	paused = false


# --- Missions dans la boucle de jeu -------------------------------------------------

func _test_mission_runs() -> void:
	# Survie : l'objectif atteint termine la partie en réussite.
	var scene: Node = await _start_level(&"survive_90s")
	var session: SurvivalSession = scene.get_node("SurvivalSession")
	var results: ResultsScreen = scene.get_node("ResultsScreen")
	var ended: Array = []
	session.run_ended.connect(func(r: Dictionary) -> void: ended.append(r))
	_expect(session.mission != null and session.mission.id == &"survive_90s" and session.mission_tracker != null,
		"mission choisie au hangar transmise à la session")
	var run_a: String = session.run_id
	session.step(60.0)
	_expect(session.phase == SurvivalSession.Phase.RUNNING and session.mission_tracker.status == MissionTracker.Status.ACTIVE,
		"60 s : mission encore active")
	var credits_before: int = _service().inventory.credits()
	session.step(31.0)
	_expect(session.phase == SurvivalSession.Phase.ENDING and session.result["mission_status"] == "completed"
		and session.result["outcome"] == "mission_completed", "91 s : mission réussie, partie terminée")
	session.step(0.02)
	_expect(ended.size() == 1 and session.phase == SurvivalSession.Phase.ENDED, "résultat émis une seule fois")
	_expect(results.visible and results.shown["mission_status"] == "completed", "écran de résultats affiché")
	_expect(_service().inventory.credits() == credits_before + 250, "récompense créditée : 100 (partie) + 150 (prime)")
	var gm: Node = root.get_node("GameManager")
	_expect(gm.current_state == gm.State.RESULTS, "état RESULTS")
	session.step(5.0)
	_expect(ended.size() == 1 and _service().inventory.credits() == credits_before + 250, "aucune seconde récompense en continuant à avancer")
	# Rejouer : nouvelle partie, mission réinitialisée.
	scene.restart_run()
	_expect(session.run_id != run_a and session.mission_tracker.status == MissionTracker.Status.ACTIVE
		and session.mission_tracker.time == 0.0 and session.phase == SurvivalSession.Phase.RUNNING,
		"rejouer : nouveau run_id, mission remise à zéro")
	_drop(scene)

	# Missiles : seuls les missiles comptent, pas les drones.
	scene = await _start_level(&"avoid_6_missiles")
	session = scene.get_node("SurvivalSession")
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	for i: int in 3:
		var drone: Threat = tm.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -200), Vector3.BACK)
		drone.expired.emit(drone)
	_expect(session.missiles_avoided == 0 and session.mission_tracker.missiles_avoided == 0, "drones évités : ne comptent pas")
	for i: int in 5:
		var m: Threat = tm.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(0, 0, -250), Vector3.BACK)
		m.expired.emit(m)
	_expect(session.missiles_avoided == 5 and session.phase == SurvivalSession.Phase.RUNNING, "5 missiles évités : mission active")
	var sam: Threat = tm.spawn(ThreatManager.Type.SURFACE_TO_AIR, a.global_position + Vector3(0, 0, -250), Vector3.BACK)
	scene.get_node("PlayerAircraft/Health").impact_avoided.emit(sam)
	_expect(session.phase == SurvivalSession.Phase.ENDING and session.result["mission_status"] == "completed"
		and session.result["missiles_avoided"] == 6, "6e missile (sol-air esquivé) : mission réussie")
	var impacted: Threat = tm.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(0, 0, -250), Vector3.BACK)
	impacted.impacted.emit(impacted)
	impacted.expired.emit(impacted)
	_expect(session.result["missiles_avoided"] == 6, "un missile qui touche n'est pas compté")
	_drop(scene)

	# Distance : trajet réel.
	scene = await _start_level(&"fly_5km")
	session = scene.get_node("SurvivalSession")
	a = scene.get_node("PlayerAircraft")
	a.set_process(false)
	var start: Vector3 = a.global_position
	a.global_position = start + Vector3(4900.0, 0, 0)
	session.step(0.1)
	_expect(session.phase == SurvivalSession.Phase.RUNNING, "4 900 m : mission active")
	a.global_position = start + Vector3(5100.0, 0, 0)
	session.step(0.1)
	_expect(session.phase == SurvivalSession.Phase.ENDING and session.result["mission_status"] == "completed",
		"5 000 m parcourus : mission réussie")
	_drop(scene)

	# Échec : destruction avant l'objectif ; aucune prime.
	scene = await _start_level(&"survive_90s")
	session = scene.get_node("SurvivalSession")
	var health: AircraftHealth = scene.get_node("PlayerAircraft/Health")
	session.step(30.0)
	var before: int = _service().inventory.credits()
	health.apply_damage(1000.0)
	_expect(session.result["mission_status"] == "failed" and session.result["outcome"] == "destroyed", "destruction : mission échouée")
	session.step(2.0)
	var done_before: bool = _service().is_mission_completed(&"survive_90s")
	_expect(_service().inventory.credits() == before + 50, "échec : seulement la récompense de partie (30 s = 50)")
	_expect(scene.get_node("ResultsScreen").shown["mission_status"] == "failed", "résultats : mission échouée")
	_expect(done_before, "mission précédemment réussie : toujours enregistrée")
	_drop(scene)
	await _frames(2)

	# Survie libre : aucune mission, aucune prime.
	scene = await _start_level(&"")
	session = scene.get_node("SurvivalSession")
	_expect(session.mission == null and session.mission_tracker == null, "survie libre : pas de mission")
	scene.get_node("PlayerAircraft/Health").apply_damage(1000.0)
	_expect(session.result["mission_status"] == "none" and session.result["mission_id"] == "", "résultat sans mission")
	_drop(scene)
	await _frames(2)


# --- Parcours complet ------------------------------------------------------------------

func _find_button(node: Node, text_start: String) -> Button:
	if node is Button and (node as Button).text.begins_with(text_start):
		return node
	for child: Node in node.get_children():
		var found: Button = _find_button(child, text_start)
		if found != null:
			return found
	return null


func _test_full_journey() -> void:
	_fresh_progression()
	var gm: Node = root.get_node("GameManager")
	gm.current_state = gm.State.BOOT
	var pm: Node = root.get_node("ProgressionManager")

	# Menu -> Hangar
	var boot: Node = (load(BOOT_SCENE) as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
	await _frames(2)
	boot.get_node("%HangarButton").pressed.emit()
	await _frames(6)
	var hangar: Node = current_scene
	_expect(hangar != null and hangar.name == "Hangar", "menu -> hangar : scène du hangar chargée")
	var ui: HangarUi = hangar.ui
	_expect(gm.current_state == gm.State.HANGAR, "état HANGAR")
	_expect(_find_button(ui, "F-16 FIGHTING FALCON") != null and ui._credits_label.text == "CRÉDITS  0",
		"hangar : F-16 actif et crédits réels (0)")
	_expect(ui._stat_values[&"speed"].text == "55" and ui._name_label.text.begins_with("F-16"),
		"hangar : nom et statistiques réels du F-16")
	_expect(ui._upgrade_button.disabled, "sans ressources : amélioration désactivée")
	_expect(not hangar.get_node("Pivot/Model").get_children().is_empty(), "modèle 3D du F-16 présent")

	# Choix de la mission et lancement
	var mission_button: Button = _find_button(ui, "TENIR 90")
	mission_button.pressed.emit()
	_expect(ui.chosen_mission == &"survive_90s", "mission choisie dans le hangar")
	ui._play_button.pressed.emit()
	await _frames(6)
	var level: Node = current_scene
	_expect(level != null and level.name == "SurvivalLevel" and gm.current_state == gm.State.PLAYING,
		"hangar -> partie : niveau chargé, état PLAYING")
	var session: SurvivalSession = level.get_node("SurvivalSession")
	var hud: SurvivalHud = level.get_node("SurvivalHudLayer/SurvivalHud")
	_expect(session.mission.id == &"survive_90s" and level.get_node("PlayerAircraft").profile.forward_speed == 40.0,
		"mission active, F-16 niveau moteur 0 : 40 m/s")
	hud.refresh()
	var mission_label: Label = hud.get_node("%MissionLabel")
	_expect(mission_label.visible and "TENIR 90" in mission_label.text, "HUD : objectif de mission affiché")

	# Partie -> Résultats -> Récompenses
	session.step(95.0)
	session.step(0.02)
	var results: ResultsScreen = level.get_node("ResultsScreen")
	_expect(gm.current_state == gm.State.RESULTS and results.visible, "partie terminée : résultats affichés")
	_expect(results.shown_receipt["credits"] == 250 and results.shown_receipt["materials"] == {"turbine": 3},
		"reçu : 250 crédits, 3 turbines")
	_expect(results._reward_label.text == "+250 crédits   +3 turbines", "récompenses affichées : « %s »" % results._reward_label.text)
	_expect(results._title.text == "MISSION RÉUSSIE", "titre : mission réussie")
	var disk: PlayerData = SaveStore.new(TEST_PATH, "f16").load_data()
	_expect(disk.credits == 250 and disk.completed_missions == ["survive_90s"], "sauvegarde sur disque dès la fin de partie")

	# Résultats -> Hangar
	results.hangar_button.pressed.emit()
	await _frames(6)
	hangar = current_scene
	ui = hangar.ui
	_expect(hangar.name == "Hangar" and gm.current_state == gm.State.HANGAR, "résultats -> hangar")
	_expect(ui._credits_label.text == "CRÉDITS  250" and ui._materials_label.text.ends_with("3"),
		"hangar : 250 crédits et 3 turbines affichés")
	_expect(_find_button(ui, "TENIR 90").text.contains("TERMINÉE"), "mission marquée terminée")

	# Amélioration
	_expect(not ui._upgrade_button.disabled, "amélioration du moteur disponible")
	ui._upgrade_button.pressed.emit()
	_expect(pm.service.upgrade_level(&"f16", &"engine") == 1, "moteur niveau 1")
	_expect(ui._credits_label.text == "CRÉDITS  150" and ui._stat_values[&"speed"].text == "57"
		and ui._upgrade_title.text.contains("NIV 1 / 10"), "fiche actualisée : 150 crédits, vitesse 57, niveau 1")
	_expect(SaveStore.new(TEST_PATH, "f16").load_data().credits == 150, "amélioration sauvegardée sur disque")

	# Nouvelle partie (Survie libre) avec l'avion amélioré
	_find_button(ui, "SURVIE LIBRE").pressed.emit()
	ui._play_button.pressed.emit()
	await _frames(6)
	level = current_scene
	session = level.get_node("SurvivalSession")
	var aircraft: PlayerAircraft = level.get_node("PlayerAircraft")
	_expect(session.mission == null and absf(aircraft.profile.forward_speed - 41.2) < 0.001
		and absf(aircraft.speed - 41.2) < 0.001, "nouvelle partie : moteur amélioré appliqué (41,2 m/s)")
	_expect((load("res://resources/aircraft/f16_flight_profile.tres") as AircraftFlightProfile).forward_speed == 40.0,
		"ressource de base inchangée")
	session.step(80.0)
	level.get_node("PlayerAircraft/Health").apply_damage(1000.0)
	session.step(2.0)
	_expect(pm.service.inventory.credits() == 150 + 100, "seconde partie (80 s) : +100 crédits")
	_expect(level.get_node("ResultsScreen")._title.text == "AVION DÉTRUIT", "titre : avion détruit")

	# Redémarrage complet depuis le disque
	var snapshot: Dictionary = pm.service.data.to_dict()
	root.get_node("SaveManager").configure(TEST_PATH)
	pm.reload()
	_expect(pm.service.inventory.credits() == 250 and pm.service.upgrade_level(&"f16", &"engine") == 1
		and pm.service.is_mission_completed(&"survive_90s") and pm.service.data.selected_aircraft == "f16",
		"redémarrage : progression intégralement restaurée")
	_expect(snapshot["credits"] == 250 and pm.service.data.runs_played == 2, "2 parties comptées")
	current_scene.queue_free()
	await _frames(2)
