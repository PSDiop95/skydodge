class_name WaterSpray
extends MultiMeshInstance3D
## Écume soulevée par l'avion au ras de l'eau : taches blanches posées sur la surface
## derrière l'avion, qui s'élargissent et s'estompent. Donne la sensation de vitesse et
## signale la proximité de l'eau (contact = dégâts). Un seul draw call, aucune particule.

## Altitude au-dessus de l'eau sous laquelle l'écume apparaît (m).
@export var max_height: float = 16.0
@export_range(4, 64, 1) var spot_count: int = 28
## Intervalle entre deux taches à hauteur nulle ; s'allonge avec l'altitude (s).
@export var emit_interval: float = 0.05
@export var lifetime: float = 1.3
@export var start_size: float = 1.2
@export var end_size: float = 4.5

var target: Node3D
var water_level: float = 0.0

var _ages: PackedFloat32Array = PackedFloat32Array()
var _pos: PackedVector3Array = PackedVector3Array()
var _yaw: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _timer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rng.seed = 7
	# Octogone plat (style low-poly) : un quad dessinait des carrés nets sur l'eau.
	var quad := CylinderMesh.new()
	quad.top_radius = 0.5
	quad.bottom_radius = 0.5
	# Hauteur non nulle : à 0, les faces latérales donnent des normales invalides (NaN) sur Vulkan.
	quad.height = 0.02
	quad.radial_segments = 8
	quad.rings = 0
	quad.cap_bottom = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = spot_count
	_ages.resize(spot_count)
	_pos.resize(spot_count)
	_yaw.resize(spot_count)
	_ages.fill(lifetime)
	for i: int in spot_count:
		multimesh.set_instance_color(i, Color(1, 1, 1, 0))


## 0 au-dessus de `max_height`, 1 au contact de l'eau.
static func intensity(height: float, max_h: float) -> float:
	return clampf(1.0 - height / max_h, 0.0, 1.0)


func active_count() -> int:
	var n: int = 0
	for a: float in _ages:
		n += 1 if a < lifetime else 0
	return n


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if target != null and target.is_visible_in_tree():
		var k: float = intensity(target.global_position.y - water_level, max_height)
		if k > 0.0:
			_timer += delta
			var interval: float = emit_interval / maxf(k, 0.15)
			while _timer >= interval:
				_timer -= interval
				_emit(k)
		else:
			_timer = 0.0
	for i: int in spot_count:
		if _ages[i] >= lifetime:
			continue
		_ages[i] += delta
		var t: float = minf(_ages[i] / lifetime, 1.0)
		multimesh.set_instance_transform(i, spot_transform(i))
		multimesh.set_instance_color(i, Color(1, 1, 1, 0.55 * (1.0 - t)))


## Tache `i` posée sur l'eau (testable : le MultiMesh n'est pas relisible en headless).
func spot_transform(i: int) -> Transform3D:
	var t: float = minf(_ages[i] / lifetime, 1.0)
	var s: float = lerpf(start_size, end_size, sqrt(t))
	return Transform3D(Basis(Vector3.UP, _yaw[i]).scaled(Vector3(s, 1.0, s * 0.6)), _pos[i])


func _emit(k: float) -> void:
	var i: int = _next
	_next = (_next + 1) % spot_count
	var p: Vector3 = target.global_position
	var side: float = _rng.randf_range(-2.5, 2.5) * (1.5 - k)
	var right: Vector3 = target.global_basis.x
	right.y = 0.0
	_pos[i] = Vector3(p.x, water_level + 0.08, p.z) + right.normalized() * side
	_yaw[i] = _rng.randf() * TAU
	_ages[i] = 0.0
