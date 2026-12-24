extends Node3D
## Scène de validation : vol libre 3D au-dessus d'un océan provisoire, menaces, dégâts
## et systèmes de survie (boost, leurres, esquive). Combine les entrées (joystick
## prioritaire, clavier en secours), gère la pause, relie menaces/dégâts/effets par
## signaux. Des bouées en grille recyclée rendent la vitesse et les virages perceptibles.
## Après destruction : réapparition automatique de TEST (la fin de partie est en Phase 5).

## Point de réapparition de test (centre de la zone, à plat, cap 0).
const RESPAWN_POSITION: Vector3 = Vector3(0.0, 40.0, 0.0)
## Délai avant la réapparition de test après destruction (s).
const TEST_RESPAWN_DELAY: float = 3.0
## Rayon de l'avion pour les collisions avec le décor (m) : un peu moins que la demi-envergure,
## pour qu'un frôlement visuel ne soit pas sanctionné.
const CRASH_RADIUS: float = 1.5
## Taille de la gerbe d'eau quand l'avion s'abîme en mer (m).
const SPLASH_SIZE: float = 12.0
const SPLASH_COLOR := Color(0.9, 0.96, 1.0)

@onready var aircraft: PlayerAircraft = $PlayerAircraft
@onready var camera: ChaseCamera = $ChaseCamera
@onready var ocean: MeshInstance3D = $Ocean
@onready var scenery: OceanScenery = $Scenery
@onready var controls: FlightControls = $FlightControls
@onready var threats: ThreatManager = $ThreatManager
@onready var explosions: ExplosionPool = $Explosions
@onready var health: AircraftHealth = $PlayerAircraft/Health
@onready var gauge: ResistanceGauge = $TestHud/ResistanceGauge
@onready var boost: BoostController = $PlayerAircraft/Boost
@onready var flares: FlareController = $PlayerAircraft/Flares
@onready var dodge: DodgeController = $PlayerAircraft/Dodge

var markers: ReferenceMarkers
var spray: WaterSpray
var vortices: WingVortices
## Nature du décor percuté lors du dernier crash ("" si aucun).
var crashed_into: String = ""
var _respawn_left: float = 0.0
var _boost_held: bool = false


func _ready() -> void:
	scenery.apply_variant(_initial_variant())
	_enter_playing()
	camera.set_target(aircraft)
	controls.pause_requested.connect(_toggle_pause)
	markers = ReferenceMarkers.new()
	markers.name = &"ReferenceMarkers"
	markers.show_markers = false  # plus de bâtons : les décors donnent les repères de vitesse
	add_child(markers)
	markers.ocean = ocean
	markers.set_target(aircraft)
	gauge.bind(health)
	health.destroyed.connect(_on_aircraft_destroyed)
	threats.threat_impacted.connect(_on_threat_impacted)
	threats.threat_expired.connect(_on_threat_expired)
	threats.threat_spawned.connect(_on_threat_spawned_audio)
	GameManager.state_changed.connect(_on_state_audio)
	AudioCue.gameplay(true)
	AudioCue.music(&"gameplay")
	flares.threat_source = threats
	controls.bind_survival(boost, flares, dodge)
	var hud_obstacles: Array[Control] = [gauge]
	controls.bind_threats(camera, threats, hud_obstacles)
	spray = WaterSpray.new()
	spray.name = &"WaterSpray"
	spray.target = aircraft
	spray.water_level = aircraft.zone.water_level
	add_child(spray)
	_setup_wind()
	if get_node("/root/SceneTransit").is_covered():
		# Le cache opaque couvre cette première image du ciel et du HUD.
		var layers := camera.cull_mask
		camera.cull_mask = 0
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		camera.cull_mask = layers
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
	_warm_shaders.call_deferred()


## Vent : secousses du modèle, tourbillons d'aile, filets d'air, mer orientée.
## Les nuages et les fumées lisent le vent eux-mêmes (Wind).
func _setup_wind() -> void:
	var buffet := WindBuffet.new()
	buffet.name = &"WindBuffet"
	buffet.aircraft = aircraft
	buffet.boost = boost
	aircraft.add_child(buffet)
	vortices = WingVortices.new()
	vortices.name = &"WingVortices"
	vortices.aircraft = aircraft
	vortices.boost = boost
	vortices.visual = aircraft.get_node(aircraft.visual_path)
	aircraft.add_child(vortices)
	var streaks := WindStreaks.new()
	streaks.name = &"WindStreaks"
	streaks.target = aircraft
	add_child(streaks)
	var wind: WindProfile = Wind.profile()
	var d: Vector3 = wind.direction()
	var water: ShaderMaterial = ocean.get_active_material(0) as ShaderMaterial
	if water != null:
		water.set_shader_parameter(&"wind_dir", Vector2(d.x, d.z))
		water.set_shader_parameter(&"wind_strength", clampf(wind.speed / 20.0, 0.0, 1.0))


## Dessine une fois menaces, traînées et explosion avant qu'elles n'apparaissent en jeu.
func _warm_shaders() -> void:
	var scenes: Array[PackedScene] = [threats.air_to_air_scene, threats.surface_to_air_scene,
		threats.kamikaze_scene]
	ShaderWarmup.run(self, camera, scenes, explosions)


func _initial_variant() -> int:
	return 0


