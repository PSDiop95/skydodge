class_name TimeWarp
extends Node
## Ralentis brefs. Un seul propriétaire de Engine.time_scale, toujours rendu à 1 en
## quittant la scène, en pause ou en fin de partie. Inactif sans affichage (tests).

const RECOVERY := 0.25

var enabled := DisplayServer.get_name() != "headless"
var _hold: float = 0.0
var _scale: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func slow(scale: float, seconds: float) -> void:
	if not enabled:
		return
	_scale = scale
	_hold = seconds
	Engine.time_scale = scale
	set_process(true)


func clear() -> void:
	_hold = 0.0
	Engine.time_scale = 1.0
	set_process(false)


func _process(delta: float) -> void:
	if get_tree().paused:
		clear()
		return
	# Temps réel : `delta` est déjà réduit par l'échelle courante.
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _hold > 0.0:
		_hold -= real
		return
	Engine.time_scale = move_toward(Engine.time_scale, 1.0, (1.0 - _scale) * real / RECOVERY)
	if Engine.time_scale >= 1.0:
		clear()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
