class_name HangarUi
extends Control
## Interface du hangar simplifié (paysage) : fiche et statistiques de l'avion actif,
## amélioration du moteur, choix de la partie (Survie libre ou mission), liste des
## avions (verrouillés inclus), ressources. Lecture seule de ProgressionService : toute
## action est émise en signal et exécutée par le hangar, puis l'écran se rafraîchit.

signal play_requested(mission_id: StringName)
signal back_requested
signal aircraft_selected(aircraft_id: StringName)
signal upgrade_requested(aircraft_id: StringName, upgrade_id: StringName)

const PANEL_BG: Color = Color(0.05, 0.11, 0.2, 0.94)
const PANEL_BORDER: Color = Color(0.45, 0.75, 1.0, 0.8)
const TEXT_DIM: Color = Color(0.7, 0.82, 0.95)
const TEXT_BAD: Color = Color(1.0, 0.5, 0.4)
const TEXT_GOOD: Color = Color(0.55, 0.95, 0.6)
const ORANGE: Color = Color(0.95, 0.55, 0.12)
const BLUE: Color = Color(0.45, 0.75, 1.0)
## Identifiant d'option "Survie libre" dans la liste des parties.
const FREE_SURVIVAL: StringName = &""

var service: ProgressionService
var chosen_mission: StringName = FREE_SURVIVAL

var _credits_label: Label
var _materials_label: Label
var _pilot_label: Label
var _name_label: Label
var _sub_label: Label
var _stat_bars: Dictionary = {}
var _stat_values: Dictionary = {}
var _upgrade_title: Label
var _upgrade_effect: Label
var _upgrade_cost: Label
var _upgrade_button: Button
var _message_label: Label
var _mission_box: VBoxContainer
var _mission_info: Label
var _aircraft_box: VBoxContainer
var _play_button: Button
var _mission_group := ButtonGroup.new()
var _mission_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_top_bar()
	_build_left_panel()
	_build_right_panel()


## Branche les données réelles et affiche l'état courant.
func bind(progression: ProgressionService, initial_mission: StringName = FREE_SURVIVAL) -> void:
	service = progression
	chosen_mission = initial_mission
	if not service.changed.is_connected(refresh):
		service.changed.connect(refresh)
	refresh()


func show_message(text: String, good: bool = false) -> void:
	_message_label.text = text
	_message_label.add_theme_color_override("font_color", TEXT_GOOD if good else TEXT_BAD)


func refresh() -> void:
	if service == null or not is_node_ready():
		return
	_refresh_resources()
	_refresh_aircraft_card()
	_refresh_upgrade()
	_refresh_missions()
	_refresh_aircraft_list()


# --- Rafraîchissement ---------------------------------------------------------

func _refresh_resources() -> void:
	var eco: EconomyProfile = service.economy
	_credits_label.text = "CRÉDITS  %s" % SurvivalHud.format_score(service.inventory.credits())
	var count: int = service.inventory.material(eco.material_id)
	_materials_label.text = "%s  %d" % [MaterialLabels.label(String(eco.material_id), 2).to_upper(), count]
	_pilot_label.text = "PILOTE NIV %d" % RewardCalculator.pilot_level(eco, service.data.pilot_xp)


func _refresh_aircraft_card() -> void:
	var def: AircraftDefinition = service.selected_aircraft()
	_name_label.text = def.display_name
	_sub_label.text = "%s  ·  %s  ·  %s" % [AircraftDefinition.ORIGIN_LABELS[def.origin],
		AircraftDefinition.CLASS_LABELS[def.aircraft_class], AircraftDefinition.RARITY_LABELS[def.rarity]]
	for stat: StringName in AircraftDefinition.STAT_IDS:
		var value: int = service.stat_value(def.id, stat)
		(_stat_bars[stat] as ProgressBar).value = value
		(_stat_values[stat] as Label).text = str(value)


