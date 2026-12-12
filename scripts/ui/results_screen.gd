class_name ResultsScreen
extends CanvasLayer
## Écran de résultats du mode Survie (paysage). Affiche un résultat FIGÉ calculé une
## seule fois par SurvivalSession ; seul bouton : REJOUER (pas de menu principal au MVP).

signal replay_requested

@onready var _score_value: Label = %ScoreValue
@onready var _time_value: Label = %TimeValue
@onready var _distance_value: Label = %DistanceValue
@onready var _level_value: Label = %LevelValue
@onready var replay_button: Button = %ReplayButton

## Résultat actuellement affiché.
var shown: Dictionary = {}


func _ready() -> void:
	visible = false
	replay_button.pressed.connect(_on_replay_pressed)


func show_result(result: Dictionary) -> void:
	shown = result
	_score_value.text = SurvivalHud.format_score(result["score"])
	_time_value.text = SurvivalHud.format_time(result["time"])
	_distance_value.text = SurvivalHud.format_distance(result["distance"])
	_level_value.text = "%d / %d" % [result["level"], result["max_level"]]
	visible = true
	replay_button.disabled = false


func _on_replay_pressed() -> void:
	# Un seul déclenchement, même en cas de double toucher.
	if not visible or replay_button.disabled:
		return
	replay_button.disabled = true
	replay_requested.emit()
