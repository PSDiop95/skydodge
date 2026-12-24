class_name NightSky
extends Node3D
## Étoiles et lune : 2 draw calls, sans texture. Suit la caméra pour rester à l'infini.

const DISTANCE := 1500.0

var camera: Camera3D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _glow(Color.WHITE)
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_colors = true
	stars.mesh = quad
	stars.instance_count = 240
	for i: int in stars.instance_count:
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.08, 1.3)
		var dir := Vector3(cos(a) * cos(h), sin(h), sin(a) * cos(h))
		var size := rng.randf_range(2.0, 5.5)
		stars.set_instance_transform(i, _facing(dir, size))
		stars.set_instance_color(i, Color(0.8, 0.88, 1.0).lerp(Color(1, 0.86, 0.7), rng.randf() * 0.6) * rng.randf_range(0.5, 1.0))
	var field := MultiMeshInstance3D.new()
	field.multimesh = stars
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)
	var disc := CylinderMesh.new()
	disc.top_radius = 62.0
	disc.bottom_radius = 62.0
	disc.height = 0.5
	disc.radial_segments = 32
	disc.material = _glow(Color("#dfe9ff"))
	var moon := MeshInstance3D.new()
	moon.mesh = disc
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	moon.transform = _facing(Vector3(-0.55, 0.36, -0.75).normalized(), 1.0) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5))
	add_child(moon)


func _process(_delta: float) -> void:
	if camera:
		global_position = camera.global_position


static func _facing(dir: Vector3, size: float) -> Transform3D:
	return Transform3D(Basis.looking_at(dir, Vector3.UP).scaled(Vector3.ONE * size), dir * DISTANCE)


static func _glow(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = color == Color.WHITE
	m.albedo_color = color
	return m
