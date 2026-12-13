class_name WindStreaks
extends MultiMeshInstance3D
## Filets d'air autour de l'avion : fines lignes blanches qui dérivent avec le vent et
## défilent avec la vitesse relative de l'air. Donnent la sensation de vitesse et montrent
## le vent. Très transparentes et fines : elles ne masquent pas les menaces. 1 draw call.

@export_range(4, 64, 1) var streak_count: int = 26
## Demi-dimensions de la boîte autour de l'avion où vivent les filets (m).
@export var box_half: Vector3 = Vector3(45.0, 22.0, 70.0)
## Longueur d'un filet, en secondes d'écoulement de l'air relatif.
@export var length_seconds: float = 0.09
@export var max_length: float = 9.0
@export var alpha: float = 0.22

var target: PlayerAircraft
var _pos: PackedVector3Array = PackedVector3Array()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rng.seed = 11
	var line := BoxMesh.new()
	line.size = Vector3(0.05, 0.05, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	line.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = line
	multimesh.instance_count = streak_count
	_pos.resize(streak_count)
	for i: int in streak_count:
		_pos[i] = Vector3.INF


## Vitesse de l'air vue par l'avion : vent moins vitesse propre.
func relative_air(wind: Vector3) -> Vector3:
	return wind - (target.velocity if target != null else Vector3.ZERO)


func _process(delta: float) -> void:
	step(delta, Wind.velocity())


func step(delta: float, wind: Vector3) -> void:
	if target == null:
		return
	var center: Vector3 = target.global_position
	var air: Vector3 = relative_air(wind)
	var len_m: float = minf(air.length() * length_seconds, max_length)
	var dir: Vector3 = air.normalized() if air.length() > 0.1 else Vector3.FORWARD
	var basis := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	basis = basis.scaled(Vector3(1.0, 1.0, maxf(len_m, 0.5)))
	for i: int in streak_count:
		_pos[i] += wind * delta
		var rel: Vector3 = _pos[i] - center
		if not is_inside(rel):
			_pos[i] = center + _respawn_offset()
		multimesh.set_instance_transform(i, Transform3D(basis, _pos[i]))
		multimesh.set_instance_color(i, Color(1, 1, 1, alpha))


func is_inside(rel: Vector3) -> bool:
	return absf(rel.x) <= box_half.x and absf(rel.y) <= box_half.y and absf(rel.z) <= box_half.z


## Réapparition n'importe où dans la boîte (hors d'un couloir central de 6 m autour de
## l'avion, pour ne pas traverser le modèle ni la ligne de visée).
func _respawn_offset() -> Vector3:
	for attempt: int in 8:
		var o := Vector3(_rng.randf_range(-box_half.x, box_half.x), _rng.randf_range(-box_half.y, box_half.y),
			_rng.randf_range(-box_half.z, box_half.z))
		if Vector2(o.x, o.y).length() > 6.0:
			return o
	return Vector3(box_half.x, 0.0, 0.0)


func position_of(i: int) -> Vector3:
	return _pos[i]
