extends "res://scripts/gameplay/flight_test.gd"
## Mode Survie : même composition que la scène de vol (scène héritée de
## flight_test.tscn) ; la réapparition de test est remplacée par la boucle de jeu
## complète (score, difficulté progressive, fin de partie, résultats, rejouer).
## Les apparitions viennent du ThreatDirector (ThreatManager.auto_spawn = false).

@onready var session: SurvivalSession = $SurvivalSession
@onready var director: ThreatDirector = $ThreatDirector
@onready var hud: SurvivalHud = $SurvivalHudLayer/SurvivalHud
@onready var results: ResultsScreen = $ResultsScreen

const HANGAR_SCENE: String = "res://scenes/hangar/hangar.tscn"


func _ready() -> void:
	super._ready()
	threats.auto_spawn = false
	hud.bind(session)
	var hud_obstacles: Array[Control] = [gauge, hud]
	controls.bind_threats(camera, threats, hud_obstacles)
	session.run_ended.connect(_on_run_ended)
	results.replay_requested.connect(restart_run)
	results.hangar_requested.connect(_on_hangar_requested)
	_apply_progression()
	session.start_run()


## Avion sélectionné (améliorations comprises) et mission choisie au hangar.
func _apply_progression() -> void:
	var service: ProgressionService = ProgressionManager.service
	var def: AircraftDefinition = service.selected_aircraft()
	aircraft.profile = service.build_flight_profile(def.id)
	aircraft.reset_orientation(RESPAWN_POSITION, 0.0)
	camera.snap()
	session.set_mission(ProgressionManager.pending_mission())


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
	print("RUN_START")
