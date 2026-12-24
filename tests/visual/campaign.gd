extends SceneTree
## Capture avec rendu uniquement, dans le profil isolé de capture_campaign.ps1.
const Desk := preload("res://scripts/ui/intel_desk.gd")
const LEVEL := "res://scenes/gameplay/survival_level.tscn"
const HANGAR := "res://scenes/hangar/hangar.tscn"
var failed := false


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		print("Capture ignorée sans rendu")
		quit()
		return
	if not OS.get_user_data_dir().replace("\\", "/").begins_with(ProjectSettings.globalize_path("res://build/visual/")):
		printerr("Profil de capture isolé requis")
		quit(1)
		return
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
	await RenderingServer.frame_post_draw


func _snap(label: String) -> void:
	var image := root.get_texture().get_image()
	if image.is_empty() or image.save_png("res://build/visual/%s.png" % label) != OK:
		failed = true


func _run() -> void:
	root.get_node("SaveManager").configure("user://campaign_preview.json")
	var pm := root.get_node("ProgressionManager")
	pm.reload()
	pm.pending_mission_id = &"spectre"
	var hangar: Node = load(HANGAR).instantiate()
	root.add_child(hangar)
	await _frames(18)
	_snap("hangar")
	pm.service.data.completed_missions.assign(["prisme","sillage","eclipse"])
	hangar.ui.desk_requested.emit(false)
	var desk := hangar.ui.get_parent().get_child(-1) as Desk
	await _frames(42)
	_snap("animation")
	await _frames(175)
	_snap("briefing")
	desk.select(2, true)
	await _frames(3)
	_snap("rapport")
	hangar.free()
	var scene: Node = load(LEVEL).instantiate()
	root.add_child(scene)
	var op: IslandOperation = scene.operation
	op.pilot.reset_orientation(Vector3(0,55,0) + op.pilot.forward() * (op.target.length()-415), op.pilot.heading)
	op.camera.snap()
	op.cycle_zoom()
	await _frames(40)
	_snap("nuit")
	op.toggle_ir()
	await _frames(190)
	_snap("infra")
	op.cycle_zoom()
	await _frames(24)
	op.execute()
	await _frames(5)
	op.pilot.reset_orientation(Vector3(0,55,0),0)
	await _frames(40)
	_snap("resultat")
	if not op.film.saved:
		failed = true
	scene.free()
	var gallery := Desk.new()
	root.add_child(gallery)
	gallery.setup(pm.service, true)
	await _frames(3)
	_snap("galerie")
	if not gallery.photo_view or gallery.selection != 3:
		failed = true
	print("VISUAL_OK" if not failed else "VISUAL_FAIL")
	quit(int(failed))

