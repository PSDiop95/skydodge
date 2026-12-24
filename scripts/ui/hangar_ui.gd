class_name HangarUi
extends Control
## Interface du hangar : cinq onglets (opérations, avions, atelier, archives, réglages)
## autour de l'avion exposé. Lecture seule de ProgressionService : chaque action est
## émise en signal, exécutée par HangarScreen, puis l'écran se rafraîchit.

signal play_requested(mission_id: StringName)
signal desk_requested(gallery: bool)
signal back_requested
signal aircraft_selected(aircraft_id: StringName)
signal aircraft_previewed(aircraft_id: StringName)
signal aircraft_purchase_requested(aircraft_id: StringName)
signal upgrade_requested(aircraft_id: StringName, upgrade_id: StringName)
signal livery_requested(aircraft_id: StringName, livery_id: StringName)

## Identifiant d'option "Survie libre" dans la liste des parties.
const FREE_SURVIVAL: StringName = &""
const TABS: Array[String] = ["OPÉRATIONS", "AVIONS", "ATELIER", "ARCHIVES", "RÉGLAGES"]
const PANEL_WIDTH := 640.0
const RARITY_COLORS: Array[Color] = [Color("#9abbd1"), Color("#42e5ff"), Color("#b98cff"), Color("#ffbd55"), Color("#ff5a52")]

var service: ProgressionService
var chosen_mission: StringName = FREE_SURVIVAL
## Avion exposé sur le plateau (pas forcément possédé).
var previewed: StringName = &""
var tab := 0
var day := DailyContract.today()

var _credits_label: Label
var _materials_label: Label
var _pilot_label: Label
var _medals_label: Label
var _xp_bar: ProgressBar
var _name_label: Label
var _sub_label: Label
var _specialty_label: Label
var _goal_label: Label
var _message_label: Label
var _stat_bars: Dictionary = {}
var _stat_values: Dictionary = {}
var _play_button: Button
var _tab_buttons: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _campaign_box: VBoxContainer
var _daily_box: VBoxContainer
var _mission_box: VBoxContainer
var _aircraft_box: VBoxContainer
var _workshop_box: VBoxContainer
var _livery_box: GridContainer
var _acquire_button: Button
## Première amélioration (moteur) : raccourcis utilisés par la fiche et les tests.
var _upgrade_title: Label
var _upgrade_button: Button
var _mission_group := ButtonGroup.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_top_bar()
	_build_tabs()
	_build_showcase()
	_build_panel()
	open_tab(0)


## Branche les données réelles et affiche l'état courant.
func bind(progression: ProgressionService, initial_mission: StringName = FREE_SURVIVAL) -> void:
	service = progression
	chosen_mission = initial_mission
	previewed = StringName(service.data.selected_aircraft)
	if not service.changed.is_connected(refresh):
		service.changed.connect(refresh)
	_build_settings(_pages[4])
	refresh()


func _exit_tree() -> void:
	if service and service.changed.is_connected(refresh):
		service.changed.disconnect(refresh)


func show_message(text: String, good: bool = false) -> void:
	_message_label.text = text
	_message_label.add_theme_color_override("font_color", UiKit.MINT if good else UiKit.RED)
	_message_label.modulate.a = 1.0
	if DisplayServer.get_name() != "headless":
		create_tween().tween_property(_message_label, "modulate:a", 0.0, 0.5).set_delay(2.5)


func open_tab(index: int) -> void:
	if index == 3:
		_tab_buttons[tab].set_pressed_no_signal(true)
		_tab_buttons[3].set_pressed_no_signal(false)
		desk_requested.emit(true)
		return
	tab = index
	for i: int in _pages.size():
		_pages[i].visible = i == index
		_tab_buttons[i].set_pressed_no_signal(i == index)
	# Hors de l'onglet Avions, le plateau montre l'avion réellement choisi.
	if service and index != 1 and previewed != StringName(service.data.selected_aircraft):
		preview(StringName(service.data.selected_aircraft))


func preview(aircraft_id: StringName) -> void:
	previewed = aircraft_id
	aircraft_previewed.emit(aircraft_id)
	_refresh_showcase()
	_refresh_aircraft()


# --- Rafraîchissement ---------------------------------------------------------

func refresh() -> void:
	if service == null or not is_node_ready():
		return
	_refresh_resources()
	_refresh_showcase()
	_refresh_operations()
	_refresh_aircraft()
	_refresh_workshop()


