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
var _medal_row: MedalRow
var _goal_label: Label


func _ready() -> void:
	visible = false
	replay_button.pressed.connect(_on_replay_pressed)
	hangar_button.pressed.connect(_on_hangar_pressed)
	($Panel as PanelContainer).add_theme_stylebox_override("panel", UiKit.panel())
	UiKit.dress(replay_button, "primary", 44)
	UiKit.dress(hangar_button, "secondary", 44)
	for l: Label in [_title, _score_value]:
		l.add_theme_font_override("font", UiKit.font("title"))
	for l: Label in [_mission_label, _reward_label, _progress_label, _time_value, _distance_value, _level_value]:
		l.add_theme_font_override("font", UiKit.font("strong"))
	_medal_row = MedalRow.new()
	_mission_label.add_sibling(_medal_row)
	_goal_label = UiKit.label("", 28, UiKit.GOLD, "strong")
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_sibling(_goal_label)


## `mission` : définition de la mission jouée (null en Survie). `receipt` : reçu de
## ProgressionService.apply_run_result (vide si aucune progression n'est branchée).
## `goal` : prochain but à atteindre, affiché pour donner envie de repartir.
func show_result(result: Dictionary, receipt: Dictionary = {}, mission: MissionDefinition = null, goal: String = "") -> void:
	shown = result
	shown_receipt = receipt
	_score_value.text = SurvivalHud.format_score(result["score"])
	_time_value.text = SurvivalHud.format_time(result["time"])
	_distance_value.text = SurvivalHud.format_distance(result["distance"])
	_level_value.text = "%d / %d" % [result["level"], result["max_level"]]
	_show_outcome(result, mission)
	_show_rewards(receipt)
	_medal_row.visible = mission != null and mission.is_operation()
	if _medal_row.visible:
		_medal_row.present(mission, int(result.get("medals", 0)), int(receipt.get("new_medals", 0)))
	_goal_label.text = "PROCHAIN OBJECTIF     %s" % goal if goal != "" else ""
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
		if mission.is_operation():
			var stage := int(result.get("operation_stage", 0))
			_mission_label.text += ["  /  Cible manquée", "  /  Extraction ratée", "  /  Extraction réussie"][stage]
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
	if int(receipt.get("new_medals", 0)) > 0:
		lines.append("MÉDAILLES +%d" % ProgressionService.medal_bits(receipt["new_medals"]))
	if int(receipt.get("daily_credits", 0)) > 0:
		lines.append("CONTRAT +%d   SÉRIE %d J" % [receipt["daily_credits"], receipt["daily_streak"]])
	if receipt.get("new_best", false):
		lines.append("NOUVEAU RECORD")
	if receipt.get("level_up", false):
		lines.append("NIVEAU %d  %s" % [receipt["pilot_level"], Livery.rank(receipt["pilot_level"])])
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

var dossier: VBoxContainer


func show_intel(op: IslandOperation) -> void:
	if dossier:
		dossier.queue_free()
	dossier = VBoxContainer.new()
	add_child(dossier)
	dossier.anchor_top = 0.5
	dossier.anchor_bottom = 0.5
	dossier.offset_left = 36
	dossier.offset_right = 405
	dossier.offset_top = -165
	dossier.offset_bottom = 165
	var caption := Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 25)
	caption.text = "APPROCHE DISCRÈTE" if op.approach_clear else "APPROCHE INCOMPLÈTE"
	if op.watch.detected:
		caption.text = "INTERCEPTION"
	dossier.add_child(caption)
	if op.photo and op.film.image:
		var preview := TextureRect.new()
		preview.texture = ImageTexture.create_from_image(op.film.image)
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.custom_minimum_size = Vector2(369, 208)
		dossier.add_child(preview)
		var note := Label.new()
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.add_theme_font_size_override("font_size", 23)
		note.text = "%s   ×%d" % [String(op.session.mission.id).to_upper(), op.film.magnification]
		if op.film.saved:
			note.text += "   /   ARCHIVÉ"
		dossier.add_child(note)
	elif op.intel:
		caption.text += "\nDOSSIER PRISME   −35 %"
