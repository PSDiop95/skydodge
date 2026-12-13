class_name TrailEffect
extends MultiMeshInstance3D
## Traînée de fumée low-poly : volutes (octaèdres non éclairés) déposées aux dernières
## positions du parent. Un seul draw call par traînée, aucune particule.
## Deux styles :
## - `end_size` < 0 (défaut historique) : traînée fine qui rétrécit en s'estompant ;
## - `end_size` > `start_size` : fumée réaliste, chaque volute se dilate en vieillissant,
##   légèrement décalée au hasard (relief) et emportée par le vent (`drift_with_wind`).

@export_range(2, 64, 1) var segment_count: int = 10
@export_range(0.005, 0.5, 0.005) var sample_interval: float = 0.04
@export var start_size: float = 0.35
## Taille finale d'une volute ; négatif = style fin historique (rétrécit).
@export var end_size: float = -1.0
@export var color: Color = Color(0.92, 0.92, 0.9, 0.8)
## Décalage aléatoire maximal d'une volute à son dépôt (m), relatif à sa taille finale.
@export_range(0.0, 1.0, 0.05) var jitter: float = 0.0
## Les volutes dérivent avec le vent de la carte.
@export var drift_with_wind: bool = false
## Traînée non atténuée par le brouillard (repérage à distance des menaces).
@export var disable_fog: bool = true
## Les volutes s'effacent près de la caméra : la fumée des leurres et de l'avion, qui part
## vers l'arrière, ne doit pas boucher la vue (essai PC : gros blocs gris plein écran).
const CAMERA_FADE_NEAR: float = 2.0
## Faux pour les traînées fines attachées à l'avion (tourbillons d'aile), toujours proches
## de la caméra et qui ne bouchent pas la vue.
const CAMERA_FADE_FAR: float = 9.0
@export var fade_near_camera: bool = true
## Chaque volute est étirée jusqu'à la suivante : filet continu même quand l'avion parcourt
## plus d'un mètre entre deux images (tourbillons d'aile). Sinon : chapelet de points.
@export var stretch_to_segment: bool = false

var emitting: bool = true:
	set(value):
		emitting = value
		if not value:
			clear()

## Faux : plus de nouvelles volutes, les existantes finissent de vieillir (fumée qui reste).
var _depositing: bool = true
var _points: PackedVector3Array = PackedVector3Array()
var _spins: PackedFloat32Array = PackedFloat32Array()
var _head: int = 0
var _filled: int = 0
var _timer: float = 0.0
var _anchor: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anchor = get_parent() as Node3D
	_rng.randomize()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	# Volute low-poly arrondie (l'octaèdre 4×2 ressemblait à une boîte de près).
	mesh.radial_segments = 6
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = disable_fog
	mesh.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = segment_count
	_points.resize(segment_count)
	_spins.resize(segment_count)
	clear()


func clear() -> void:
	_depositing = true
	_head = 0
	_filled = 0
	_timer = 0.0
	if multimesh:
		multimesh.visible_instance_count = 0


## Arrête la traînée sans l'effacer : les volutes déjà déposées s'estompent normalement.
func stop_emitting() -> void:
	_depositing = false


## Reprend l'émission après `stop_emitting` (repart d'une traînée vide).
func resume_emitting() -> void:
	if not _depositing or not emitting:
		clear()
	emitting = true


func is_depositing() -> bool:
	return emitting and _depositing


func has_visible_puffs() -> bool:
	return multimesh != null and multimesh.visible_instance_count > 0


## Durée de vie d'une volute (s).
func lifetime() -> float:
	return segment_count * sample_interval


func is_growing() -> bool:
	return end_size > start_size


## Taille d'une volute selon sa fraction d'âge (0 = neuve, 1 = sur le point de disparaître).
func size_at(age_fraction: float) -> float:
	if is_growing():
		return lerpf(start_size, end_size, sqrt(age_fraction))
	return start_size * (0.3 + 0.7 * (1.0 - age_fraction))


func _process(delta: float) -> void:
	if not emitting or _anchor == null or not _anchor.is_visible_in_tree():
		return
	step(delta)


func step(delta: float) -> void:
	_timer += delta
	if not _depositing:
		_refresh()
		return
	if _timer >= sample_interval:
		_timer = fmod(_timer, sample_interval)
		_deposit(_anchor.global_position)
	if is_growing() or _timer < delta:
		_refresh()


func _deposit(at: Vector3) -> void:
	if jitter > 0.0:
		var j: float = jitter * maxf(start_size, end_size) * 0.5
		at += Vector3(_rng.randf_range(-j, j), _rng.randf_range(-j, j), _rng.randf_range(-j, j))
	_points[_head] = at
	_spins[_head] = _rng.randf() * TAU
	_head = (_head + 1) % segment_count
	_filled = mini(_filled + 1, segment_count)


## Volute `i` (0 = la plus récente) : transformation et couleur ; null si invisible.
## Séparé du rendu pour être testable (le MultiMesh n'est pas relisible en headless).
func puff(i: int, wind: Vector3) -> Array:
	var idx: int = (_head - 1 - i + segment_count) % segment_count
	var age: float = float(i) * sample_interval + _timer
	var life: float = lifetime()
	if i >= _filled or age >= life:
		return []
	var f: float = clampf(age / life, 0.0, 1.0)
	var s: float = size_at(f)
	var basis := Basis(Vector3.UP, _spins[idx]).scaled(Vector3(s, s * 0.85, s))
	if stretch_to_segment and i + 1 < _filled:
		var older: Vector3 = _points[(idx - 1 + segment_count) % segment_count]
		var seg: Vector3 = older - _points[idx]
		if seg.length() > 0.01:
			var up: Vector3 = Vector3.UP if absf(seg.normalized().y) < 0.95 else Vector3.RIGHT
			basis = Basis.looking_at(seg, up).scaled(Vector3(s, s, seg.length() + s))
			var mid: Vector3 = _points[idx] + seg * 0.5 + wind * age
			var a_mid: float = color.a * (1.0 - f)
			return [Transform3D(basis, mid), Color(color, a_mid)]
	var alpha: float = color.a * (1.0 - f) if not is_growing() else color.a * (1.0 - f * f)
	return [Transform3D(basis, _points[idx] + wind * age), Color(color, alpha)]


## Facteur d'opacité selon la distance à la caméra (0 collé, 1 au-delà de CAMERA_FADE_FAR).
static func camera_fade(distance: float) -> float:
	return smoothstep(CAMERA_FADE_NEAR, CAMERA_FADE_FAR, distance)


func _refresh() -> void:
	var wind: Vector3 = Wind.velocity() if drift_with_wind else Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() and fade_near_camera else null
	var shown: int = 0
	for i: int in _filled:
		var p: Array = puff(i, wind)
		if p.is_empty():
			break
		var xf: Transform3D = p[0]
		var col: Color = p[1]
		if cam != null:
			col.a *= camera_fade(xf.origin.distance_to(cam.global_position))
		multimesh.set_instance_transform(i, xf)
		multimesh.set_instance_color(i, col)
		shown += 1
	multimesh.visible_instance_count = shown
