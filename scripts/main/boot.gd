extends Control
## Écran de démarrage. Phase 1 : affiche l'identité du build et l'orientation réelle.
## Phase 2 : bouton provisoire vers la scène de test de vol (en attendant le menu principal).

const FLIGHT_TEST_SCENE: String = "res://scenes/gameplay/flight_test.tscn"

@onready var _info_label: Label = %InfoLabel


func _ready() -> void:
	_refresh_info()
	get_viewport().size_changed.connect(_refresh_info)
	GameManager.state_changed.connect(_on_state_changed)
	%FlightTestButton.pressed.connect(_on_flight_test_pressed)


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
