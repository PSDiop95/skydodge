class_name ExplosionPool
extends Node3D
## Explosions et flashs PROVISOIRES poolés : sphère additive qui grossit puis s'estompe.
## Aucune allocation pendant le jeu : `pool_size` instances créées au démarrage,
## la plus ancienne est réutilisée si toutes sont occupées.

@export_range(1, 32, 1) var pool_size: int = 8

var _meshes: Array[MeshInstance3D] = []
var _materials: Array[StandardMaterial3D] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _durations: PackedFloat32Array = PackedFloat32Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _colors: Array[Color] = []
var _next: int = 0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	for i: int in pool_size:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.top_level = true
		add_child(mi)
		_meshes.append(mi)
		_materials.append(mat)
		_colors.append(Color.WHITE)
	_ages.resize(pool_size)
	_durations.resize(pool_size)
	_sizes.resize(pool_size)


## Lance une explosion de diamètre final `size` pendant `duration` secondes.
func spawn(at: Vector3, size: float = 4.0, duration: float = 0.6,
		color: Color = Color(1.0, 0.55, 0.15)) -> void:
	var i: int = _next
	_next = (_next + 1) % pool_size
	_ages[i] = 0.0
	_durations[i] = duration
	_sizes[i] = size
	_colors[i] = color
	_meshes[i].global_position = at
	_meshes[i].visible = true
	_apply(i)


## Flash d'impact : court, blanc, compact.
func flash(at: Vector3) -> void:
	spawn(at, 2.0, 0.15, Color(1.0, 0.95, 0.8))


func active_count() -> int:
	var n: int = 0
	for m: MeshInstance3D in _meshes:
		n += 1 if m.visible else 0
	return n


func _process(delta: float) -> void:
	for i: int in pool_size:
		if not _meshes[i].visible:
			continue
		_ages[i] += delta
		if _ages[i] >= _durations[i]:
			_meshes[i].visible = false
		else:
			_apply(i)


func _apply(i: int) -> void:
	var t: float = _ages[i] / _durations[i]
	var s: float = _sizes[i] * (0.3 + 0.7 * sqrt(t))
	_meshes[i].scale = Vector3.ONE * s
	_materials[i].albedo_color = Color(_colors[i], 1.0 - t)
