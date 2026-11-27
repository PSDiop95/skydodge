class_name SamLauncher
extends Node3D
## Lanceur sol-air PROVISOIRE, indépendant de son missile dans l'arbre de scène :
## il reste en place quand le missile est détruit, puis s'enfonce dans l'eau en
## s'aplatissant pendant `retire_duration` (aucune disparition brutale).
## Ne dépend que de ses propres appels : `deploy()`, `set_warning()`, `retire()`.

## Durée de l'animation de retrait (s).
@export_range(0.1, 5.0, 0.05) var retire_duration: float = 1.2
## Profondeur atteinte en fin de retrait (m, sous le niveau de la mer).
@export var retire_depth: float = 3.5

var retiring: bool = false

var _warning_light: MeshInstance3D
var _retire_age: float = 0.0
var _base: Vector3 = Vector3.ZERO


# Construit dans _init (et non _ready) : le lanceur est utilisable dès sa création,
# même si le missile est activé avant que le lanceur soit entré dans l'arbre.
func _init() -> void:
	_warning_light = ThreatVisuals.build_launcher(self)
	visible = false


func _ready() -> void:
	set_process(retiring)


## Fait apparaître le lanceur au sol (annule un retrait en cours).
func deploy(ground_position: Vector3) -> void:
	_base = ground_position
	if is_inside_tree():
		global_position = ground_position
	else:
		position = ground_position
	scale = Vector3.ONE
	retiring = false
	visible = true
	set_process(false)
	set_warning(true)


func set_warning(on: bool) -> void:
	_warning_light.visible = on


func is_warning_visible() -> bool:
	return _warning_light.visible


## Lance l'animation de retrait. Sans effet si déjà masqué ou en retrait.
func retire() -> void:
	if not visible or retiring:
		return
	retiring = true
	_retire_age = 0.0
	set_warning(false)
	set_process(true)


func _process(delta: float) -> void:
	_retire_age += delta
	var t: float = clampf(_retire_age / retire_duration, 0.0, 1.0)
	var ease_t: float = t * t  # départ lent, accélère en s'enfonçant
	global_position = _base + Vector3.DOWN * retire_depth * ease_t
	scale = Vector3(1.0, maxf(1.0 - 0.7 * t, 0.05), 1.0)
	if t >= 1.0:
		retiring = false
		visible = false
		set_process(false)
