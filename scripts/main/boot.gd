extends Control

const FLIGHT_TEST_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const HANGAR_SCENE: String = "res://scenes/hangar/hangar.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"

@onready var _info_label: Label = %InfoLabel


func _ready() -> void:
	AudioCue.music(&"menu")
	%FlightTestButton.visible = OS.is_debug_build()
	UiKit.dress(%HangarButton, "primary", 38)
	UiKit.dress(%SurvivalButton, "secondary", 34)
	UiKit.dress(%FlightTestButton, "quiet", 26)
	%Title.add_theme_font_override("font", UiKit.font("title"))
	%Kicker.add_theme_font_override("font", UiKit.font("strong"))
	_show_hook()
	_refresh_info()
	get_viewport().size_changed.connect(_refresh_info)
	GameManager.state_changed.connect(_on_state_changed)
	%FlightTestButton.pressed.connect(_on_flight_test_pressed)
	%SurvivalButton.pressed.connect(_on_survival_pressed)
	%HangarButton.pressed.connect(_on_hangar_pressed)


## Raison de jouer aujourd'hui : contrat du jour, série en cours ou prochain but.
func _show_hook() -> void:
	var service: ProgressionService = ProgressionManager.service
	var day: String = DailyContract.today()
	var text: String = service.next_goal(day)
	if not service.is_daily_done(day):
		text = "CONTRAT DU JOUR   ·   %s   ·   +%d CR" % [DailyContract.build(day).title, service.daily_reward(day)["credits"]]
		if service.next_streak(day) > 1:
			text += "   ·   SÉRIE %d J" % service.data.daily_streak
	var hook := UiKit.label(text, 28, UiKit.CYAN, "strong")
	hook.name = &"Hook"
	add_child(hook)
	hook.anchor_left = 0.075
	hook.anchor_right = 0.075
	hook.anchor_top = 0.5
	hook.anchor_bottom = 0.5
	hook.offset_top = -92
	hook.offset_bottom = -44


func _on_hangar_pressed() -> void:
	SceneTransit.go(HANGAR_SCENE)


## Survie libre directe (sans mission) avec l'avion sélectionné.
func _on_survival_pressed() -> void:
	ProgressionManager.pending_mission_id = &""
	SceneTransit.go(SURVIVAL_SCENE)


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
