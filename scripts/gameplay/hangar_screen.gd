class_name HangarScreen
extends Node3D
## Hangar : avion exposé sur plateau tournant + interface à onglets (HangarUi).
## Orchestration seulement : les règles (déblocage, amélioration, sélection) sont dans
## ProgressionService ; le hangar traduit les demandes de l'interface en appels.

const BOOT_SCENE: String = "res://scenes/main/boot.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"
## Vitesse de rotation du plateau (°/s).
const TURNTABLE_DEGREES_PER_SECOND: float = 22.0

@onready var _pivot: Node3D = $Pivot

const Desk := preload("res://scripts/ui/intel_desk.gd")
var _prepared: Desk
var ui: HangarUi


func _ready() -> void:
	_lighten_vault()
	AudioCue.music(&"menu")
	_pivot.rotation_degrees.y = 115
	_enter_hangar_state()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = HangarUi.new()
	layer.add_child(ui)
	ui.play_requested.connect(_on_play_requested)
	ui.back_requested.connect(_on_back_requested)
	ui.aircraft_selected.connect(_on_aircraft_selected)
	ui.upgrade_requested.connect(_on_upgrade_requested)
	ui.aircraft_previewed.connect(_show_aircraft)
	ui.aircraft_purchase_requested.connect(_on_purchase_requested)
	ui.livery_requested.connect(_on_livery_requested)
	_show_aircraft(StringName(ProgressionManager.service.data.selected_aircraft))
	ui.bind(ProgressionManager.service, ProgressionManager.pending_mission_id)
	ui.desk_requested.connect(_open_desk)
	if ProgressionManager.return_to_campaign:
		ProgressionManager.return_to_campaign = false
		_open_desk(false)
	elif get_node("/root/SceneTransit").is_covered():
		# Préparer le dossier courant sans démarrer la narration.
		_prepared = Desk.new()
		layer.add_child(_prepared)
		_prepared.setup(ProgressionManager.service, false)
		_prepared.set_process(false)
		# Rasteriser les textes sous le cache avant la première ouverture.
		await RenderingServer.frame_post_draw
		if is_instance_valid(_prepared):
			_prepared.hide()


func _open_desk(gallery: bool) -> void:
	var desk := _prepared
	_prepared = null
	if not desk:
		desk = Desk.new()
		ui.get_parent().add_child(desk)
		desk.setup(ProgressionManager.service, gallery)
	elif gallery:
		desk.open_tab(true)
	else:
		desk.set_process(true)
	desk.show()
	ui.hide()
	_pivot.hide()
	$Vault.hide()
	set_process(false)
	desk.tree_exited.connect(_resume_preview)
	desk.tree_exited.connect(ui.show)
	desk.launch.connect(_launch_campaign)


func _resume_preview() -> void:
	_pivot.show()
	$Vault.show()
	set_process(true)


func _launch_campaign(id: StringName) -> void:
	ProgressionManager.return_to_campaign = true
	_on_play_requested(id)


func _process(delta: float) -> void:
	_pivot.rotate_y(deg_to_rad(TURNTABLE_DEGREES_PER_SECOND) * delta)


func _enter_hangar_state() -> void:
	if GameManager.current_state == GameManager.State.BOOT:
		GameManager.change_state(GameManager.State.MAIN_MENU)
	if GameManager.current_state != GameManager.State.HANGAR:
		GameManager.change_state(GameManager.State.HANGAR)


func _on_play_requested(mission_id: StringName) -> void:
	ProgressionManager.pending_mission_id = mission_id
	SceneTransit.go(SURVIVAL_SCENE)


func _on_back_requested() -> void:
	GameManager.change_state(GameManager.State.MAIN_MENU)
	get_tree().change_scene_to_file(BOOT_SCENE)


func _on_aircraft_selected(aircraft_id: StringName) -> void:
	if ProgressionManager.service.select_aircraft(aircraft_id):
		AudioCue.play(&"collect")
	else:
		ui.show_message("Avion verrouillé.")


## Expose un avion avec sa livrée (possédé ou non).
func _show_aircraft(aircraft_id: StringName) -> void:
	var service: ProgressionService = ProgressionManager.service
	var def: AircraftDefinition = service.aircraft_catalog.find(aircraft_id)
	$Pivot/Model.show_model(def.model, service.livery(aircraft_id))


func _on_purchase_requested(aircraft_id: StringName) -> void:
	var service: ProgressionService = ProgressionManager.service
	match service.unlock_aircraft(aircraft_id):
		ProgressionService.UnlockResult.OK:
			service.select_aircraft(aircraft_id)
			ui.preview(aircraft_id)
			AudioCue.play(&"reward")
			ui.show_message("Nouvel avion prêt au décollage !", true)
		ProgressionService.UnlockResult.NEED_MEDALS:
			ui.show_message("Il manque des médailles.")
		ProgressionService.UnlockResult.INSUFFICIENT:
			ui.show_message("Crédits insuffisants.")
		_:
			ui.show_message("Achat impossible.")


func _on_livery_requested(aircraft_id: StringName, livery_id: StringName) -> void:
	if ProgressionManager.service.select_livery(aircraft_id, livery_id):
		AudioCue.play(&"collect")
		_show_aircraft(aircraft_id)


func _on_upgrade_requested(aircraft_id: StringName, upgrade_id: StringName) -> void:
	var result: ProgressionService.UpgradeResult = ProgressionManager.service.purchase_upgrade(aircraft_id, upgrade_id)
	match result:
		ProgressionService.UpgradeResult.OK:
			AudioCue.play(&"collect")
			ui.show_message("Amélioration appliquée.", true)
		ProgressionService.UpgradeResult.INSUFFICIENT:
			ui.show_message("Ressources insuffisantes.")
		ProgressionService.UpgradeResult.MAX_LEVEL:
			ui.show_message("Niveau maximal atteint.")
		_:
			ui.show_message("Amélioration impossible.")


## Le décor remplit l'écran : éclairé par sommet, il ne coûte presque rien sur mobile.
func _lighten_vault() -> void:
	for node: Node in $Vault.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and mat.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL:
				var light := mat.duplicate() as BaseMaterial3D
				light.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
				light.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				light.metallic = 0.0
				mi.set_surface_override_material(i, light)
