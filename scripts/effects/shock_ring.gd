class_name ShockRing
extends MeshInstance3D
## Onde de choc au déclenchement du boost : un anneau s'ouvre derrière l'avion.

const DURATION := 0.45

var target: PlayerAircraft
var _age: float = DURATION
var _material := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 4
	mesh = ring
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.9, 0.97, 1.0, 0.0)
	material_override = _material
	hide()


func burst() -> void:
	_age = 0.0
	global_transform = Transform3D(target.flight_basis() * Basis(Vector3.RIGHT, PI * 0.5), target.global_position)
	show()


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	var t := _age / DURATION
	if t >= 1.0:
		hide()
		return
	# L'anneau suit l'avion à moitié de sa vitesse : il s'éloigne sans disparaître d'un coup.
	global_position += target.velocity * delta * 0.72
	scale = Vector3.ONE * lerpf(0.8, 7.0, sqrt(t))
	_material.albedo_color.a = 0.6 * (1.0 - t) * (1.0 - t)
