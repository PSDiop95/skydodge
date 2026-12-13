extends Control
## Écran de démarrage. Phase 1 : affiche l'identité du build et l'orientation réelle.
## Menu provisoire (en attendant le menu principal) : HANGAR (Phase 6), Survie rapide
## (Phase 5) et scène de test de vol (banc de test, Phase 2).

const FLIGHT_TEST_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const HANGAR_SCENE: String = "res://scenes/hangar/hangar.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"

@onready var _info_label: Label = %InfoLabel


func _ready() -> void:
	_refresh_info()
	get_viewport().size_changed.connect(_refresh_info)
	GameManager.state_changed.connect(_on_state_changed)
	%FlightTestButton.pressed.connect(_on_flight_test_pressed)
	%SurvivalButton.pressed.connect(_on_survival_pressed)
	%HangarButton.pressed.connect(_on_hangar_pressed)


func _on_hangar_pressed() -> void:
	get_tree().change_scene_to_file(HANGAR_SCENE)


## Survie libre directe (sans mission) avec l'avion sélectionné.
func _on_survival_pressed() -> void:
	ProgressionManager.pending_mission_id = &""
	get_tree().change_scene_to_file(SURVIVAL_SCENE)


func _on_flight_test_pressed() -> void:
	get_tree().change_scene_to_file(FLIGHT_TEST_SCENE)


func _on_state_changed(_previous: GameManager.State, _current: GameManager.State) -> void:
	_refresh_info()


func _refresh_info() -> void:
	var screen: Vector2i = Vector2i(get_viewport().get_visible_rect().size)
	var orientation: String = "PAYSAGE" if screen.x >= screen.y else "PORTRAIT"
	_info_label.text = "v%s  |  Godot %s  |  %s %dx%d  |  état %s" % [
		ProjectSettings.get_setting("application/config/version"),
		Engine.get_version_info().string,
		orientation, screen.x, screen.y,
		GameManager.state_name(),
	]
