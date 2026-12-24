class_name RadarField
extends Node3D
## Zone radar VISIBLE : rideau à la limite et nappe au plafond sûr. Sous la nappe, sans
## boost, l'avion est masqué. La règle est calculée par RadarWatch, ce nœud la montre.

const SHEET := preload("res://assets/effects/spatial_fx_radar_sheet.gdshader")
const WALL := preload("res://assets/effects/spatial_fx_radar_wall.gdshader")
const CALM := Color("#ff9d3c")
const ALERT := Color("#ff3b46")
const WALL_HEIGHT := 60.0
const SEGMENTS := 64
const RINGS := 6
const RING_HALF_WIDTH := 0.006
## Ouverture du secteur de balayage (radians).
const SWEEP := 1.2
## Maillage de rayon 1, partagé par toutes les zones.
static var _disc: ArrayMesh

var radius: float
var ceiling: float
var _materials: Array[ShaderMaterial] = []
var _alert: float = -1.0


func _init(field_radius: float, safe_ceiling: float) -> void:
	radius = field_radius
	ceiling = safe_ceiling
	if _disc == null:
		_disc = _build_disc()
	_add(_disc, SHEET, ceiling, Vector3(radius, 1.0, radius))
	# Les petites zones ont un rideau bas : on vole souvent tout contre.
	var height := minf(WALL_HEIGHT, radius * 0.3)
	var wall := CylinderMesh.new()
	wall.cap_top = false
	wall.cap_bottom = false
	wall.top_radius = 1.0
	wall.bottom_radius = 1.0
	wall.height = 1.0
	wall.radial_segments = SEGMENTS
	wall.rings = 1
	_add(wall, WALL, ceiling + height * 0.5, Vector3(radius, height, radius))
	set_alert(0.0)


func _add(mesh: Mesh, shader: Shader, height: float, size: Vector3) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = height
	mi.scale = size
	add_child(mi)
	_materials.append(mat)


## Anneaux, bord et secteur : l'alpha des sommets porte l'intensité.
static func _build_disc() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in range(1, RINGS):
		var r := float(k) / RINGS
		_band(st, r - RING_HALF_WIDTH, r, 0.0, 0.2)
		_band(st, r, r + RING_HALF_WIDTH, 0.2, 0.0)
	_band(st, 0.965, 0.982, 0.0, 0.6)
	_band(st, 0.982, 1.0, 0.6, 0.6)
	var steps := 10
	for i: int in steps:
		var a := SWEEP * i / steps
		var b := SWEEP * (i + 1) / steps
		var glow_a := 0.34 * pow(1.0 - float(i) / steps, 3.0)
		var glow_b := 0.34 * pow(1.0 - float(i + 1) / steps, 3.0)
		_point(st, 0.0, a, glow_a, 1.0)
		_point(st, 0.98, a, glow_a, 1.0)
		_point(st, 0.98, b, glow_b, 1.0)
	return st.commit()


static func _band(st: SurfaceTool, inner: float, outer: float, alpha_in: float, alpha_out: float) -> void:
	for i: int in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var b := TAU * (i + 1) / SEGMENTS
		_point(st, inner, a, alpha_in)
		_point(st, outer, a, alpha_out)
		_point(st, outer, b, alpha_out)
		_point(st, inner, a, alpha_in)
		_point(st, outer, b, alpha_out)
		_point(st, inner, b, alpha_in)


static func _point(st: SurfaceTool, r: float, angle: float, alpha: float, sweeps: float = 0.0) -> void:
	st.set_color(Color(1, 1, 1, alpha))
	st.set_uv(Vector2(sweeps, 0))
	st.add_vertex(Vector3(cos(angle) * r, 0, sin(angle) * r))


func covers(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= radius


## 0 = calme, 1 = repéré : la zone vire au rouge avec l'exposition.
func set_alert(amount: float) -> void:
	if absf(amount - _alert) < 0.02:
		return
	_alert = amount
	for mat: ShaderMaterial in _materials:
		mat.set_shader_parameter("tint", CALM.lerp(ALERT, amount))
		mat.set_shader_parameter("strength", 0.8 + 0.5 * amount)
