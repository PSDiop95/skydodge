class_name ChaseCamera
extends Camera3D
## Caméra de poursuite 3e personne pour le vol libre 3D : derrière et au-dessus de
## l'avion, dans son repère de TRAJECTOIRE (cap + assiette, sans le roulis).
## L'orientation est lissée (slerp exponentiel, indépendant du framerate) ; la position
## en découle exactement (cible + orientation × décalage) : distance constante, aucun
## tremblement sur l'axe d'avancement, aucun axe horizontal imposé.
## Reprend une fraction du roulis. Élargit le champ de vision pendant le boost.

@export var target_path: NodePath
## Décalage dans le repère de trajectoire : X droite, Y haut, Z arrière.
@export var offset: Vector3 = Vector3(0.0, 2.4, 8.0)
## Distance du point visé devant l'avion, le long de l'orientation lissée.
@export var look_ahead: float = 14.0
## Réactivité du suivi d'orientation (1/s).
@export_range(0.5, 30.0, 0.1) var follow_sharpness: float = 5.0
## Part du roulis de l'avion reprise par la caméra (0 = horizon du repère de trajectoire).
@export_range(0.0, 1.0, 0.01) var roll_follow: float = 0.25
## Élargissement du champ de vision pendant le boost (°) : sensation de vitesse.
@export_range(0.0, 40.0, 0.5) var boost_fov_bonus: float = 10.0
## Réactivité de la transition de FOV (1/s).
@export_range(0.5, 30.0, 0.1) var fov_sharpness: float = 4.0

var base_fov: float = 70.0
## Orientation lissée suivie par la caméra.
var frame: Quaternion = Quaternion.IDENTITY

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
	frame = _target.flight_basis().get_rotation_quaternion()
	_roll = _target.bank * roll_follow
	fov = _goal_fov()
	_place()


func _process(delta: float) -> void:
	if _target:
		follow(delta)


func follow(delta: float) -> void:
	var k: float = 1.0 - exp(-follow_sharpness * delta)
	var goal: Quaternion = _target.flight_basis().get_rotation_quaternion()
	frame = frame.slerp(goal, k).normalized()
	_roll = lerpf(_roll, _target.bank * roll_follow, k)
	fov = lerpf(fov, _goal_fov(), 1.0 - exp(-fov_sharpness * delta))
	_place()


func _place() -> void:
	var b := Basis(frame)
	var t: Vector3 = _target.global_position
	global_position = t + b * offset
	var aim: Vector3 = t + b * Vector3.FORWARD * look_ahead
	var look := Basis.looking_at(aim - global_position, b.y)
	global_basis = look.rotated(look.z, _roll)


func _goal_fov() -> float:
	return base_fov + (boost_fov_bonus if _target.is_boosting() else 0.0)
