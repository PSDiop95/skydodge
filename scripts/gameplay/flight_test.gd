extends Node3D
## Scène de validation Phases 2-4 : pilotage + caméra au-dessus d'un océan provisoire,
## menaces, dégâts et systèmes de survie (boost, leurres, esquive). Combine les entrées (joystick prioritaire, clavier en secours),
## gère la pause, relie menaces/dégâts/effets par signaux et recycle des repères
## latéraux pour rendre la vitesse perceptible.
## Après destruction : réapparition automatique de TEST (la fin de partie est en Phase 5).

const MARKER_SPACING: float = 40.0
const MARKER_COUNT: int = 16
const MARKER_SIDE_X: float = 20.0
## Délai avant la réapparition de test après destruction (s).
const TEST_RESPAWN_DELAY: float = 3.0

@onready var aircraft: PlayerAircraft = $PlayerAircraft
@onready var camera: ChaseCamera = $ChaseCamera
@onready var ocean: MeshInstance3D = $Ocean
@onready var controls: FlightControls = $FlightControls
@onready var threats: ThreatManager = $ThreatManager
@onready var explosions: ExplosionPool = $Explosions
@onready var health: AircraftHealth = $PlayerAircraft/Health
@onready var gauge: ResistanceGauge = $TestHud/ResistanceGauge
@onready var boost: BoostController = $PlayerAircraft/Boost
@onready var flares: FlareController = $PlayerAircraft/Flares
@onready var dodge: DodgeController = $PlayerAircraft/Dodge

var _markers: Array[MeshInstance3D] = []
var _respawn_left: float = 0.0
var _boost_held: bool = false


func _ready() -> void:
	_enter_playing()
	camera.set_target(aircraft)
	controls.pause_requested.connect(_toggle_pause)
	_spawn_markers()
	gauge.bind(health)
	health.destroyed.connect(_on_aircraft_destroyed)
	threats.threat_impacted.connect(_on_threat_impacted)
	threats.threat_expired.connect(_on_threat_expired)
	flares.threat_source = threats
	controls.bind_survival(boost, flares, dodge)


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
	# L'océan suit l'avion ; sa texture est en coordonnées monde donc ne glisse pas.
	ocean.global_position = Vector3(aircraft.global_position.x, 0.0, aircraft.global_position.z)
	_recycle_markers()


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


func _spawn_markers() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 24.0, 1.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.45, 0.2)
	mesh.material = mat
	for i: int in MARKER_COUNT:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side: float = MARKER_SIDE_X if i % 2 == 0 else -MARKER_SIDE_X
		m.position = Vector3(side, 12.0, -float(i / 2) * MARKER_SPACING)
		add_child(m)
		_markers.append(m)


func _recycle_markers() -> void:
	var span: float = float(MARKER_COUNT / 2) * MARKER_SPACING
	for m: MeshInstance3D in _markers:
		if m.position.z > aircraft.position.z + 20.0:
			m.position.z -= span


func _on_threat_impacted(threat: Threat) -> void:
	explosions.flash(aircraft.global_position)
	explosions.spawn(threat.global_position, 3.5, 0.5)


func _on_threat_expired(threat: Threat) -> void:
	# Autodestruction visible seulement si la menace est encore devant le joueur.
	if threat.detonated_on_decoy or threat.global_position.z < aircraft.global_position.z:
		explosions.spawn(threat.global_position, 2.5, 0.45, Color(0.9, 0.8, 0.6))


func _on_aircraft_destroyed() -> void:
	explosions.spawn(aircraft.global_position, 9.0, 1.1)
	aircraft.set_process(false)
	threats.auto_spawn = false
	_respawn_left = TEST_RESPAWN_DELAY


## Outil de TEST : remet l'avion en vol (remplacé par la fin de partie en Phase 5).
func respawn_for_test() -> void:
	_respawn_left = 0.0
	threats.clear_all()
	threats.reset_timers()
	threats.auto_spawn = true
	health.reset()
	boost.reset()
	flares.reset()
	dodge.reset()
	aircraft.velocity = Vector3.ZERO
	aircraft.position = Vector3(aircraft.bounds.center().x, aircraft.bounds.center().y, aircraft.position.z)
	aircraft.set_process(true)
	camera.snap()