static func _clear(box: Node) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _refresh_resources() -> void:
	var eco: EconomyProfile = service.economy
	_credits_label.text = "CRÉDITS  %s" % SurvivalHud.format_score(service.inventory.credits())
	_materials_label.text = "%s  %d" % [MaterialLabels.label(String(eco.material_id), 2).to_upper(), service.inventory.material(eco.material_id)]
	_medals_label.text = "MÉDAILLES  %d / %d" % [service.medal_count(), service.mission_catalog.campaign().size() * 3]
	var level: int = service.pilot_level()
	_pilot_label.text = "%s   ·   NIV %d" % [Livery.rank(level), level]
	_xp_bar.value = RewardCalculator.level_progress(eco, service.data.pilot_xp)


func _refresh_showcase() -> void:
	var def: AircraftDefinition = service.aircraft_catalog.find(previewed)
	_name_label.text = def.display_name
	_sub_label.text = "%s   ·   %s   ·   %s" % [AircraftDefinition.ORIGIN_LABELS[def.origin],
		AircraftDefinition.CLASS_LABELS[def.aircraft_class], AircraftDefinition.RARITY_LABELS[def.rarity]]
	_sub_label.add_theme_color_override("font_color", RARITY_COLORS[def.rarity])
	_specialty_label.text = def.specialty
	for stat: StringName in AircraftDefinition.STAT_IDS:
		var value: int = service.stat_value(def.id, stat)
		(_stat_bars[stat] as ProgressBar).value = value
		(_stat_values[stat] as Label).text = str(value)
	var goal: String = service.next_goal(day)
	_goal_label.text = "PROCHAIN OBJECTIF     %s" % goal if goal != "" else ""


func _refresh_operations() -> void:
	_clear(_campaign_box)
	var chapters: Array[MissionDefinition] = service.mission_catalog.campaign()
	var next: MissionDefinition = chapters[-1]
	var done := 0
	for m: MissionDefinition in chapters:
		done += int(service.is_mission_completed(m.id))
	for m: MissionDefinition in chapters:
		if not service.is_mission_completed(m.id):
			next = m
			break
	_campaign_box.add_child(UiKit.label("OPÉRATION MÉRIDIEN    %d / %d" % [done, chapters.size()], 25, UiKit.MINT, "strong"))
	var title := "Chapitre %d   ·   %s" % [next.chapter, next.title] if done < chapters.size() else "Terminée. Visez toutes les médailles."
	_campaign_box.add_child(UiKit.label(title, 34, UiKit.TEXT, "strong"))
	var open := UiKit.button("OUVRIR LE DOSSIER", 31, "primary", 84)
	open.pressed.connect(desk_requested.emit.bind(false))
	_campaign_box.add_child(open)
	_refresh_daily()
	_clear(_mission_box)
	var valid: bool = chosen_mission == FREE_SURVIVAL or chosen_mission == DailyContract.ID
	_add_mission(FREE_SURVIVAL, "SURVIE LIBRE   ·   RECORD %s" % SurvivalHud.format_score(service.data.best_score))
	for m: MissionDefinition in service.mission_catalog.missions:
		if m.is_operation():
			continue
		valid = valid or m.id == chosen_mission
		var reward: Dictionary = RewardCalculator.mission_reward(service.economy, m)
		_add_mission(m.id, "%s   ·   %s" % [m.display_name, "TERMINÉE" if service.is_mission_completed(m.id) else "%d CR" % reward["credits"]])
	if not valid:
		_choose(FREE_SURVIVAL)
	_refresh_play()


func _refresh_daily() -> void:
	_clear(_daily_box)
	var contract: MissionDefinition = DailyContract.build(day)
	var done: bool = service.is_daily_done(day)
	var reward: Dictionary = service.daily_reward(day)
	var streak: int = service.data.daily_streak if done or service.next_streak(day) > 1 else 0
	_daily_box.add_child(UiKit.label("CONTRAT DU JOUR" + ("    SÉRIE %d J" % streak if streak > 0 else ""), 25, UiKit.CYAN, "strong"))
	var traits: PackedStringArray = [["PHOTO", "FRAPPE", "ÉCOUTE", "FILATURE"][contract.objective - MissionDefinition.Objective.PHOTO]]
	if contract.night:
		traits.append("NUIT")
	if contract.storm:
		traits.append("ORAGE")
	_daily_box.add_child(UiKit.label("%s   ·   %s" % [contract.title, " + ".join(traits)], 31, UiKit.TEXT, "strong"))
	var text := "TERMINÉ   ·   REVENEZ DEMAIN" if done else "ACCEPTER   ·   +%d CR" % reward["credits"]
	var b := UiKit.toggle(text, 28, 74)
	b.button_group = _mission_group
	b.set_pressed_no_signal(chosen_mission == DailyContract.ID)
	b.pressed.connect(_choose.bind(DailyContract.ID))
	_daily_box.add_child(b)


