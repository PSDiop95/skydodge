extends SceneTree

var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	root.get_node("SaveManager").configure("user://test_operations.json")
	var progression := root.get_node("ProgressionManager")
	progression.reload()
	var radar := preload("res://scripts/missions/radar_watch.gd").new()
	var config := load("res://resources/missions/prisme.tres") as MissionDefinition
	radar.step(3.5, 300, 100, false, false, config)
	check(is_equal_approx(radar.exposure, 0.5), "pression radar")
	radar.step(2.5, 300, 55, false, false, config)
	check(radar.exposure == 0, "retour au vol discret")
	radar.step(4, 300, 55, true, true, config)
	check(radar.exposure == 0, "relief")
	radar.step(4, 300, 55, true, false, config)
	check(radar.detected, "boost à basse altitude")
	for id in [&"prisme", &"sillage", &"eclipse", &"spectre", &"minuit"]:
		progression.pending_mission_id = id
		var gm := root.get_node("GameManager")
		gm.current_state = gm.State.MAIN_MENU
		var scene: Node = load("res://scenes/gameplay/survival_level.tscn").instantiate()
		root.add_child(scene)
		await process_frame
		var op: IslandOperation = scene.operation
		var run := op.session
		var tracker := run.mission_tracker
		var pilot := op.pilot
		check(not run.director.running and op.station.visible, "approche")
		op.execute()
		check(tracker.stage == 0 and op.action.disabled, "hors de portée")
		if id == &"eclipse":
			check(op.intel, "dossier de reconnaissance")
		if run.mission.track_carrier:
			var initial := op.target
			scene.scenery._process(1.0)
			op._process(0)
			check(op.target.distance_to(initial) > 3.9, "suivi de la cible mobile")
		var pos := op.target - pilot.forward() * 200
		var heading := pilot.heading
		pilot.reset_orientation(pos, heading + PI)
		op.camera.snap()
		op._process(2)
		check(op.focus == 0, "hors cadre")
		pilot.reset_orientation(pos, heading)
		op.camera.snap()
		op._process(0.1)
		check(op.action.disabled, "cadrage incomplet")
		if run.mission.track_carrier:
			op._process(3)
			check(op.action.disabled, "zoom requis")
		if op.photo:
			op.cycle_zoom()
			check(op.camera.optical_zoom == 2, "zoom double")
			op.cycle_zoom()
			check(op.camera.optical_zoom == 4, "zoom quadruple")
		check(op.ir_button.visible == run.mission.night, "commande IR réservée à la nuit")
		if run.mission.night:
			op._process(3.1)
			check(op.action.disabled, "IR requis")
			op.toggle_ir()
			check(op.infrared and scene.scenery.carrier.material_override != null, "thermique")
			op._process(3.1)
			op.toggle_ir()
			check(op.focus == 0 and scene.scenery.carrier.material_override == null, "perte du cadrage et restitution")
			op.toggle_ir()
		op._process(3.1)
		check(not op.action.disabled, "cible prête")
		paused = true
		op.execute()
		check(tracker.stage == 0, "pause")
		paused = false
		check(scene.scenery.hit_test(op.station.global_position + Vector3.UP * 46, 1) == "radar", "volume du radar")
		var touch := InputEventScreenTouch.new()
		touch.index = 1
		touch.position = op.action.get_global_rect().get_center()
		touch.pressed = true
		op._input(touch)
		check(tracker.stage == 1, "second doigt")
		check(op.camera.optical_zoom == 1 and not op.zoom_button.visible, "sortie du zoom")
		if op.photo:
			check(op.film.magnification == 4, "optique au déclenchement")
		check((scene.scenery.hit_test(op.station.global_position + Vector3.UP * 46, 1) == "radar") == op.photo, "collision après action")
		op.execute()
		check(tracker.stage == 1 and run.director.running == (not op.photo), "extraction requise")
		check(op.station.visible == op.photo, "état radar")
		pilot.reset_orientation(Vector3(0, 100, 0), 0)
		op._process(0.1)
		run.step(0.1)
		check(run.result.get("mission_status") == "completed" and scene.results.visible, "débriefing")
		scene.restart_run()
		check(not op.infrared, "réinitialisation IR")
		check(op.station.visible and run.mission_tracker.stage == 0 and op.focus == 0, "nouvel essai")
		check(not op.watch.detected and op.watch.exposure == 0, "radar réinitialisé")
		pilot.reset_orientation(op.target - pilot.forward()*280 + Vector3.UP*100, pilot.heading)
		op._process(8)
		check(op.watch.detected and run.director.running, "interception avant objectif")
		run.health.apply_damage(1000)
		run.step(3)
		check(run.result.get("mission_status") == "failed", "destruction")
		scene.free()
		paused = false
	progression.reload()
	for id in [&"prisme", &"sillage", &"eclipse", &"spectre", &"minuit"]:
		check(progression.service.is_mission_completed(id), "chapitre sauvegardé")
	_test_desk(progression.service)
	print("OPERATIONS: %d vérifications, %d échecs" % [checks, failures])
	quit(int(failures > 0))

func _test_desk(service: ProgressionService) -> void:
	# Le profil de test est modifié en mémoire uniquement.
	service.data.completed_missions.clear()
	var desk := preload("res://scripts/ui/intel_desk.gd").new()
	root.add_child(desk)
	desk.setup(service, false)
	check(desk.selection == 0 and not desk.unlocked(1), "premier dossier")
	desk.select(4)
	check(desk.selection == 0, "chapitre scellé")
	service.data.completed_missions.assign(["prisme","sillage","eclipse"])
	desk.open_tab(false)
	check(desk.selection == 3 and not desk.unlocked(4), "reprise au quatrième chapitre")
	desk._process(4)
	check(desk.dispatch.visible_ratio == 1 and not desk.is_processing(), "fin du briefing animé")
	desk.select(2, true)
	check(desk.reading and desk.start == null, "rapport débloqué")
	desk.open_tab(true)
	check(desk.gallery and desk.start == null, "galerie sans lancement")
	desk.open_tab(false)
	var launched := []
	desk.launch.connect(func(id): launched.append(id))
	desk.start.pressed.emit()
	check(launched == [&"murmure"], "lancement du chapitre")
	desk.free()
