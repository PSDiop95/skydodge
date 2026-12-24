class_name SkyMood
extends RefCounted
## Ambiances de ciel et de mer. Travaille sur des copies : les ressources partagées de
## la scène ne changent pas. La nuit infrarouge reste gérée par NightOptics.

const MOODS: Dictionary = {
	&"dawn": {"top": "#1d3f86", "horizon": "#ffab78", "fog": "#d99a86", "density": 0.0005, "sun": "#ffd0a0", "cloud": "#e9b9a8",
		"energy": 1.15, "deep": "#12305f", "shallow": "#3f7d9c", "foam": "#ffe1c4", "angle": -24.0, "glint": 0.7},
	&"dusk": {"top": "#17134a", "horizon": "#f2604f", "fog": "#7d3f63", "density": 0.00062, "sun": "#ffa06a", "cloud": "#a4527a",
		"energy": 1.2, "deep": "#12174a", "shallow": "#3d3f86", "foam": "#f0a29a", "angle": -14.0, "glint": 0.8},
	&"storm": {"top": "#111a26", "horizon": "#52666f", "fog": "#43555f", "density": 0.0011, "sun": "#b4c6d2", "cloud": "#3b4852",
		"energy": 0.6, "deep": "#0a1d2a", "shallow": "#225058", "foam": "#b4c9cf", "angle": -50.0, "glint": 0.05},
}


static func apply(world: WorldEnvironment, sun: DirectionalLight3D, ocean: MeshInstance3D, scenery: OceanScenery, mood: StringName) -> void:
	if not MOODS.has(mood):
		return
	var m: Dictionary = MOODS[mood]
	var env := world.environment.duplicate(true) as Environment
	world.environment = env
	var sky := env.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color(m["top"])
	sky.sky_horizon_color = Color(m["horizon"])
	sky.ground_horizon_color = Color(m["fog"])
	sky.ground_bottom_color = Color(m["fog"])
	sky.sky_curve = 0.2
	# Le brouillard ne recouvre plus le ciel : le dégradé reste franc.
	env.fog_sky_affect = 0.15
	env.ambient_light_energy = 0.75
	env.fog_light_color = Color(m["fog"])
	env.fog_density = m["density"]
	sun.light_color = Color(m["sun"])
	sun.light_energy = m["energy"]
	sun.rotation_degrees.x = m["angle"]
	var water := ocean.get_active_material(0).duplicate() as ShaderMaterial
	ocean.material_override = water
	water.set_shader_parameter("deep_color", Color(m["deep"]))
	water.set_shader_parameter("shallow_color", Color(m["shallow"]))
	water.set_shader_parameter("sky_color", Color(m["horizon"]).lerp(Color(m["fog"]), 0.5))
	water.set_shader_parameter("foam_color", Color(m["foam"]))
	water.set_shader_parameter("sun_dir", sun.global_basis.z)
	water.set_shader_parameter("glint_strength", m["glint"])
	scenery.tint_clouds(Color(m["cloud"]))