func _add_mission(id: StringName, text: String) -> void:
	var b := UiKit.toggle(text, 26, 62)
	b.button_group = _mission_group
	b.set_pressed_no_signal(chosen_mission == id)
	b.pressed.connect(_choose.bind(id))
	_mission_box.add_child(b)


func _choose(id: StringName) -> void:
	chosen_mission = id
	_refresh_play()


func _refresh_play() -> void:
	match chosen_mission:
		FREE_SURVIVAL: _play_button.text = "DÉCOLLER   ·   SURVIE"
		DailyContract.ID: _play_button.text = "DÉCOLLER   ·   CONTRAT"
		_: _play_button.text = "DÉCOLLER   ·   MISSION"


func _refresh_aircraft() -> void:
	_clear(_aircraft_box)
	for def: AircraftDefinition in service.aircraft_catalog.aircraft:
		var state := "VERROUILLÉ"
		if service.data.selected_aircraft == String(def.id):
			state = "ACTIF"
		elif service.is_unlocked(def.id):
			state = "DISPONIBLE"
		var b := UiKit.toggle("%s   ·   %s" % [def.display_name, state], 27, 68)
		b.set_pressed_no_signal(def.id == previewed)
		b.pressed.connect(preview.bind(def.id))
		_aircraft_box.add_child(b)
	var shown: AircraftDefinition = service.aircraft_catalog.find(previewed)
	var missing: int = shown.unlock_medals - service.medal_count()
	_acquire_button.disabled = false
	if service.data.selected_aircraft == String(previewed):
		_acquire_button.text = "AVION ACTIF"
		_acquire_button.disabled = true
	elif service.is_unlocked(previewed):
		_acquire_button.text = "CHOISIR CET AVION"
	elif missing > 0:
		_acquire_button.text = "ENCORE %d MÉDAILLE%s" % [missing, "S" if missing > 1 else ""]
		_acquire_button.disabled = true
	else:
		_acquire_button.text = "ACHETER   ·   %s CR" % SurvivalHud.format_score(shown.unlock_cost_credits)
		_acquire_button.disabled = not service.inventory.can_afford(shown.unlock_cost_credits)


func _refresh_workshop() -> void:
	_clear(_workshop_box)
	_upgrade_button = null
	var def: AircraftDefinition = service.selected_aircraft()
	for upgrade: UpgradeDefinition in def.upgrades:
		_add_upgrade(def, upgrade)
	_clear(_livery_box)
	var level: int = service.pilot_level()
	var active: StringName = service.livery(def.id)
	for livery: Dictionary in Livery.ALL:
		var open: bool = Livery.is_unlocked(livery["id"], level)
		var b := UiKit.button(livery["name"] if open else "NIV %d" % livery["level"], 22, "secondary", 62)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not open
		var chosen: bool = livery["id"] == active
		var hull: Color = livery["hull"]
		for state: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UiKit.box(hull, 14, livery["accent"], 6 if chosen else 2))
		var ink: Color = UiKit.INK if hull.get_luminance() > 0.45 else Color.WHITE
		for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(key, ink)
		b.pressed.connect(livery_requested.emit.bind(def.id, livery["id"]))
		_livery_box.add_child(b)


func _add_upgrade(def: AircraftDefinition, upgrade: UpgradeDefinition) -> void:
	var level: int = service.upgrade_level(def.id, upgrade.id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_workshop_box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var title := UiKit.label("%s   NIV %d / %d" % [upgrade.display_name, level, upgrade.max_level], 26, UiKit.TEXT, "strong")
	words.add_child(title)
	var now: int = roundi(level * upgrade.effect_per_level * 100.0)
	var next: int = roundi((level + 1) * upgrade.effect_per_level * 100.0)
	var effect: String = upgrade.effect_text % (now if level >= upgrade.max_level else next)
	words.add_child(UiKit.label(effect, 23, UiKit.DIM))
	var cost: Dictionary = service.next_upgrade_cost(def.id, upgrade.id)
	var b := UiKit.button("NIVEAU MAX", 23, "primary", 78)
	b.custom_minimum_size.x = 214
	b.disabled = true
	if not cost.is_empty():
		var parts: PackedStringArray = ["%d CR" % cost["credits"]]
		for key: String in cost["materials"]:
			if cost["materials"][key] > 0:
				parts.append("%d %s" % [cost["materials"][key], MaterialLabels.label(key, cost["materials"][key]).to_upper()])
		b.text = "\n".join(parts)
		b.disabled = not service.inventory.can_afford(cost["credits"], cost["materials"])
	b.pressed.connect(upgrade_requested.emit.bind(def.id, upgrade.id))
	row.add_child(b)
	if _upgrade_button == null:
		_upgrade_button = b
		_upgrade_title = title


# --- Construction -------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_top = 18
	bar.offset_bottom = 112
	var style := UiKit.box(UiKit.PANEL, 24, UiKit.LINE, 2)
	style.set_content_margin_all(8)
	style.content_margin_right = 30
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	bar.add_child(row)
	var back := UiKit.button("‹  MENU", 30, "secondary", 74)
	back.custom_minimum_size.x = 216
	back.pressed.connect(back_requested.emit)
	row.add_child(back)
	var pilot := VBoxContainer.new()
	pilot.alignment = BoxContainer.ALIGNMENT_CENTER
	pilot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pilot)
	_pilot_label = UiKit.label("", 28, UiKit.TEXT, "strong")
	pilot.add_child(_pilot_label)
	_xp_bar = _bar(UiKit.CYAN, 8)
	_xp_bar.max_value = 1.0
	_xp_bar.custom_minimum_size.x = 340
	_xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pilot.add_child(_xp_bar)
	_medals_label = UiKit.label("", 28, UiKit.GOLD, "strong")
	_credits_label = UiKit.label("", 28, UiKit.TEXT, "strong")
	_materials_label = UiKit.label("", 28, UiKit.DIM, "strong")
	for l: Label in [_medals_label, _credits_label, _materials_label]:
		row.add_child(l)


func _build_tabs() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	column.position = Vector2(24, 134)
	column.custom_minimum_size.x = 296
	for i: int in TABS.size():
		var b := UiKit.toggle(TABS[i], 29, 92)
		b.pressed.connect(open_tab.bind(i))
		column.add_child(b)
		_tab_buttons.append(b)


