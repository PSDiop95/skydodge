class_name ThreatVisuals
extends RefCounted
## Construction des modèles PROVISOIRES des menaces (primitives low-poly).
## Matériaux mis en cache et partagés entre toutes les instances (draw calls mutualisés).
## Convention : l'avant du modèle est -Z (orientation de `Basis.looking_at`).

static var _materials: Dictionary = {}


static func material(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%s" % [color.to_html(), emissive]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if emissive:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# Les sources lumineuses traversent le brouillard : repérables de loin.
		mat.disable_fog = true
	_materials[key] = mat
	return mat


## Missile : corps cylindrique, ogive conique, deux paires d'ailerons croisés.
static func build_missile(parent: Node3D, body: Color, length: float = 1.8) -> void:
	var r: float = 0.11
	var tube := CylinderMesh.new()
	tube.top_radius = r
	tube.bottom_radius = r
	tube.height = length
	tube.radial_segments = 6
	tube.rings = 1
	_add(parent, tube, material(body), Vector3.ZERO, Vector3(90, 0, 0))
	var nose := CylinderMesh.new()
	nose.top_radius = 0.0
	nose.bottom_radius = r
	nose.height = 0.4
	nose.radial_segments = 6
	nose.rings = 1
	_add(parent, nose, material(Color(0.95, 0.95, 0.95)), Vector3(0, 0, -length * 0.5 - 0.2),
		Vector3(-90, 0, 0))
	var fin := BoxMesh.new()
	fin.size = Vector3(0.6, 0.03, 0.3)
	var fin_mat: StandardMaterial3D = material(body.darkened(0.4))
	_add(parent, fin, fin_mat, Vector3(0, 0, length * 0.4))
	_add(parent, fin, fin_mat, Vector3(0, 0, length * 0.4), Vector3(0, 0, 90))
	# Lueur de propulsion, non éclairée : lisible même dans l'ombre.
	var glow := SphereMesh.new()
	glow.radius = 0.22
	glow.height = 0.44
	glow.radial_segments = 6
	glow.rings = 3
	_add(parent, glow, material(Color(1.0, 0.7, 0.25), true), Vector3(0, 0, length * 0.5 + 0.1))


## Marqueur de détection carré à taille d'écran constante (`fixed_size`), non éclairé, hors brouillard.
## `screen_size` : diamètre en fraction de la hauteur d'écran pour un FOV ~70°.
static func build_marker(parent: Node3D, color: Color, screen_size: float) -> MeshInstance3D:
	var key: String = "marker_%s" % color.to_html()
	var mat: StandardMaterial3D = _materials.get(key)
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		mat.fixed_size = true
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.disable_fog = true
		_materials[key] = mat
	# Avec fixed_size, 1 unité = hauteur visible à 1 m : 2·tan(35°) ≈ 1,4.
	var quad := QuadMesh.new()
	var side: float = screen_size * 1.4
	quad.size = Vector2(side, side)
	var mi := MeshInstance3D.new()
	mi.name = &"DetectionMarker"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Drone kamikaze : fuselage court, aile delta, feu rouge avant.
static func build_drone(parent: Node3D) -> void:
	var body := BoxMesh.new()
	body.size = Vector3(0.45, 0.35, 1.5)
	var dark: StandardMaterial3D = material(Color(0.22, 0.24, 0.26))
	_add(parent, body, dark, Vector3.ZERO)
	var wing := PrismMesh.new()
	wing.size = Vector3(2.6, 1.3, 0.08)
	_add(parent, wing, material(Color(0.32, 0.34, 0.36)), Vector3(0, 0, 0.15), Vector3(-90, 0, 0))
	var fin := BoxMesh.new()
	fin.size = Vector3(0.05, 0.5, 0.35)
	_add(parent, fin, dark, Vector3(0, 0.3, 0.6))
	var eye := SphereMesh.new()
	eye.radius = 0.14
	eye.height = 0.28
	eye.radial_segments = 6
	eye.rings = 3
	_add(parent, eye, material(Color(1.0, 0.15, 0.1), true), Vector3(0, 0, -0.8))


## Lanceur sol-air (voir SamLauncher) : socle et rampe inclinée. Retourne le nœud d'alerte (clignotant).
static func build_launcher(parent: Node3D) -> MeshInstance3D:
	var base := BoxMesh.new()
	base.size = Vector3(3.0, 0.8, 3.0)
	_add(parent, base, material(Color(0.35, 0.38, 0.3)), Vector3(0, 0.4, 0))
	var rail := BoxMesh.new()
	rail.size = Vector3(0.5, 0.5, 2.4)
	_add(parent, rail, material(Color(0.25, 0.27, 0.22)), Vector3(0, 1.2, 0), Vector3(60, 0, 0))
	var light := SphereMesh.new()
	light.radius = 0.6
	light.height = 1.2
	light.radial_segments = 8
	light.rings = 4
	return _add(parent, light, material(Color(1.0, 0.1, 0.05), true), Vector3(0, 2.6, 0))


static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi
