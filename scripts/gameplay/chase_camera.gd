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

var _tracking := 0.0
var optical_zoom := 1
var optical_target := Vector3.ZERO
var base_fov: float = 70.0
## Orientation lissée suivie par la caméra.
var frame: Quaternion = Quaternion.IDENTITY

var _target: PlayerAircraft
var _roll: float = 0.0
## Secousse restante (0..1) et plan de cinéma en cours.
var _trauma: float = 0.0
var _shake_clock: float = 0.0
var _shot_left: float = 0.0
var _shot_length: float = 1.0
var _shot_out: bool = false

## Rotation maximale d'une secousse (°) et vitesse d'amortissement (1/s).
const SHAKE_DEGREES: float = 2.6
const SHAKE_DECAY: float = 1.7


func _ready() -> void:
	# Traitée après l'avion : jamais de retard d'une frame.
	process_priority = 100
	base_fov = fov
	if not target_path.is_empty():
		set_target(get_node(target_path) as PlayerAircraft)


func set_target(target: PlayerAircraft) -> void:
	_target = target
	snap()


## Secoue l'image (0..1). Purement visuel ; sans effet sans affichage.
func shake(amount: float) -> void:
	if DisplayServer.get_name() != "headless":
		_trauma = clampf(maxf(_trauma, amount), 0.0, 1.0)


## Plan d'ouverture : la caméra part devant l'avion et rejoint sa place derrière lui.
func play_intro(seconds: float) -> void:
	_start_shot(seconds, false)


## Plan final : la caméra tourne autour de l'avion et s'éloigne.
func play_outro(seconds: float) -> void:
	_start_shot(seconds, true)


func _start_shot(seconds: float, outwards: bool) -> void:
	_shot_length = seconds
	_shot_left = seconds
	_shot_out = outwards
	_place()


## Place la caméra directement à sa position d'équilibre.
func snap() -> void:
	_trauma = 0.0
	_shot_left = 0.0
	frame = _target.flight_basis().get_rotation_quaternion()
	_roll = _target.bank * roll_follow
	_tracking = 0.0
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
	var aligned := optical_zoom > 1 and _target.forward().dot(_target.global_position.direction_to(optical_target)) > 0.8
	_tracking = lerpf(_tracking, 1.0 if aligned else 0.0, 1.0 - exp(-12.0 * delta))
	fov = lerpf(fov, _goal_fov(), 1.0 - exp(-fov_sharpness * delta))
	_trauma = maxf(_trauma - SHAKE_DECAY * delta, 0.0)
	_shake_clock += delta
	# Le plan final garde sa dernière position jusqu'aux résultats.
	_shot_left = maxf(_shot_left - delta, 0.02 if _shot_out and _shot_left > 0.0 else 0.0)
	_place()


func _place() -> void:
	var b := Basis(frame)
	var t: Vector3 = _target.global_position
	global_position = t + b * offset
	var aim: Vector3 = t + b * Vector3.FORWARD * look_ahead
	var sight := global_position.direction_to(aim)
	if _tracking > 0.001 and sight.dot(global_position.direction_to(optical_target)) > 0.25:
		sight = sight.slerp(global_position.direction_to(optical_target), _tracking)
	var look := Basis.looking_at(sight, b.y)
	global_basis = look.rotated(look.z, _roll)
	if _shot_left > 0.0:
		_place_shot(t, b)
	if _trauma > 0.0:
		var s := deg_to_rad(SHAKE_DEGREES) * _trauma * _trauma
		global_basis = global_basis * Basis.from_euler(Vector3(
			sin(_shake_clock * 61.0), sin(_shake_clock * 47.0 + 1.3), sin(_shake_clock * 53.0 + 2.1)) * s)


## Orbite entre le point de poursuite (part = 0) et un trois-quarts avant (part = 1).
func _place_shot(t: Vector3, b: Basis) -> void:
	var share := smoothstep(0.0, 1.0, _shot_left / _shot_length)
	if _shot_out:
		share = 1.0 - share
	var angle := (2.5 if not _shot_out else -2.2) * share
	var reach := lerpf(1.0, 0.95 if not _shot_out else 1.7, share)
	var chase := global_transform
	var place := Basis(Vector3.UP, angle) * Vector3(offset.x * (1.0 - share), offset.y, offset.z) * reach
	global_position = t + b * place
	var close := Basis.looking_at(global_position.direction_to(t), b.y)
	global_basis = Basis(chase.basis.get_rotation_quaternion().slerp(close.get_rotation_quaternion(), smoothstep(0.0, 0.25, share)))


func _goal_fov() -> float:
	if optical_zoom > 1:
		return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) / 2.0) / optical_zoom))
	return base_fov + (boost_fov_bonus if _target.is_boosting() else 0.0)
