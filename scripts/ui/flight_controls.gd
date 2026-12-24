class_name FlightControls
extends CanvasLayer
## Couche de commandes mobiles : joystick à gauche, Boost / Flares / Esquive à droite,
## Pause en haut. Les boutons d'action pressent leur action d'InputMap ; la scène
## déclenche les mécaniques. `bind_survival` relie l'affichage des boutons aux
## systèmes de survie (lecture seule : l'UI ne modifie jamais leur état).

signal pause_requested
## Abandon demandé depuis la pause.
signal quit_requested

@onready var joystick: TouchJoystick = %Joystick
@onready var pause_button: TouchActionButton = %PauseButton
@onready var pause_overlay: Control = %PauseOverlay
@onready var boost_button: TouchActionButton = %BoostButton
@onready var flares_button: TouchActionButton = %FlaresButton
@onready var dodge_button: TouchActionButton = %DodgeButton
@onready var threat_indicators: ThreatIndicators = %ThreatIndicators
@onready var perf_label: Control = $PerfLabel

var _boost: BoostController
var _flares: FlareController
var _dodge: DodgeController
var _shown_stock: int = -1


func _ready() -> void:
	perf_label.visible = OS.is_debug_build()
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(pause_requested.emit)
	GameManager.state_changed.connect(_on_state_changed)
	pause_overlay.visible = GameManager.current_state == GameManager.State.PAUSED
	set_process(false)
	_build_pause_menu()


## Menu de pause : reprendre ou abandonner la partie sans récompense.
func _build_pause_menu() -> void:
	(pause_overlay.get_node("PauseHint") as Control).hide()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	pause_overlay.add_child(row)
	row.set_anchors_preset(Control.PRESET_CENTER)
	row.offset_left = -420
	row.offset_right = 420
	row.offset_top = 90
	row.offset_bottom = 200
	for entry: Array in [["ABANDONNER", "secondary", quit_requested], ["REPRENDRE", "primary", pause_requested]]:
		var b := UiKit.button(entry[0], 38, entry[1], 108)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect((entry[2] as Signal).emit)
		row.add_child(b)


## Relie les boutons aux systèmes de survie de l'avion (jauge, stock, cooldown).
func bind_survival(boost: BoostController, flares: FlareController, dodge: DodgeController) -> void:
	_boost = boost
	_flares = flares
	_dodge = dodge
	boost.started.connect(boost_button.flash)
	boost.activation_refused.connect(boost_button.flash.bind(true))
	flares.deployed.connect(func(_f: Flare, _n: int) -> void: flares_button.flash())
	flares.activation_refused.connect(flares_button.flash.bind(true))
	dodge.started.connect(func(_d: Vector2) -> void: dodge_button.flash())
	dodge.activation_refused.connect(dodge_button.flash.bind(true))
	set_process(true)
	refresh_survival()


func _process(_delta: float) -> void:
	refresh_survival()


## Met à jour l'état affiché des boutons (les setters ne redessinent que si besoin).
func refresh_survival() -> void:
	if _boost:
		boost_button.progress = _boost.ratio()
		boost_button.available = _boost.active or _boost.can_activate()
	if _flares:
		if _flares.stock != _shown_stock:  # évite une allocation de String par frame
			_shown_stock = _flares.stock
			flares_button.badge = str(_shown_stock)
		flares_button.available = _flares.stock > 0
		flares_button.progress = _flares.recharge_progress() if _flares.stock < _flares.profile.max_stock else -1.0
	if _dodge:
		dodge_button.available = _dodge.is_available()
		dodge_button.progress = _dodge.availability() if not _dodge.is_available() else -1.0


## Branche les indicateurs hors écran. `extra_obstacles` : éléments de HUD extérieurs à
## cette couche (ex. jauge de résistance) à ne jamais recouvrir.
func bind_threats(camera: Camera3D, source: ThreatManager, extra_obstacles: Array[Control] = []) -> void:
	threat_indicators.camera = camera
	threat_indicators.source = source
	threat_indicators.joystick = joystick
	var obs: Array[Control] = [boost_button, flares_button, dodge_button, pause_button, perf_label]
	obs.append_array(extra_obstacles)
	threat_indicators.obstacles = obs


## Affiche ou masque les commandes de vol (écran de résultats). Masquées, elles
## n'interceptent plus aucun toucher : le joystick lit `_input` sans tenir compte de
## la visibilité, il est donc coupé explicitement ; les boutons, eux, la vérifient.
func set_gameplay_enabled(enabled: bool) -> void:
	visible = enabled
	joystick.set_process_input(enabled)
	if not enabled:
		joystick.release()
		for b: Node in get_tree().get_nodes_in_group(&"action_buttons"):
			(b as TouchActionButton).release()
		pause_button.release()


## Entrée de pilotage combinée : joystick s'il est tenu, sinon clavier.
func get_flight_input() -> Vector2:
	if joystick.is_active():
		return joystick.output
	return Input.get_vector(&"move_left", &"move_right", &"move_down", &"move_up")


func _on_state_changed(_previous: GameManager.State, current: GameManager.State) -> void:
	var paused: bool = current == GameManager.State.PAUSED
	pause_overlay.visible = paused
	if paused:
		joystick.release()
		for b: Node in get_tree().get_nodes_in_group(&"action_buttons"):
			(b as TouchActionButton).release()
