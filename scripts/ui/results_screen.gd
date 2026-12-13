class_name ResultsScreen
extends CanvasLayer
## Écran de résultats (paysage). Affiche un résultat FIGÉ calculé une seule fois par
## SurvivalSession, puis le reçu de récompenses calculé une seule fois par
## ProgressionService. Boutons : HANGAR et REJOUER (mission ou Survie, même réglage).

signal replay_requested
signal hangar_requested

@onready var _title: Label = %Title
@onready var _score_value: Label = %ScoreValue
@onready var _time_value: Label = %TimeValue
@onready var _distance_value: Label = %DistanceValue
@onready var _level_value: Label = %LevelValue
@onready var _mission_label: Label = %MissionLabel
@onready var _reward_label: Label = %RewardLabel
@onready var _progress_label: Label = %ProgressLabel
@onready var replay_button: Button = %ReplayButton
@onready var hangar_button: Button = %HangarButton

## Résultat et reçu actuellement affichés.
var shown: Dictionary = {}
var shown_receipt: Dictionary = {}


func _ready() -> void:
	visible = false
	replay_button.pressed.connect(_on_replay_pressed)
	hangar_button.pressed.connect(_on_hangar_pressed)


## `mission` : définition de la mission jouée (null en Survie). `receipt` : reçu de
## ProgressionService.apply_run_result (vide si aucune progression n'est branchée).
func show_result(result: Dictionary, receipt: Dictionary = {}, mission: MissionDefinition = null) -> void:
	shown = result
	shown_receipt = receipt
	_score_value.text = SurvivalHud.format_score(result["score"])
	_time_value.text = SurvivalHud.format_time(result["time"])
	_distance_value.text = SurvivalHud.format_distance(result["distance"])
	_level_value.text = "%d / %d" % [result["level"], result["max_level"]]
	_show_outcome(result, mission)
	_show_rewards(receipt)
	visible = true
	_fade_in()
	replay_button.disabled = false
	hangar_button.disabled = false


## Apparition en fondu (0,35 s) du voile et du panneau ; les textes sont déjà définitifs.
func _fade_in() -> void:
	var dim: CanvasItem = $Dim
	var panel: CanvasItem = $Panel
	dim.modulate.a = 0.0
	panel.modulate.a = 0.0
	var t: Tween = create_tween().set_parallel(true)
	t.tween_property(dim, "modulate:a", 1.0, 0.35)
	t.tween_property(panel, "modulate:a", 1.0, 0.35).set_delay(0.1)


func _show_outcome(result: Dictionary, mission: MissionDefinition) -> void:
	var status: String = str(result.get("mission_status", "none"))
	_mission_label.visible = mission != null
	if mission != null:
		_mission_label.text = mission.display_name
	match status:
		"completed":
			_title.text = "MISSION RÉUSSIE"
			_title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
		"failed":
			_title.text = "MISSION ÉCHOUÉE"
			_title.add_theme_color_override("font_color", Color(1, 0.45, 0.35))
		_:
			_title.text = "AVION DÉTRUIT"
			_title.add_theme_color_override("font_color", Color(1, 0.45, 0.35))


func _show_rewards(receipt: Dictionary) -> void:
	if int(receipt.get("credits", 0)) > 0 and not bool(receipt.get("duplicate", false)):
		AudioCue.play(&"reward")
	if receipt.is_empty() or receipt.get("duplicate", false):
		_reward_label.text = ""
		_progress_label.text = ""
		return
	_reward_label.text = format_reward(receipt)
	var lines: PackedStringArray = PackedStringArray()
	if receipt.get("mission_first_completion", false):
		lines.append("PRIME DE MISSION +%d" % receipt["mission_credits"])
	if receipt.get("new_best", false):
		lines.append("NOUVEAU RECORD")
	if receipt.get("level_up", false):
		lines.append("NIVEAU PILOTE %d" % receipt["pilot_level"])
	_progress_label.text = "   ·   ".join(lines)


## {credits: 250, materials: {turbine: 2}} -> "+250 crédits   +2 turbines".
static func format_reward(receipt: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("+%d crédits" % receipt.get("credits", 0))
	var materials: Dictionary = receipt.get("materials", {})
	for key: String in materials:
		if materials[key] > 0:
			parts.append("+%d %s" % [materials[key], MaterialLabels.label(key, materials[key])])
	return "   ".join(parts)


func _on_replay_pressed() -> void:
	# Un seul déclenchement, même en cas de double toucher.
	if not visible or replay_button.disabled:
		return
	replay_button.disabled = true
	hangar_button.disabled = true
	replay_requested.emit()


func _on_hangar_pressed() -> void:
	if not visible or hangar_button.disabled:
		return
	replay_button.disabled = true
	hangar_button.disabled = true
	hangar_requested.emit()
