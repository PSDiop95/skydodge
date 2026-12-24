extends "res://scripts/gameplay/flight_test.gd"
## Mode Survie : même composition que la scène de vol (scène héritée de
## flight_test.tscn) ; la réapparition de test est remplacée par la boucle de jeu
## complète (score, difficulté progressive, fin de partie, résultats, rejouer).
## Les apparitions viennent du ThreatDirector (ThreatManager.auto_spawn = false).

@onready var session: SurvivalSession = $SurvivalSession
@onready var director: ThreatDirector = $ThreatDirector
@onready var hud: SurvivalHud = $SurvivalHudLayer/SurvivalHud
@onready var results: ResultsScreen = $ResultsScreen

## Échelle du rendu 3D en opération sur mobile (0,75 ailleurs) : les zones radar
## transparentes coûtent cher en pixels. Interface toujours en pleine résolution.
const OPERATION_SCALE := 0.65
const HANGAR_SCENE: String = "res://scenes/hangar/hangar.tscn"
## Ambiances tirées au sort en Survie (le jour reste le plus fréquent).
const SURVIVAL_MOODS: Array[StringName] = [&"", &"", &"dawn", &"dusk", &"storm"]

var feedback: ScreenFeedback
var operation: IslandOperation
var fx: LevelFx


func _initial_variant() -> int:
	return OceanLayout.variant_for(ProgressionManager.pending_mission())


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
	controls.quit_requested.connect(_on_quit_requested)
	session.run_ended.connect(_on_run_ended)
	results.replay_requested.connect(restart_run)
	results.hangar_requested.connect(_on_hangar_requested)
	_apply_settings()
	_apply_loadout()
	session.set_mission(ProgressionManager.pending_mission())
	session.daily_day = DailyContract.today() if ProgressionManager.pending_mission_id == DailyContract.ID else ""
	_apply_mood()
	if session.mission != null and session.mission.is_operation():
		_start_operation()
	fx = LevelFx.new()
	fx.name = &"LevelFx"
	add_child(fx)
	fx.setup(self, session, camera, operation, ProgressionManager.service.setting("slow_motion", true))
	controls.threat_indicators.obstacles.append_array(fx.obstacles())
	session.start_run()
	feedback.reset()
	fx.open(session.mission)


func _apply_settings() -> void:
	var service: ProgressionService = ProgressionManager.service
	aircraft.invert_vertical = service.setting("invert_vertical", false)
	Haptics.enabled = service.setting("vibration", true)


## Avion choisi : pilotage, survie, modèle, livrée et effets. Uniquement des copies :
## les ressources partagées ne changent jamais.
func _apply_loadout() -> void:
	var service: ProgressionService = ProgressionManager.service
	var def: AircraftDefinition = service.selected_aircraft()
	var levels: Dictionary = service.upgrade_levels(def.id)
	aircraft.profile = service.build_flight_profile(def.id)
	health.profile = def.build_resistance(health.profile, levels)
	health.reset()
	gauge.refresh(health)
	flares.profile = def.build_flares(flares.profile, levels)
	flares.reset()
	if def.boost:
		boost.profile = def.boost
	boost.reset()
	if def.dodge:
		dodge.profile = def.dodge
	dodge.reset()
	$PlayerAircraft/Visual/F16Placeholder.show_model(def.model, service.livery(def.id))
	var engine: Node3D = $PlayerAircraft/Visual/EngineEffect
	var nozzles := PackedVector3Array()
	for point: Vector3 in def.engines:
		nozzles.append(point - engine.position)
	engine.set_nozzles(nozzles, def.engine_radius)
	vortices.set_tip(def.wing_tip)
	aircraft.reset_orientation(RESPAWN_POSITION, 0.0)
	camera.snap()


## Heure et météo : imposées par la mission, tirées au sort en Survie.
func _apply_mood() -> void:
	var mission: MissionDefinition = session.mission
	var mood: StringName = &""
	if mission != null and mission.is_operation():
		mood = &"storm" if mission.storm else mission.mood
	elif DisplayServer.get_name() != "headless":
		mood = SURVIVAL_MOODS.pick_random()
	SkyMood.apply($WorldEnvironment, $Sun, $Ocean, scenery, mood)
	if mood == &"storm":
		var storm := StormFx.new()
		storm.target = aircraft
		add_child(storm)


func _start_operation() -> void:
	_lighten_render()
	var service: ProgressionService = ProgressionManager.service
	var def: AircraftDefinition = service.selected_aircraft()
	var levels: Dictionary = service.upgrade_levels(def.id)
	operation = IslandOperation.new()
	operation.exposure_rate = def.exposure_rate(levels)
	operation.focus_rate = def.focus_rate(levels)
	add_child(operation)
	operation.setup(session, scenery.main_island, camera, explosions)
	if session.mission.night:
		var optics := preload("res://scripts/environment/night_optics.gd").new()
		add_child(optics)
		optics.setup($WorldEnvironment, $Sun, $Ocean, scenery, operation.station)
		operation.infrared_changed.connect(optics.switch_mode)
		scenery.tint_clouds(Color("#1c2a45"))
		controls.threat_indicators.obstacles.append(operation.ir_button)
		var stars := NightSky.new()
		stars.camera = camera
		stars.visible = not session.mission.storm
		add_child(stars)
	operation.intel = session.mission.objective == MissionDefinition.Objective.STRIKE and service.is_mission_completed(&"prisme")
	controls.threat_indicators.obstacles.append(operation.action)
	controls.threat_indicators.obstacles.append(operation.zoom_button)
	session.run_started.connect(operation.begin)
	session.run_ending.connect(operation.finish)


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
	if DisplayServer.get_name() != "headless":
		var run_id: String = session.run_id
		await fx.close(result)
		if not is_inside_tree() or session.run_id != run_id:
			return
	fx.visible = false
	results.show_result(result, receipt, session.mission, ProgressionManager.service.next_goal(DailyContract.today()))
	if operation:
		results.show_intel(operation)


## Abandon depuis la pause : retour au hangar, sans récompense ni partie comptée.
func _on_quit_requested() -> void:
	if GameManager.current_state != GameManager.State.PAUSED:
		return
	GameManager.change_state(GameManager.State.HANGAR)
	controls.set_gameplay_enabled(false)
	SceneTransit.go(HANGAR_SCENE)


func _on_hangar_requested() -> void:
	if GameManager.current_state == GameManager.State.RESULTS:
		GameManager.change_state(GameManager.State.HANGAR)
	SceneTransit.go(HANGAR_SCENE)


## Nouvelle partie sans recharger la scène : monde remis à neuf, score et difficulté à zéro.
func restart_run() -> void:
	_reset_world()
	results.visible = false
	hud.visible = true
	fx.visible = true
	AudioCue.music(&"gameplay")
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
	var box := UiKit.box(Color("#071a2ec8"), 24, UiKit.LINE, 2)
	panel.add_theme_stylebox_override(&"panel", box)
	gauge.get_parent().add_child(panel)
	gauge.get_parent().move_child(panel, 0)
	return panel


func _lighten_render() -> void:
	if not OS.has_feature("mobile"):
		return
	var view := get_viewport()
	var normal: float = view.scaling_3d_scale
	view.scaling_3d_scale = minf(normal, OPERATION_SCALE)
	tree_exiting.connect(func() -> void: view.scaling_3d_scale = normal)
