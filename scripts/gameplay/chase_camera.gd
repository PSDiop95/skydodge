class_name ChaseCamera
extends Camera3D
## Caméra de poursuite 3e personne, arrière et légèrement surélevée.
## Axe d'avancement (Z) rigide pour éviter tout tremblement ; X/Y lissés de façon
## exponentielle (indépendante du framerate). Reprend une fraction du roulis.

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 2.4, 8.0)
## Distance du point visé devant l'avion.
@export var look_ahead: float = 14.0
## Réactivité du suivi latéral/vertical (1/s).
@export_range(0.5, 30.0, 0.1) var follow_sharpness: float = 5.0
## Part du roulis de l'avion reprise par la caméra (0 = horizon fixe).
@export_range(0.0, 1.0, 0.01) var roll_follow: float = 0.25

## Élargissement du champ de vision pendant le boost (°) : zoom arrière = sensation de vitesse.
@export_range(0.0, 40.0, 0.5) var boost_fov_bonus: float = 10.0
## Réactivité de la transition de FOV (1/s).
@export_range(0.5, 30.0, 0.1) var fov_sharpness: float = 4.0

var base_fov: float = 70.0
var _target: PlayerAircraft
var _roll: float = 0.0


func _ready() -> void:
	# Traitée après l'avion : jamais de retard d'une frame.
	process_priority = 100
	base_fov = fov
	if not target_path.is_empty():
		set_target(get_node(target_path) as PlayerAircraft)


func set_target(target: PlayerAircraft) -> void:
	_target = target
	snap()


## Place la caméra directement à sa position d'équilibre.
func snap() -> void:
	global_position = _target.global_position + offset
	_roll = _target.bank * roll_follow
	fov = _goal_fov()
	_orient()


func _process(delta: float) -> void:
	if _target:
		follow(delta)


func follow(delta: float) -> void:
	var desired: Vector3 = _target.global_position + offset
	var k: float = 1.0 - exp(-follow_sharpness * delta)
	global_position = Vector3(lerpf(global_position.x, desired.x, k),
		lerpf(global_position.y, desired.y, k), desired.z)
	_roll = lerpf(_roll, _target.bank * roll_follow, k)
	fov = lerpf(fov, _goal_fov(), 1.0 - exp(-fov_sharpness * delta))
	_orient()


func _goal_fov() -> float:
	return base_fov + (boost_fov_bonus if _target.is_boosting() else 0.0)


func _orient() -> void:
	var t: Vector3 = _target.global_position
	var b := Basis.looking_at(Vector3(t.x, t.y, t.z - look_ahead) - global_position, Vector3.UP)
	global_basis = b.rotated(b.z, _roll)