func _refresh_upgrade() -> void:
	var def: AircraftDefinition = service.selected_aircraft()
	var upgrade: UpgradeDefinition = def.upgrades[0] if not def.upgrades.is_empty() else null
	_upgrade_button.visible = upgrade != null
	if upgrade == null:
		_upgrade_title.text = "AUCUNE AMÉLIORATION"
		_upgrade_effect.text = ""
		_upgrade_cost.text = ""
		return
	var level: int = service.upgrade_level(def.id, upgrade.id)
	_upgrade_title.text = "%s   NIV %d / %d" % [upgrade.display_name, level, upgrade.max_level]
	var now_pct: int = roundi(level * upgrade.effect_per_level * 100.0)
	if level >= upgrade.max_level:
		_upgrade_effect.text = "Vitesse +%d %%  (niveau maximal)" % now_pct
		_upgrade_cost.text = ""
		_upgrade_button.text = "NIVEAU MAX"
		_upgrade_button.disabled = true
		return
	var next_pct: int = roundi((level + 1) * upgrade.effect_per_level * 100.0)
	_upgrade_effect.text = "Vitesse +%d %%   >   +%d %%" % [now_pct, next_pct]
	var cost: Dictionary = service.next_upgrade_cost(def.id, upgrade.id)
	var affordable: bool = service.inventory.can_afford(cost["credits"], cost["materials"])
	_upgrade_cost.text = "COÛT  %s" % ResultsScreen.format_reward({"credits": cost["credits"], "materials": cost["materials"]}).replace("+", "")
	_upgrade_cost.add_theme_color_override("font_color", TEXT_GOOD if affordable else TEXT_BAD)
	_upgrade_button.text = "AMÉLIORER" if affordable else "RESSOURCES INSUFFISANTES"
	_upgrade_button.disabled = not affordable


func _refresh_missions() -> void:
	for child: Node in _mission_box.get_children():
		child.queue_free()
	_mission_buttons.clear()
	_add_mission_button(FREE_SURVIVAL, "SURVIE LIBRE")
	for m: MissionDefinition in service.mission_catalog.missions:
		var done: bool = service.is_mission_completed(m.id)
		var reward: Dictionary = RewardCalculator.mission_reward(service.economy, m)
		var tail: String = "TERMINÉE" if done else "%d cr" % reward["credits"]
		_add_mission_button(m.id, "%s  -  %s" % [m.display_name, tail])
	var current: Button = _mission_buttons.get(chosen_mission, _mission_buttons[FREE_SURVIVAL])
	if not _mission_buttons.has(chosen_mission):
		chosen_mission = FREE_SURVIVAL
	current.set_pressed_no_signal(true)
	_refresh_mission_info()


func _refresh_mission_info() -> void:
	if chosen_mission == FREE_SURVIVAL:
		_mission_info.text = "Survivez le plus longtemps possible.\nMeilleur score : %s" % SurvivalHud.format_score(service.data.best_score)
		return
	var m: MissionDefinition = service.mission_catalog.find(chosen_mission)
	var reward: Dictionary = RewardCalculator.mission_reward(service.economy, m)
	var first: String = "Prime déjà obtenue" if service.is_mission_completed(m.id) \
		else "Prime : %s" % ResultsScreen.format_reward({"credits": reward["credits"], "materials": reward["materials"]})
	_mission_info.text = "%s\n%s" % [m.objective_text(), first]


func _refresh_aircraft_list() -> void:
	for child: Node in _aircraft_box.get_children():
		child.queue_free()
	for def: AircraftDefinition in service.aircraft_catalog.aircraft:
		var button: Button = _make_button("", 30, BLUE, 80)
		var unlocked: bool = service.is_unlocked(def.id)
		var selected: bool = service.data.selected_aircraft == String(def.id)
		if selected:
			button.text = "%s  -  ACTIF" % def.display_name
			button.disabled = true
		elif unlocked:
			button.text = "CHOISIR  %s" % def.display_name
		else:
			button.text = "VERROUILLÉ  %s  -  %d cr" % [def.display_name, def.unlock_cost_credits]
			button.disabled = true
		button.pressed.connect(aircraft_selected.emit.bind(def.id))
		_aircraft_box.add_child(button)


