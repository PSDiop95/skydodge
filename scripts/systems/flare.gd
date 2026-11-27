class_name Flare
extends Node3D
## Leurre thermique largué (poolé par FlareController). Cible de substitution pour
## les missiles à guidage thermique. `serial` change à chaque largage : un même
## largage ne détourne une menace qu'une fois, même si le nœud est réutilisé.

var active: bool = false
var serial: int = 0
var velocity: Vector3 = Vector3.ZERO
var age: float = 0.0
var profile: FlareProfile

var _glow: MeshInstance3D
var _trail: TrailEffect


func _init() -> void:
	top_level = true


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.35
	mesh.height = 0.7
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.85, 0.45, 1.0)
	mat.disable_fog = true
	_glow = MeshInstance3D.new()
	_glow.name = &"Glow"
	_glow.mesh = mesh
	_glow.material_override = mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_trail = TrailEffect.new()
	_trail.name = &"Trail"
	_trail.start_size = 0.5
	_trail.segment_count = 12
	_trail.sample_interval = 0.04
	_trail.color = Color(1.0, 0.95, 0.85, 0.7)
	add_child(_trail)
	_set_enabled(false)


func launch(start: Vector3, start_velocity: Vector3, new_serial: int, p: FlareProfile) -> void:
	profile = p
	serial = new_serial
	global_position = start
	velocity = start_velocity
	age = 0.0
	active = true
	_set_enabled(true)


func deactivate() -> void:
	active = false
	_set_enabled(false)


func _process(delta: float) -> void:
	if active:
		step(delta)


func step(delta: float) -> void:
	age += delta
	velocity.y -= profile.gravity * delta
	global_position += velocity * delta
	var fade: float = 1.0 - clampf(age / profile.lifetime, 0.0, 1.0)
	_glow.scale = Vector3.ONE * (0.6 + 0.8 * fade)
	if age >= profile.lifetime:
		deactivate()


func _set_enabled(enabled: bool) -> void:
	visible = enabled
	set_process(enabled)
	if _trail:
		_trail.emitting = enabled
