extends "res://scripts/gameplay/flight_test.gd"
## Mode Survie : même composition que la scène de vol (scène héritée de
## flight_test.tscn) ; la réapparition de test est remplacée par la boucle de jeu
## complète (score, difficulté progressive, fin de partie, résultats, rejouer).
## Les apparitions viennent du ThreatDirector (ThreatManager.auto_spawn = false).

@onready var session: SurvivalSession = $SurvivalSession
@onready var director: ThreatDirector = $ThreatDirector
@onready var hud: SurvivalHud = $SurvivalHudLayer/SurvivalHud
@onready var results: ResultsScreen = $ResultsScreen

var feedback: ScreenFeedback

const HANGAR_SCENE: String = "res://scenes/hangar/hangar.tscn"


func _ready() -> void:
	super._ready()
	threats.auto_spawn = false
	hud.bind(session)
	feedback = ScreenFeedback.new()
	feedback.name = &"ScreenFeedback"
	add_child(feedback)
	feedback.bind(health, boost, threats, director)
	var backdrop: Panel = _make_top_backdrop()
	var hud_obstacles: Array[Control] = [gauge, hud, backdrop, feedback.alert_label, feedback.level_label]
	controls.bind_threats(camera, threats, hud_obstacles)
	session.run_ended.connect(_on_run_ended)
	results.replay_requested.connect(restart_run)
	results.hangar_requested.connect(_on_hangar_requested)
	_apply_progression()
	session.start_run()
	feedback.reset()


## Avion sélectionné (améliorations comprises) et mission choisie au hangar.
func _apply_progression() -> void:
	var service: ProgressionService = ProgressionManager.service
	var def: AircraftDefinition = service.selected_aircraft()
	aircraft.profile = service.build_flight_profile(def.id)
	aircraft.reset_orientation(RESPAWN_POSITION, 0.0)
	camera.snap()
	session.set_mission(ProgressionManager.pending_mission())
	scenery.apply_variant(OceanLayout.variant_for(session.mission))


## Destruction : effets existants, puis la session prend la main (pas de réapparition).
func _on_aircraft_destroyed() -> void:
	_play_destruction()


func _on_run_ended(result: Dictionary) -> void:
	# Trace lisible via `adb logcat -s godot:*` (validation sur appareil).
	print("RUN_END score=%d time=%.1f distance=%.0f level=%d avoided=%d dodged=%d" % [
		result["score"], result["time"], result["distance"], result["level"],
		result["avoided"], result["dodged"]])
	if not GameManager.change_state(GameManager.State.RESULTS):
		push_warning("SurvivalLevel: passage aux résultats refusé depuis %s" % GameManager.state_name())
	controls.set_gameplay_enabled(false)
	hud.visible = false
	# Récompenses créditées UNE fois (clé : run_id) et sauvegardées avant l'affichage.
	var receipt: Dictionary = ProgressionManager.service.apply_run_result(result)
	print("RUN_REWARD credits=%d duplicate=%s" % [receipt.get("credits", 0), receipt.get("duplicate", false)])
	results.show_result(result, receipt, session.mission)


func _on_hangar_requested() -> void:
	if GameManager.current_state == GameManager.State.RESULTS:
		GameManager.change_state(GameManager.State.HANGAR)
	get_tree().change_scene_to_file(HANGAR_SCENE)


## Nouvelle partie sans recharger la scène : monde remis à neuf, score et difficulté à zéro.
func restart_run() -> void:
	_reset_world()
	results.visible = false
	hud.visible = true
	controls.set_gameplay_enabled(true)
	if GameManager.current_state == GameManager.State.RESULTS:
		GameManager.change_state(GameManager.State.PLAYING)
	session.start_run()
	feedback.reset()
	print("RUN_START")


## Bandeau sombre derrière la jauge et la ligne score/temps : le texte blanc reste lisible
## sur le ciel clair. Premier enfant de TestHud, donc dessiné sous la jauge et le HUD.
func _make_top_backdrop() -> Panel:
	var panel := Panel.new()
	panel.name = "TopBackdrop"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.offset_left = gauge.offset_left - 24.0
	panel.offset_right = gauge.offset_right + 24.0
	panel.offset_top = gauge.offset_top - 14.0
	panel.offset_bottom = hud.offset_bottom + 6.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.02, 0.06, 0.14, 0.55)
	box.set_corner_radius_all(18)
	panel.add_theme_stylebox_override(&"panel", box)
	gauge.get_parent().add_child(panel)
	gauge.get_parent().move_child(panel, 0)
	return panel
