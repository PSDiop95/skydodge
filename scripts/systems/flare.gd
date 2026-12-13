class_name Flare
extends Node3D
## Leurre thermique largué (poolé par FlareController). Cible de substitution pour
## les missiles à guidage thermique. `serial` change à chaque largage : un même
## largage ne détourne une menace qu'une fois, même si le nœud est réutilisé.

var active: bool = false
var serial: int = 0
var velocity: Vector3 = Vector3.ZERO
var age: float = 0.0
var profile: FlareProfile

## Rendu : noyau blanc incandescent + halo orangé qui scintille, et panache de fumée blanche
## qui s'élargit, dérive au vent et persiste après l'extinction du leurre.
## La logique de leurre (actif, durée, cible) n'est pas modifiée par ce rendu.
const CORE_COLOR := Color(1.0, 1.0, 0.95, 1.0)
const HALO_COLOR := Color(1.0, 0.55, 0.15, 0.6)
## Fréquence du scintillement du halo (Hz) et amplitude relative.
const FLICKER_HZ: float = 18.0
const FLICKER_AMOUNT: float = 0.3

var _glow: MeshInstance3D
var _halo: MeshInstance3D
var _trail: TrailEffect
var _flicker_seed: float = 0.0


func _init() -> void:
	top_level = true


func _ready() -> void:
	_glow = _make_sphere(&"Glow", 0.22, CORE_COLOR)
	_halo = _make_sphere(&"Halo", 0.38, HALO_COLOR)
	_trail = TrailEffect.new()
	_trail.name = &"Trail"
	_trail.start_size = 0.6
	_trail.end_size = 4.2
	_trail.segment_count = 40
	_trail.sample_interval = 0.06
	_trail.jitter = 0.4
	_trail.drift_with_wind = true
	_trail.color = Color(0.97, 0.97, 0.96, 0.85)
	add_child(_trail)
	_set_enabled(false)


func _make_sphere(node_name: StringName, radius: float, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func launch(start: Vector3, start_velocity: Vector3, new_serial: int, p: FlareProfile) -> void:
	profile = p
	serial = new_serial
	global_position = start
	velocity = start_velocity
	age = 0.0
	active = true
	_flicker_seed = float(new_serial) * 1.7
	_set_enabled(true)
	if _trail:
		_trail.clear()  # leurre recyclé : l'ancienne fumée ne doit pas réapparaître


## Extinction : le leurre ne compte plus comme cible ; sa fumée reste visible et s'estompe.
func deactivate() -> void:
	active = false
	if _glow:
		_glow.visible = false
		_halo.visible = false
	if _trail and visible:
		_trail.stop_emitting()
	else:
		_set_enabled(false)


func _process(delta: float) -> void:
	if active:
		step(delta)
	elif _trail != null and not _trail.has_visible_puffs():
		_set_enabled(false)


func step(delta: float) -> void:
	age += delta
	velocity.y -= profile.gravity * delta
	global_position += velocity * delta
	var fade: float = 1.0 - clampf(age / profile.lifetime, 0.0, 1.0)
	_glow.scale = Vector3.ONE * (0.6 + 0.8 * fade)
	var flicker: float = 1.0 + FLICKER_AMOUNT * sin(age * TAU * FLICKER_HZ + _flicker_seed) \
		* sin(age * TAU * FLICKER_HZ * 0.37)
	_halo.scale = Vector3.ONE * (0.5 + 0.9 * fade) * flicker
	if age >= profile.lifetime:
		deactivate()


func _set_enabled(enabled: bool) -> void:
	visible = enabled
	set_process(enabled)
	if _glow:
		_glow.visible = enabled
		_halo.visible = enabled
	if _trail:
		_trail.emitting = enabled
