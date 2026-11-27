extends Node3D
## Scène de validation Phase 2 : pilotage + caméra au-dessus d'un océan provisoire.
## Combine les entrées (joystick prioritaire, clavier en secours), gère la pause
## et recycle des repères latéraux pour rendre la vitesse perceptible.

const MARKER_SPACING: float = 40.0
const MARKER_COUNT: int = 16
const MARKER_SIDE_X: float = 20.0

@onready var aircraft: PlayerAircraft = $PlayerAircraft
@onready var camera: ChaseCamera = $ChaseCamera
@onready var ocean: MeshInstance3D = $Ocean
@onready var controls: FlightControls = $FlightControls

var _markers: Array[MeshInstance3D] = []


func _ready() -> void:
	_enter_playing()
	camera.set_target(aircraft)
	controls.pause_requested.connect(_toggle_pause)
	_spawn_markers()


func _enter_playing() -> void:
	if GameManager.current_state == GameManager.State.BOOT:
		GameManager.change_state(GameManager.State.MAIN_MENU)
	if GameManager.current_state != GameManager.State.PLAYING:
		GameManager.change_state(GameManager.State.PLAYING)


func _process(_delta: float) -> void:
	aircraft.input_vector = controls.get_flight_input()
	# L'océan suit l'avion ; sa texture est en coordonnées monde donc ne glisse pas.
	ocean.global_position = Vector3(aircraft.global_position.x, 0.0, aircraft.global_position.z)
	_recycle_markers()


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