# --- Construction -------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24.0
	bar.offset_right = -24.0
	bar.offset_top = 16.0
	bar.offset_bottom = 116.0
	bar.add_theme_stylebox_override("panel", _panel_style())
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	bar.add_child(row)
	var back: Button = _make_button("< MENU", 36, BLUE, 80)
	back.custom_minimum_size.x = 240.0
	back.pressed.connect(back_requested.emit)
	row.add_child(back)
	var title: Label = _make_label("HANGAR", 56, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(title)
	_credits_label = _make_label("", 36, Color(1.0, 0.85, 0.3))
	_materials_label = _make_label("", 36, Color(0.75, 0.9, 1.0))
	_pilot_label = _make_label("", 36, Color.WHITE)
	for l: Label in [_credits_label, _materials_label, _pilot_label]:
		row.add_child(l)


func _build_left_panel() -> void:
	var box: VBoxContainer = _make_side_panel(true)
	_name_label = _make_label("", 40, Color.WHITE)
	_sub_label = _make_label("", 28, TEXT_DIM)
	box.add_child(_name_label)
	box.add_child(_sub_label)
	for stat: StringName in AircraftDefinition.STAT_IDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var caption: Label = _make_label(AircraftDefinition.STAT_LABELS[stat], 26, TEXT_DIM)
		caption.custom_minimum_size.x = 250.0
		row.add_child(caption)
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0.0, 26.0)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		var value: Label = _make_label("", 28, Color.WHITE)
		value.custom_minimum_size.x = 56.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_stat_bars[stat] = bar
		_stat_values[stat] = value
		box.add_child(row)
	box.add_child(HSeparator.new())
	_upgrade_title = _make_label("", 36, Color.WHITE)
	_upgrade_effect = _make_label("", 28, TEXT_DIM)
	_upgrade_cost = _make_label("", 30, Color.WHITE)
	_upgrade_button = _make_button("AMÉLIORER", 38, ORANGE, 100)
	_upgrade_button.pressed.connect(_on_upgrade_pressed)
	_message_label = _make_label("", 26, TEXT_BAD)
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for n: Control in [_upgrade_title, _upgrade_effect, _upgrade_cost, _upgrade_button, _message_label]:
		box.add_child(n)


func _build_right_panel() -> void:
	var box: VBoxContainer = _make_side_panel(false)
	box.add_child(_make_label("PARTIE", 36, Color.WHITE))
	_mission_box = VBoxContainer.new()
	_mission_box.add_theme_constant_override("separation", 8)
	box.add_child(_mission_box)
	_mission_info = _make_label("", 28, TEXT_DIM)
	_mission_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_info.custom_minimum_size.y = 90.0
	box.add_child(_mission_info)
	box.add_child(_make_label("AVIONS", 30, TEXT_DIM))
	_aircraft_box = VBoxContainer.new()
	_aircraft_box.add_theme_constant_override("separation", 8)
	box.add_child(_aircraft_box)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	_play_button = _make_button("JOUER", 64, ORANGE, 140)
	_play_button.pressed.connect(func() -> void: play_requested.emit(chosen_mission))
	box.add_child(_play_button)


func _make_side_panel(left: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_LEFT_WIDE if left else Control.PRESET_RIGHT_WIDE)
	panel.offset_top = 132.0
	panel.offset_bottom = -24.0
	if left:
		panel.offset_left = 24.0
		panel.offset_right = 24.0 + 640.0
	else:
		panel.offset_right = -24.0
		panel.offset_left = -24.0 - 640.0
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box


func _add_mission_button(id: StringName, text: String) -> void:
	var button: Button = _make_button(text, 30, BLUE, 80)
	button.toggle_mode = true
	button.button_group = _mission_group
	button.pressed.connect(_on_mission_chosen.bind(id))
	_mission_box.add_child(button)
	_mission_buttons[id] = button


func _on_mission_chosen(id: StringName) -> void:
	chosen_mission = id
	_refresh_mission_info()


func _on_upgrade_pressed() -> void:
	var def: AircraftDefinition = service.selected_aircraft()
	if not def.upgrades.is_empty():
		upgrade_requested.emit(def.id, def.upgrades[0].id)


func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _make_button(text: String, size: int, color: Color, min_height: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, min_height)
	b.add_theme_font_size_override("font_size", size)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color(0.05, 0.08, 0.15))
	b.add_theme_color_override("font_disabled_color", Color(0.05, 0.08, 0.15, 0.65))
	b.add_theme_color_override("font_hover_pressed_color", Color(0.05, 0.08, 0.15))
	var normal: StyleBoxFlat = _button_style(color)
	var pressed: StyleBoxFlat = _button_style(color.darkened(0.3))
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	b.add_theme_stylebox_override("focus", normal)
	b.add_theme_stylebox_override("disabled", _button_style(color.darkened(0.45)))
	return b


func _button_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(20)
	return s


func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PANEL_BG
	s.border_color = PANEL_BORDER
	s.set_border_width_all(4)
	s.set_corner_radius_all(24)
	return s
