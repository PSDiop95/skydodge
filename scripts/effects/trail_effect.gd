class_name TrailEffect
extends MultiMeshInstance3D
## Traînée PROVISOIRE : N petits octaèdres non éclairés aux dernières positions du parent,
## rétrécissant et s'estompant. Un seul draw call par traînée, aucune particule.

@export_range(2, 32, 1) var segment_count: int = 10
@export_range(0.005, 0.5, 0.005) var sample_interval: float = 0.04
@export var start_size: float = 0.35
@export var color: Color = Color(0.92, 0.92, 0.9, 0.8)
## Traînée non atténuée par le brouillard (repérage à distance des menaces).
@export var disable_fog: bool = true

var emitting: bool = true:
	set(value):
		emitting = value
		if not value:
			clear()

var _points: PackedVector3Array = PackedVector3Array()
var _head: int = 0
var _filled: int = 0
var _timer: float = 0.0
var _anchor: Node3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anchor = get_parent() as Node3D
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 4
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = disable_fog
	mesh.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = segment_count
	_points.resize(segment_count)
	clear()


func clear() -> void:
	_head = 0
	_filled = 0
	_timer = 0.0
	if multimesh:
		multimesh.visible_instance_count = 0


func _process(delta: float) -> void:
	if not emitting or _anchor == null or not _anchor.is_visible_in_tree():
		return
	_timer += delta
	if _timer < sample_interval:
		return
	_timer = 0.0
	_points[_head] = _anchor.global_position
	_head = (_head + 1) % segment_count
	_filled = mini(_filled + 1, segment_count)
	for i: int in _filled:
		# i = 0 : point le plus récent.
		var idx: int = (_head - 1 - i + segment_count) % segment_count
		var f: float = 1.0 - float(i) / float(segment_count)
		var s: float = start_size * (0.3 + 0.7 * f)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), _points[idx]))
		multimesh.set_instance_color(i, Color(color, color.a * f))
	multimesh.visible_instance_count = _filled