## Nom, spécialité et statistiques de l'avion exposé.
func _build_showcase() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(UiKit.INK, 0.0))
	fade.set_color(1, Color(UiKit.INK, 0.94))
	var veil := TextureRect.new()
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.width = 4
	tex.height = 64
	tex.fill_to = Vector2(0, 0.7)
	veil.texture = tex
	veil.stretch_mode = TextureRect.STRETCH_SCALE
	veil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	move_child(veil, 0)
	veil.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	veil.offset_top = -430
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 40
	box.offset_right = 1190
	box.offset_top = -310
	box.offset_bottom = -30
	box.alignment = BoxContainer.ALIGNMENT_END
	add_child(box)
	_name_label = UiKit.label("", 58, UiKit.TEXT, "title")
	_sub_label = UiKit.label("", 26, UiKit.DIM, "strong")
	_specialty_label = UiKit.label("", 27, UiKit.TEXT)
	var stats := GridContainer.new()
	stats.columns = 3
	stats.add_theme_constant_override("h_separation", 34)
	stats.add_theme_constant_override("v_separation", 6)
	_goal_label = UiKit.label("", 26, UiKit.GOLD, "strong")
	_message_label = UiKit.label("", 28, UiKit.RED, "strong")
	for node: Control in [_message_label, _name_label, _sub_label, _specialty_label, stats, _goal_label]:
		box.add_child(node)
	for stat: StringName in AircraftDefinition.STAT_IDS:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size.x = 330
		var head := HBoxContainer.new()
		var caption := UiKit.label(AircraftDefinition.STAT_LABELS[stat], 21, UiKit.DIM, "strong")
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := UiKit.label("", 23, UiKit.TEXT, "strong")
		head.add_child(caption)
		head.add_child(value)
		cell.add_child(head)
		var bar := _bar(UiKit.CYAN, 9)
		cell.add_child(bar)
		stats.add_child(cell)
		_stat_bars[stat] = bar
		_stat_values[stat] = value


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -24 - PANEL_WIDTH
	panel.offset_right = -24
	panel.offset_top = 134
	panel.offset_bottom = -168
	panel.add_theme_stylebox_override("panel", UiKit.panel())
	add_child(panel)
	for i: int in TABS.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		panel.add_child(page)
		_pages.append(page)
	_campaign_box = _section(_pages[0])
	_pages[0].add_child(HSeparator.new())
	_daily_box = _section(_pages[0])
	_pages[0].add_child(HSeparator.new())
	_pages[0].add_child(UiKit.label("ENTRAÎNEMENT", 25, UiKit.DIM, "strong"))
	_mission_box = _section(_pages[0])
	_pages[1].add_child(UiKit.label("FLOTTE", 25, UiKit.DIM, "strong"))
	_aircraft_box = _section(_pages[1])
	_acquire_button = UiKit.button("", 32, "primary", 96)
	_acquire_button.pressed.connect(_on_acquire)
	_pages[1].add_child(_acquire_button)
	var tip := UiKit.label("Chaque chapitre offre trois médailles : objectif, fantôme et signaux. Elles ouvrent l’accès aux avions.", 25, UiKit.DIM)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pages[1].add_child(tip)
	_pages[2].add_child(UiKit.label("AMÉLIORATIONS DE L’AVION ACTIF", 25, UiKit.DIM, "strong"))
	_workshop_box = _section(_pages[2])
	_pages[2].add_child(UiKit.label("LIVRÉES", 25, UiKit.DIM, "strong"))
	_livery_box = GridContainer.new()
	_livery_box.columns = 3
	_livery_box.add_theme_constant_override("h_separation", 10)
	_livery_box.add_theme_constant_override("v_separation", 10)
	_pages[2].add_child(_livery_box)
	_play_button = UiKit.button("DÉCOLLER", 42, "primary", 124)
	add_child(_play_button)
	_play_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_play_button.offset_left = -24 - PANEL_WIDTH
	_play_button.offset_right = -24
	_play_button.offset_top = -148
	_play_button.offset_bottom = -24
	_play_button.pressed.connect(func() -> void: play_requested.emit(chosen_mission))


func _section(page: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	page.add_child(box)
	return box


func _bar(color: Color, height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.step = 0.001
	bar.custom_minimum_size.y = height
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", UiKit.box(Color("#1b3a55"), 0))
	bar.add_theme_stylebox_override("fill", UiKit.box(color, 0))
	return bar


func _build_settings(page: VBoxContainer) -> void:
	_clear(page)
	page.add_child(UiKit.label("SON", 25, UiKit.DIM, "strong"))
	for entry: Array in [["Musique", &"Music"], ["Effets", &"SFX"], ["Ambiance", &"Ambience"]]:
		page.add_child(UiKit.label(entry[0], 28, UiKit.TEXT, "strong"))
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size.y = 58
		slider.focus_mode = Control.FOCUS_NONE
		slider.value = AudioCue.volume(entry[1])
		slider.value_changed.connect(func(v: float) -> void: AudioCue.set_volume(entry[1], v))
		slider.drag_ended.connect(func(_changed: bool) -> void: AudioCue.save_volumes())
		page.add_child(slider)
	page.add_child(UiKit.label("PILOTAGE", 25, UiKit.DIM, "strong"))
	for entry: Array in [["Inverser haut et bas", "invert_vertical", false], ["Vibrations", "vibration", true], ["Ralentis", "slow_motion", true]]:
		var b := UiKit.toggle("", 28, 78)
		b.set_pressed_no_signal(service.setting(entry[1], entry[2]))
		_caption(b, entry[0])
		b.toggled.connect(func(on: bool) -> void:
			_caption(b, entry[0])
			service.set_setting(entry[1], on))
		page.add_child(b)


static func _caption(b: Button, title: String) -> void:
	b.text = "%s   ·   %s" % [title, "OUI" if b.button_pressed else "NON"]


func _on_acquire() -> void:
	if service.is_unlocked(previewed):
		aircraft_selected.emit(previewed)
	else:
		aircraft_purchase_requested.emit(previewed)
