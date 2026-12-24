class_name StormFx
extends Node3D
## Orage : rideau de pluie autour de l'avion et éclairs. Purement visuel et sonore.

const DROPS := 170
const BOX := Vector3(26, 16, 34)

var target: PlayerAircraft
var flash := ColorRect.new()
var _drops := PackedVector3Array()
var _mesh := MultiMesh.new()
var _rng := RandomNumberGenerator.new()
var _next: float = 3.0
var _thunder: float = -1.0


func _ready() -> void:
	top_level = true
	_rng.seed = 5
	var line := BoxMesh.new()
	line.size = Vector3(0.018, 0.018, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.72, 0.84, 0.95, 0.3)
	line.material = mat
	_mesh.transform_format = MultiMesh.TRANSFORM_3D
	_mesh.mesh = line
	_mesh.instance_count = DROPS
	for i: int in DROPS:
		_drops.append(_spot())
	var rain := MultiMeshInstance3D.new()
	rain.multimesh = _mesh
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.custom_aabb = AABB(-BOX * 2.0, BOX * 4.0)
	add_child(rain)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	flash.color = Color(0.8, 0.88, 1.0, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _spot() -> Vector3:
	return Vector3(_rng.randf_range(-BOX.x, BOX.x), _rng.randf_range(-BOX.y, BOX.y), _rng.randf_range(-BOX.z, BOX.z))


func _process(delta: float) -> void:
	if target == null:
		return
	global_position = target.global_position
	# Vitesse apparente des gouttes : chute moins vitesse de l'avion.
	var air := Vector3.DOWN * 38.0 - target.velocity
	var look := Basis.looking_at(air.normalized(), Vector3.RIGHT).scaled(Vector3(1, 1, air.length() * 0.05))
	for i: int in DROPS:
		var p := _drops[i] + air * delta
		p.x = wrapf(p.x, -BOX.x, BOX.x)
		p.y = wrapf(p.y, -BOX.y, BOX.y)
		p.z = wrapf(p.z, -BOX.z, BOX.z)
		_drops[i] = p
		_mesh.set_instance_transform(i, Transform3D(look, p))
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(5.0, 11.0)
		flash.color.a = 0.34
		_thunder = _rng.randf_range(0.5, 1.4)
	flash.color.a = move_toward(flash.color.a, 0.0, delta * 0.8)
	flash.visible = flash.color.a > 0.0
	if _thunder > 0.0:
		_thunder -= delta
		if _thunder <= 0.0:
			AudioCue.play(&"thunder")
