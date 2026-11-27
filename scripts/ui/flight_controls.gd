class_name FlightControls
extends CanvasLayer
## Couche de commandes mobiles : joystick à gauche, Boost / Flares / Esquive à droite,
## Pause en haut. Phase 2 : les boutons d'action pressent leur action d'InputMap
## mais aucune mécanique n'y est encore branchée (Phase 4).

signal pause_requested

@onready var joystick: TouchJoystick = %Joystick
@onready var pause_button: TouchActionButton = %PauseButton
@onready var pause_overlay: Control = %PauseOverlay


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.pressed.connect(pause_requested.emit)
	GameManager.state_changed.connect(_on_state_changed)
	pause_overlay.visible = GameManager.current_state == GameManager.State.PAUSED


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