func _enter_playing() -> void:
	if GameManager.current_state == GameManager.State.BOOT:
		GameManager.change_state(GameManager.State.MAIN_MENU)
	if GameManager.current_state != GameManager.State.PLAYING:
		GameManager.change_state(GameManager.State.PLAYING)


func _process(delta: float) -> void:
	if _respawn_left > 0.0:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			respawn_for_test()
	aircraft.input_vector = controls.get_flight_input()
	_read_survival_input()
	_check_crash()


## Traduit les actions d'InputMap (boutons tactiles ou clavier) en commandes de survie.
## Le boost suit l'état « tenu » (et non les fronts) : un relâchement pendant la pause
## n'est jamais perdu.
func _read_survival_input() -> void:
	if health.is_destroyed():
		boost.release()
		# Mémorise l'état tenu : un bouton gardé appuyé pendant la destruction ne
		# relance pas le boost à la réapparition (un nouvel appui est nécessaire).
		_boost_held = Input.is_action_pressed(&"boost")
		return
	var held: bool = Input.is_action_pressed(&"boost")
	if held and not _boost_held:
		boost.press()
	elif not held and _boost_held:
		boost.release()
	_boost_held = held
	if Input.is_action_just_pressed(&"flares"):
		flares.deploy()
	if Input.is_action_just_pressed(&"dodge"):
		dodge.try_dodge(aircraft.input_vector, aircraft.bank)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	if GameManager.current_state == GameManager.State.PLAYING:
		GameManager.change_state(GameManager.State.PAUSED)
	elif GameManager.current_state == GameManager.State.PAUSED:
		GameManager.change_state(GameManager.State.PLAYING)


## Alerte sonore dès l'apparition d'un missile (le drone est visible mais silencieux).
func _on_threat_spawned_audio(_threat: Threat, type: ThreatManager.Type) -> void:
	if type != ThreatManager.Type.KAMIKAZE:
		AudioCue.play(&"missile_alert")


func _on_state_audio(_previous: GameManager.State, current: GameManager.State) -> void:
	AudioCue.gameplay(current == GameManager.State.PLAYING)


func _exit_tree() -> void:
	if GameManager.state_changed.is_connected(_on_state_audio):
		GameManager.state_changed.disconnect(_on_state_audio)
	AudioCue.gameplay(false)


func _on_threat_impacted(threat: Threat) -> void:
	AudioCue.play(&"impact")
	AudioCue.play(&"explosion")
	explosions.flash(aircraft.global_position)
	explosions.spawn(threat.global_position, 3.5, 0.5)


## Distance maximale à laquelle l'expiration d'une menace produit une explosion visible.
const EXPIRY_EXPLOSION_RANGE: float = 250.0


func _on_threat_expired(threat: Threat) -> void:
	# Autodestruction visible seulement si la menace est devant le joueur (selon son cap)
	# et assez proche pour être vue (pas pour un retrait par distance, à 700 m).
	var rel: Vector3 = threat.global_position - aircraft.global_position
	var ahead: bool = rel.dot(aircraft.forward()) > 0.0 and rel.length() < EXPIRY_EXPLOSION_RANGE
	if threat.detonated_on_decoy or ahead:
		explosions.spawn(threat.global_position, 2.5, 0.45, Color(0.9, 0.8, 0.6))
		AudioCue.play(&"explosion")


func _on_aircraft_destroyed() -> void:
	_play_destruction()
	_respawn_left = TEST_RESPAWN_DELAY


## Collision avec un décor solide (île, aiguille, récif, plateforme, navire) : l'avion
## s'écrase, quelle que soit sa résistance (esquive comprise). L'eau, elle, tue au contact
## via `FlightZone.water_damage` (≥ résistance max).
func _check_crash() -> void:
	if health.state == AircraftHealth.State.DESTROYED or not aircraft.is_processing():
		return
	var kind: String = scenery.hit_test(aircraft.global_position, CRASH_RADIUS)
	if kind != "":
		crashed_into = kind
		health.apply_damage(health.resistance, scenery)


## Explosion de l'avion, avion figé, apparitions automatiques coupées.
## Partagé avec la fin de partie du mode Survie (survival_level.gd).
func _play_destruction() -> void:
	AudioCue.play(&"destroyed")
	explosions.spawn(aircraft.global_position, 9.0, 1.1)
	if aircraft.touching_water or aircraft.position.y <= aircraft.zone.min_altitude():
		# Gerbe blanche : l'avion s'abîme en mer.
		explosions.spawn(aircraft.global_position, SPLASH_SIZE, 1.4, SPLASH_COLOR)
	aircraft.set_process(false)
	threats.auto_spawn = false


## Outil de TEST : remet l'avion en vol (le mode Survie utilise la fin de partie).
func respawn_for_test() -> void:
	_respawn_left = 0.0
	_reset_world()
	threats.reset_timers()
	threats.auto_spawn = true


## Monde remis à neuf : menaces retirées, avion et systèmes de survie réinitialisés
## au point de départ, caméra recalée. Ne relance aucune apparition.
func _reset_world() -> void:
	crashed_into = ""
	threats.clear_all()
	health.reset()
	boost.reset()
	flares.reset()
	dodge.reset()
	aircraft.reset_orientation(RESPAWN_POSITION, 0.0)
	aircraft.set_process(true)
	camera.snap()
