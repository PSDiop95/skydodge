extends Node
## Ressources locales au niveau. La même scène est photographiée par le capteur.
const THERMAL := preload("res://assets/environments/ocean/spatial_env_thermal.gdshader")
var env: Environment
var sky: ProceduralSkyMaterial
var sun: DirectionalLight3D
var water: ShaderMaterial
var signatures: Array[Dictionary] = []
var _active := -1
var hot := ShaderMaterial.new()
var warm := ShaderMaterial.new()


func setup(world: WorldEnvironment, light: DirectionalLight3D, sea: MeshInstance3D, scenery: OceanScenery, station: Node3D) -> void:
	env = world.environment.duplicate(true)
	world.environment = env
	sky = env.sky.sky_material
	sun = light
	water = sea.get_active_material(0).duplicate()
	sea.material_override = water
	hot.shader = THERMAL
	warm.shader = THERMAL
	hot.set_shader_parameter("heat", 1.0)
	warm.set_shader_parameter("heat", 0.56)
	_register(station, hot)
	_warm.call_deferred()
	_register(scenery.carrier, hot)
	for ship in scenery.escort_meshes:
		_register(ship, warm)


# Préparer la véritable vue thermique derrière le cache de transition.
# Ne jamais modifier l’état du capteur ni la progression de l’objectif.
func _warm() -> void:
	var transit := get_node_or_null("/root/SceneTransit")
	if not transit or not transit.is_covered() or _active != 0:
		return
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not transit.is_covered() or _active != 0:
		return
	_apply_mode(true)
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		_apply_mode(_active == 1)


func _register(node: Node3D, material: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		signatures.append({"mesh": node, "original": node.material_override, "thermal": material})
	for child in node.get_children():
		if child is Node3D:
			_register(child, material)


func switch_mode(active: bool) -> void:
	if _active == int(active):
		return
	_active = int(active)
	_apply_mode(active)


func _apply_mode(active: bool) -> void:
	for entry in signatures:
		entry.mesh.material_override = entry.thermal if active else entry.original
	sky.sky_top_color = Color("#100e29") if active else Color("#030819")
	sky.sky_horizon_color = Color("#695677") if active else Color("#234168")
	env.fog_light_color = sky.sky_horizon_color
	env.fog_density = 0.00045
	env.ambient_light_energy = 0.38 if active else 0.25
	sun.light_color = Color("#b0a4ec") if active else Color("#87abef")
	sun.light_energy = 0.6 if active else 0.38
	water.set_shader_parameter("deep_color", Color("#110f2a") if active else Color("#030b21"))
	water.set_shader_parameter("shallow_color", Color("#41335e") if active else Color("#0e3151"))
	water.set_shader_parameter("sky_color", sky.sky_horizon_color)
	water.set_shader_parameter("foam_color", Color("#866895") if active else Color("#51799b"))
	water.set_shader_parameter("glint_strength", 0.07)
