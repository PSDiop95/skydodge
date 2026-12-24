class_name Sentinel
extends Node3D
## Drone de patrouille : il tourne autour d'une zone et balaie la mer d'un projecteur.
## Entrer dans le faisceau remplit vite la jauge. Le faisceau dessiné EST la zone de vue.

const MODEL := preload("res://assets/recon/sentinel.glb")
const BEAM := preload("res://assets/effects/spatial_fx_beam.gdshader")
const RANGE := 125.0
const HALF_ANGLE := 15.0
const ALTITUDE := 92.0
const SPEED := 20.0
const CRASH_RADIUS := 5.0
const CALM := Color("#ffe2ae")
const ALERT := Color("#ff4a4a")

## Centre de la patrouille (la cible, éventuellement mobile).
var center := Vector3.ZERO
var orbit: float = 230.0
var angle: float = 0.0
var turn: float = 1.0
var alive := true
var _start: float
var _head := Node3D.new()
var _clock: float = 0.0
var _beam_material := ShaderMaterial.new()


func _init(orbit_radius: float, start_angle: float, direction: float) -> void:
	orbit = orbit_radius
	_start = start_angle
	angle = start_angle
	turn = direction
	var body := MODEL.instantiate() as Node3D
	body.scale = Vector3.ONE * 4.0
	add_child(body)
	add_child(_head)
	var cone := CylinderMesh.new()
	cone.cap_top = false
	cone.cap_bottom = false
	cone.top_radius = 0.6
	cone.bottom_radius = tan(deg_to_rad(HALF_ANGLE)) * RANGE
	cone.height = 1.0
	cone.radial_segments = 20
	cone.rings = 1
	_beam_material.shader = BEAM
	_beam_material.set_shader_parameter("strength", 0.55)
	var beam := MeshInstance3D.new()
	beam.mesh = cone
	beam.material_override = _beam_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = -RANGE * 0.5
	beam.scale.y = RANGE
	_head.add_child(beam)
	_set_seen(false)


func reset() -> void:
	angle = _start
	_clock = 0.0
	alive = true
	show()
	step(0.0)


func step(delta: float) -> void:
	if not alive:
		return
	_clock += delta
	angle += turn * SPEED / orbit * delta
	position = Vector3(center.x + cos(angle) * orbit, ALTITUDE, center.z + sin(angle) * orbit)
	# Nez dans le sens de marche.
	rotation.y = -angle - (PI if turn > 0.0 else 0.0)
	# Le projecteur se balance de part et d'autre de la route.
	_head.rotation = Vector3(deg_to_rad(30.0), 0.0, deg_to_rad(34.0) * sin(_clock * 0.8))


## Direction du faisceau en coordonnées monde.
func beam_axis() -> Vector3:
	return -_head.global_basis.y.normalized()


func sees(point: Vector3) -> bool:
	if not alive:
		return false
	var offset := point - global_position
	var seen := offset.length() <= RANGE and offset.normalized().dot(beam_axis()) >= cos(deg_to_rad(HALF_ANGLE))
	_set_seen(seen)
	return seen


func destroy() -> void:
	alive = false
	hide()


func _set_seen(seen: bool) -> void:
	_beam_material.set_shader_parameter("tint", ALERT if seen else CALM)
