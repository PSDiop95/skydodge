extends Node3D
## Effet moteur PROVISOIRE : flamme conique additive qui pulse.
## Une seule MeshInstance non éclairée, sans particules ni lumière (coût mobile minimal).

@export var base_length: float = 0.7
@export var radius: float = 0.14
## Amplitude relative de la pulsation.
@export_range(0.0, 1.0, 0.01) var flicker: float = 0.18
@export var flicker_speed: float = 22.0
@export var color: Color = Color(1.0, 0.55, 0.15)

## Multiplicateur de longueur de flamme (1 = normal), piloté par les retours de boost.
var intensity: float = 1.0

var _flame: MeshInstance3D
var _time: float = 0.0


func _ready() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = radius
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 8
	cone.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color, 0.85)
	_flame = MeshInstance3D.new()
	_flame.mesh = cone
	_flame.material_override = mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Base large contre la tuyère, pointe vers +Z (arrière de l'avion).
	_flame.rotation_degrees = Vector3(90, 0, 0)
	add_child(_flame)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	var wave: float = 0.6 * sin(_time * flicker_speed) + 0.4 * sin(_time * flicker_speed * 2.7)
	var length: float = base_length * intensity * (1.0 + flicker * wave)
	_flame.scale = Vector3(1.0, length, 1.0)
	_flame.position = Vector3(0, 0, length * 0.5)
