extends Node3D
## Flammes moteur : un cœur clair et une gaine colorée par tuyère, qui pulsent.
## Matériaux additifs non éclairés, sans particules ni lumière (coût mobile minimal).

@export var base_length: float = 0.7
@export var radius: float = 0.14
## Amplitude relative de la pulsation.
@export_range(0.0, 1.0, 0.01) var flicker: float = 0.18
@export var flicker_speed: float = 22.0
@export var color: Color = Color(1.0, 0.55, 0.15)

## Multiplicateur de longueur de flamme (1 = normal), piloté par les retours de boost.
var intensity: float = 1.0

var _flames: Array[MeshInstance3D] = []
var _origins := PackedVector3Array()
var _time: float = 0.0


func _ready() -> void:
	set_nozzles(PackedVector3Array([Vector3.ZERO]), radius)


## Une flamme par tuyère ; `points` en repère local de ce nœud.
func set_nozzles(points: PackedVector3Array, nozzle_radius: float) -> void:
	for flame: MeshInstance3D in _flames:
		remove_child(flame)
		flame.queue_free()
	_flames.clear()
	_origins.clear()
	radius = nozzle_radius
	for point: Vector3 in points:
		_add_flame(point, 1.0, Color(color, 0.8))
		_add_flame(point, 0.5, Color(1.0, 0.93, 0.8, 0.9))
	_process(0.0)


func _add_flame(origin: Vector3, share: float, tint: Color) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = radius * share
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = tint
	var flame := MeshInstance3D.new()
	flame.mesh = cone
	flame.material_override = mat
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Base large contre la tuyère, pointe vers +Z (arrière de l'avion).
	flame.rotation_degrees = Vector3(90, 0, 0)
	flame.set_meta(&"share", share)
	add_child(flame)
	_flames.append(flame)
	_origins.append(origin)


func _process(delta: float) -> void:
	_time += delta
	var wave: float = 0.6 * sin(_time * flicker_speed) + 0.4 * sin(_time * flicker_speed * 2.7)
	for i: int in _flames.size():
		var share: float = _flames[i].get_meta(&"share")
		var length: float = base_length * intensity * lerpf(0.55, 1.0, share) * (1.0 + flicker * wave)
		_flames[i].scale = Vector3(1.0, length, 1.0)
		_flames[i].position = _origins[i] + Vector3(0, 0, length * 0.5)
