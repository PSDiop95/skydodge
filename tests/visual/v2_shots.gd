extends SceneTree
## Captures de la V2 avec rendu, dans un profil isolé (APPDATA = build/visual).
##   Godot --path . --script res://tests/visual/v2_shots.gd -- [scène...]
const LEVEL := "res://scenes/gameplay/survival_level.tscn"
var pm: Node


func _initialize() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().replace("\\", "/").contains("/build/visual/"):
		printerr("Rendu et profil isolé requis")
		quit(1)
		return
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
	await RenderingServer.frame_post_draw


func _snap(label: String) -> void:
	root.get_texture().get_image().save_png("res://build/visual/v2_%s.png" % label)


func _run() -> void:
	root.get_node("SaveManager").configure("user://v2_shots.json")
	pm = root.get_node("ProgressionManager")
	pm.reload()
	pm.service.data.credits = 3000
	pm.service.data.pilot_xp = 6000
	pm.service.data.unlocked_aircraft.assign(["f16", "rafale", "raptor", "blackbird"])
	var wanted := OS.get_cmdline_user_args()
	for shot: String in ["prisme", "murmure", "ombre", "zenith", "survie", "accueil", "hangar", "bureau", "resultats", "minuit"]:
		if wanted.is_empty() or wanted.has(shot):
			await call("_shot_" + shot)
	print("VISUAL_OK")
	quit()


func _open(id: StringName, plane: String) -> Node:
	pm.pending_mission_id = id
	pm.service.data.selected_aircraft = plane
	var gm := root.get_node("GameManager")
	gm.current_state = gm.State.MAIN_MENU
	var scene: Node = load(LEVEL).instantiate()
	root.add_child(scene)
	return scene


func _put(op: IslandOperation, distance: float, height: float) -> void:
	var flat := Vector3(op.target.x, 0, op.target.z)
	op.pilot.reset_orientation(flat - flat.normalized() * distance + Vector3.UP * height, atan2(-flat.x, -flat.z))
	op.camera.snap()


func _shot_prisme() -> void:
	var scene := _open(&"prisme", "f16")
	await _frames(25)
	_snap("prisme_intro")
	await _frames(220)
	_snap("prisme_signaux")
	_put(scene.operation, 380, 90)
	await _frames(60)
	_snap("prisme_radar")
	scene.free()


func _shot_murmure() -> void:
	var scene := _open(&"murmure", "rafale")
	await _frames(200)
	_put(scene.operation, 330, 50)
	await _frames(110)
	_snap("murmure_ecoute")
	scene.free()


func _shot_ombre() -> void:
	var scene := _open(&"ombre", "raptor")
	await _frames(260)
	_snap("ombre_filature")
	scene.free()


func _shot_zenith() -> void:
	var scene := _open(&"zenith", "blackbird")
	await _frames(230)
	_snap("zenith_orage")
	var op: IslandOperation = scene.operation
	op.toggle_ir()
	_put(op, 290, 55)
	await _frames(150)
	_snap("zenith_ir")
	op.execute()
	await _frames(35)
	_snap("zenith_frappe")
	scene.free()


func _shot_survie() -> void:
	var scene := _open(&"", "f16")
	await _frames(200)
	Input.action_press("boost")
	await _frames(20)
	scene.fx.watcher.award(StyleMeter.Kind.NEAR_MISS)
	scene.fx.watcher.award(StyleMeter.Kind.DODGE)
	await _frames(12)
	_snap("survie")
	Input.action_release("boost")
	scene.free()


func _shot_accueil() -> void:
	var scene: Node = load("res://scenes/main/boot.tscn").instantiate()
	root.add_child(scene)
	await _frames(10)
	_snap("accueil")
	scene.free()


func _hangar() -> Node:
	var gm := root.get_node("GameManager")
	gm.current_state = gm.State.MAIN_MENU
	pm.pending_mission_id = &""
	pm.service.data.selected_aircraft = "f16"
	pm.service.data.completed_missions.assign(["prisme", "sillage", "eclipse"])
	pm.service.data.medals = {"prisme": 7, "sillage": 5, "eclipse": 1}
	pm.service.data.unlocked_aircraft.assign(["f16", "rafale"])
	var scene: Node = load("res://scenes/hangar/hangar.tscn").instantiate()
	root.add_child(scene)
	return scene


func _shot_hangar() -> void:
	var scene := _hangar()
	await _frames(30)
	_snap("hangar_operations")
	scene.ui.open_tab(1)
	scene.ui.preview(&"blackbird")
	await _frames(60)
	_snap("hangar_avions")
	scene.ui.open_tab(2)
	await _frames(40)
	_snap("hangar_atelier")
	scene.ui.open_tab(4)
	await _frames(5)
	_snap("hangar_reglages")
	scene.free()


func _shot_bureau() -> void:
	var scene := _hangar()
	await _frames(5)
	scene.ui.desk_requested.emit(false)
	await _frames(150)
	_snap("bureau")
	scene.free()


func _shot_resultats() -> void:
	pm.service.data.completed_missions.clear()
	var scene := _open(&"eclipse", "f16")
	await _frames(5)
	scene.operation.approach_clear = true
	scene.session.mission_tracker.advance_operation(0)
	scene.session.mission_tracker.advance_operation(1)
	await _frames(70)
	_snap("final")
	await _frames(230)
	_snap("resultats")
	scene.free()


func _shot_minuit() -> void:
	var scene := _open(&"minuit", "raptor")
	await _frames(420)
	_snap("minuit_nuit")
	scene.free()
