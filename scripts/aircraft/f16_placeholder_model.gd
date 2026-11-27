extends Node3D
## F-16 PROVISOIRE construit à partir de primitives (aucun asset définitif).
## Silhouette lisible : nez pointu, entrée d'air ventrale, aile delta tronquée,
## dérive unique, tuyère unique. Nez vers -Z, longueur ≈ 3,3 unités.
## À remplacer par le modèle définitif (Phase 7 de la roadmap).

const BODY_COLOR: Color = Color(0.62, 0.66, 0.72)
const DARK_COLOR: Color = Color(0.22, 0.24, 0.28)
const CANOPY_COLOR: Color = Color(0.85, 0.65, 0.2)

var _body_mat: StandardMaterial3D
var _dark_mat: StandardMaterial3D


func _ready() -> void:
	_body_mat = _material(BODY_COLOR)
	_dark_mat = _material(DARK_COLOR)
	_build()


func _build() -> void:
	_add(_cylinder(0.2, 0.19, 2.4), _body_mat, Vector3(0, 0, 0.1), Vector3(90, 0, 0))
	_add(_cylinder(0.0, 0.2, 0.8), _body_mat, Vector3(0, 0, -1.5), Vector3(-90, 0, 0))
	_add(_cylinder(0.19, 0.15, 0.3), _dark_mat, Vector3(0, 0, 1.45), Vector3(90, 0, 0))

	var canopy := SphereMesh.new()
	canopy.radius = 0.15
	canopy.height = 0.3
	canopy.radial_segments = 10
	canopy.rings = 5
	var canopy_mat: StandardMaterial3D = _material(CANOPY_COLOR)
	canopy_mat.roughness = 0.2
	_add(canopy, canopy_mat, Vector3(0, 0.17, -0.8), Vector3.ZERO, Vector3(1, 1, 2.6))

	var intake := BoxMesh.new()
	intake.size = Vector3(0.32, 0.18, 0.9)
	_add(intake, _dark_mat, Vector3(0, -0.2, -0.25))

	# Aile delta tronquée, contour (x, z).
	_add_wing_pair([Vector2(0.18, -0.55), Vector2(1.5, 0.35), Vector2(1.5, 0.6), Vector2(0.18, 0.75)], 0.0)
	# Stabilisateurs horizontaux.
	_add_wing_pair([Vector2(0.18, 0.95), Vector2(0.78, 1.3), Vector2(0.78, 1.45), Vector2(0.18, 1.45)], -0.02)
	# Dérive unique, plan vertical.
	_add_mesh(_flat_polygon(PackedVector3Array([Vector3(0, 0.18, 0.45), Vector3(0, 1.0, 1.05),
		Vector3(0, 1.0, 1.3), Vector3(0, 0.18, 1.35)])), _body_mat)


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 10
	c.rings = 1
	return c


func _add_wing_pair(outline: Array[Vector2], height: float) -> void:
	var right := PackedVector3Array()
	var left := PackedVector3Array()
	for p: Vector2 in outline:
		right.append(Vector3(p.x, height, p.y))
		left.append(Vector3(-p.x, height, p.y))
	_add_mesh(_flat_polygon(right), _body_mat)
	_add_mesh(_flat_polygon(left), _body_mat)


## Polygone plat convexe (double face via le matériau).
func _flat_polygon(points: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(1, points.size() - 1):
		st.add_vertex(points[0])
		st.add_vertex(points[i])
		st.add_vertex(points[i + 1])
	st.generate_normals()
	return st.commit()


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO,
		scl: Vector3 = Vector3.ONE) -> void:
	var mi: MeshInstance3D = _add_mesh(mesh, mat)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl


func _add_mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
