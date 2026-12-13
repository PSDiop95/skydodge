class_name HangarScreen
extends Node3D
## Hangar simplifié : F-16 provisoire sur plateau tournant + interface (HangarUi).
## Orchestration seulement : les règles (déblocage, amélioration, sélection) sont dans
## ProgressionService ; le hangar traduit les demandes de l'interface en appels.

const BOOT_SCENE: String = "res://scenes/main/boot.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"
## Vitesse de rotation du plateau (°/s).
const TURNTABLE_DEGREES_PER_SECOND: float = 22.0

@onready var _pivot: Node3D = $Pivot

var ui: HangarUi


func _ready() -> void:
	AudioCue.music(&"menu")
	_enter_hangar_state()
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = HangarUi.new()
	layer.add_child(ui)
	ui.play_requested.connect(_on_play_requested)
	ui.back_requested.connect(_on_back_requested)
	ui.aircraft_selected.connect(_on_aircraft_selected)
	ui.upgrade_requested.connect(_on_upgrade_requested)
	ui.bind(ProgressionManager.service, ProgressionManager.pending_mission_id)


func _process(delta: float) -> void:
	_pivot.rotate_y(deg_to_rad(TURNTABLE_DEGREES_PER_SECOND) * delta)


func _enter_hangar_state() -> void:
	if GameManager.current_state == GameManager.State.BOOT:
		GameManager.change_state(GameManager.State.MAIN_MENU)
	if GameManager.current_state != GameManager.State.HANGAR:
		GameManager.change_state(GameManager.State.HANGAR)


func _on_play_requested(mission_id: StringName) -> void:
	ProgressionManager.pending_mission_id = mission_id
	get_tree().change_scene_to_file(SURVIVAL_SCENE)


func _on_back_requested() -> void:
	GameManager.change_state(GameManager.State.MAIN_MENU)
	get_tree().change_scene_to_file(BOOT_SCENE)


func _on_aircraft_selected(aircraft_id: StringName) -> void:
	if not ProgressionManager.service.select_aircraft(aircraft_id):
		ui.show_message("Avion verrouillé.")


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
