class_name ExplosionPool
extends Node3D
## Explosions poolées en trois couches low-poly, sans particules :
## - noyau blanc-jaune additif, très bref (lisibilité de l'instant d'impact) ;
## - boule de feu colorée en mélange normal (l'additif se délavait en rose pâle sur ciel clair) ;
## - fumée grise opaque-dégradée, plus lente, qui monte et se dilate.
## Aucune allocation pendant le jeu : `pool_size` emplacements créés au démarrage,
## le plus ancien est réutilisé si tous sont occupés. 3 draw calls par explosion active.

@export_range(1, 32, 1) var pool_size: int = 8

## Part de la durée occupée par le noyau.
const CORE_SHARE: float = 0.35
## Durée de la fumée relative à la boule de feu.
const SMOKE_STRETCH: float = 1.8
## Montée de la fumée, en diamètres de l'explosion, sur toute sa durée.
const SMOKE_RISE: float = 0.6
const CORE_COLOR := Color(1.0, 0.97, 0.85)
const SMOKE_COLOR := Color(0.22, 0.21, 0.21)
## Le feu tourne au rouge sombre en refroidissant.
const FIRE_END_COLOR := Color(0.55, 0.12, 0.05)

var _slots: Array[Dictionary] = []
var _next: int = 0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	for i: int in pool_size:
		_slots.append({
			"core": _make(sphere, BaseMaterial3D.BLEND_MODE_ADD),
			"fire": _make(sphere, BaseMaterial3D.BLEND_MODE_MIX),
			"smoke": _make(sphere, BaseMaterial3D.BLEND_MODE_MIX),
			"age": 0.0, "duration": 1.0, "size": 1.0, "color": Color.WHITE,
			"origin": Vector3.ZERO, "active": false,
		})


func _make(mesh: Mesh, blend: BaseMaterial3D.BlendMode) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = blend
	# Sans brouillard : sinon la fumée prend la teinte du ciel et le feu se délave à distance.
	mat.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	mi.top_level = true
	add_child(mi)
	return mi


## Lance une explosion de diamètre final `size` ; `duration` = durée de la boule de feu.
func spawn(at: Vector3, size: float = 4.0, duration: float = 0.6,
		color: Color = Color(1.0, 0.55, 0.15)) -> void:
	var slot: Dictionary = _slots[_next]
	_next = (_next + 1) % pool_size
	slot["age"] = 0.0
	slot["duration"] = duration
	slot["size"] = size
	slot["color"] = color
	slot["origin"] = at
	slot["active"] = true
	_apply(slot)


## Flash d'impact : court, blanc, compact (sans fumée visible : durée trop brève).
func flash(at: Vector3) -> void:
	spawn(at, 2.0, 0.15, Color(1.0, 0.95, 0.8))


func active_count() -> int:
	var n: int = 0
	for slot: Dictionary in _slots:
		n += 1 if bool(slot["active"]) else 0
	return n


func _process(delta: float) -> void:
	for slot: Dictionary in _slots:
		if not bool(slot["active"]):
			continue
		slot["age"] = float(slot["age"]) + delta
		_apply(slot)


func _apply(slot: Dictionary) -> void:
	var age: float = slot["age"]
	var dur: float = slot["duration"]
	var size: float = slot["size"]
	var origin: Vector3 = slot["origin"]
	var col: Color = slot["color"]
	var t_core: float = age / (dur * CORE_SHARE)
	var t_fire: float = age / dur
	var t_smoke: float = age / (dur * SMOKE_STRETCH)
	_layer(slot["core"], origin, size * (0.35 + 0.25 * t_core), CORE_COLOR, 1.0 - t_core, t_core < 1.0)
	# Opaque au début puis s'estompe vite en fin de vie : couleur franche, lisible de jour.
	_layer(slot["fire"], origin, size * (0.3 + 0.7 * sqrt(minf(t_fire, 1.0))),
		col.lerp(FIRE_END_COLOR, minf(t_fire, 1.0)),
		0.95 * (1.0 - t_fire * t_fire), t_fire < 1.0)
	# La fumée n'apparaît vraiment qu'une fois la boule de feu entamée.
	var smoke_alpha: float = 0.85 * clampf(t_fire * 2.0, 0.0, 1.0) * (1.0 - t_smoke)
	var rise: Vector3 = Vector3.UP * size * SMOKE_RISE * t_smoke
	_layer(slot["smoke"], origin + rise, size * (0.5 + 0.8 * sqrt(minf(t_smoke, 1.0))), SMOKE_COLOR,
		smoke_alpha, t_smoke < 1.0 and dur >= 0.3)
	if t_smoke >= 1.0 and t_fire >= 1.0:
		slot["active"] = false


func _layer(mi: MeshInstance3D, at: Vector3, scale_m: float, col: Color, alpha: float, on: bool) -> void:
	mi.visible = on and alpha > 0.0
	if not mi.visible:
		return
	mi.global_position = at
	mi.scale = Vector3.ONE * scale_m
	(mi.material_override as StandardMaterial3D).albedo_color = Color(col, clampf(alpha, 0.0, 1.0))
