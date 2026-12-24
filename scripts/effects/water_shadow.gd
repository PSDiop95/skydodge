class_name WaterShadow
extends MeshInstance3D
## Ombre portée simplifiée sur la mer : nette et sombre au ras de l'eau, absente en
## altitude. Donne au joueur la lecture de sa hauteur. 1 draw call.

const FADE_ALTITUDE := 120.0
const HEIGHT := 0.35

var target: PlayerAircraft
var _material := StandardMaterial3D.new()


func _ready() -> void:
	top_level = true
	var quad := PlaneMesh.new()
	quad.size = Vector2(4.6, 5.4)
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0, 0.02, 0.06, 1))
	ramp.set_color(1, Color(0, 0.02, 0.06, 0))
	ramp.set_offset(0, 0.25)
	var tex := GradientTexture2D.new()
	tex.gradient = ramp
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = tex
	material_override = _material


func _process(_delta: float) -> void:
	if target == null:
		return
	var height := maxf(target.global_position.y, 0.0)
	visible = height < FADE_ALTITUDE
	if visible:
		var near := 1.0 - height / FADE_ALTITUDE
		global_transform = Transform3D(Basis(Vector3.UP, target.heading).scaled(Vector3.ONE * (1.0 + height * 0.03)),
			Vector3(target.global_position.x, HEIGHT, target.global_position.z))
		_material.albedo_color.a = 0.75 * near * near
