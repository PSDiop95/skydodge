class_name RibbonTrail
extends MeshInstance3D
## Ruban continu (bande lisse) qui suit le nœud parent : tourbillons marginaux d'aile.
## Un point est enregistré à CHAQUE image (pas d'échantillonnage à intervalle) et la bande
## est reconstruite en une seule bande de triangles, orientée face à la caméra.
## Profil « fumée » : la bande naît en pointe fine au saumon (pas de départ carré),
## s'élargit et ondule en vieillissant (turbulence qui croît avec l'âge, dérive au vent),
## puis s'efface. 1 draw call, ~2 × max_points sommets.

## Durée de vie d'un point du ruban (s) : longueur visible de la bande.
@export var lifetime: float = 0.55
## Largeur maximale, atteinte vers la queue (m) ; nulle au saumon.
@export var width: float = 0.55
@export var color: Color = Color(1.0, 1.0, 1.0, 0.7)
## Amplitude de l'ondulation en fin de vie (m) : la bande flotte comme une fumée.
@export var float_amount: float = 1.4
## Part de la vie pendant laquelle la pointe s'ouvre et apparaît en fondu.
const HEAD_SHARE: float = 0.07
## Fréquences de l'ondulation (rad/s), sur trois axes, pour un mouvement non mécanique.
const WAVE_FREQ: Vector3 = Vector3(5.1, 3.7, 4.3)
## Plafond de points mémorisés (un par image) : borne le coût si l'image ralentit.
@export_range(4, 128, 1) var max_points: int = 48
## La bande s'efface en passant près de la caméra (sinon la perspective l'élargit en
## « lignes de route » au bas de l'écran).
const CAMERA_FADE_NEAR: float = 3.0
const CAMERA_FADE_FAR: float = 9.0

var _points: PackedVector3Array = PackedVector3Array()
var _ages: PackedFloat32Array = PackedFloat32Array()
## Instant de naissance de chaque point : phase de l'ondulation, continue le long de la
## bande (des points voisins ondulent ensemble : vague lisse, pas de zigzag).
var _births: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0
var _depositing: bool = false
var _anchor: Node3D
var _mesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anchor = get_parent() as Node3D
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = _mesh


func start() -> void:
	if not _depositing:
		_points.clear()
		_ages.clear()
		_births.clear()
	_depositing = true


## Arrêt : plus de nouveaux points, la bande existante finit de s'effacer.
func stop() -> void:
	_depositing = false


func is_depositing() -> bool:
	return _depositing


func point_count() -> int:
	return _points.size()


## Largeur et opacité à une fraction d'âge (0 = saumon, 1 = queue).
## Largeur : 0 au saumon, s'ouvre sur HEAD_SHARE, puis continue de s'élargir (diffusion).
func width_at(age_fraction: float) -> float:
	var head: float = smoothstep(0.0, HEAD_SHARE, age_fraction)
	return width * head * (0.25 + 0.75 * age_fraction)


## Opacité : apparaît en fondu à la pointe, s'efface progressivement vers la queue.
func alpha_at(age_fraction: float) -> float:
	var head: float = smoothstep(0.0, HEAD_SHARE, age_fraction)
	var tail: float = 1.0 - age_fraction
	return color.a * head * tail * sqrt(tail)


## Position affichée d'un point : naissance + vent + ondulation qui croît avec l'âge.
func displaced(i: int, wind: Vector3) -> Vector3:
	var age: float = _ages[i]
	var f: float = clampf(age / lifetime, 0.0, 1.0)
	var t: float = _births[i]
	var amp: float = float_amount * f * sqrt(f)
	var wave := Vector3(sin(t * WAVE_FREQ.x + age * 2.0), cos(t * WAVE_FREQ.y + age * 1.6) * 0.8,
		sin(t * WAVE_FREQ.z + 1.3) * 0.5)
	return _points[i] + wind * age + wave * amp


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	for i: int in _ages.size():
		_ages[i] += delta
	# Retire les points trop vieux (les plus anciens sont en fin de tableau).
	while not _ages.is_empty() and _ages[_ages.size() - 1] >= lifetime:
		_ages.resize(_ages.size() - 1)
		_points.resize(_points.size() - 1)
		_births.resize(_births.size() - 1)
	if _depositing and _anchor != null:
		_points.insert(0, _anchor.global_position)
		_ages.insert(0, 0.0)
		_births.insert(0, _clock)
		if _points.size() > max_points:
			_points.resize(max_points)
			_ages.resize(max_points)
			_births.resize(max_points)
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var n: int = _points.size()
	if n < 2:
		return
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye: Vector3 = cam.global_position if cam != null else _points[0] + Vector3.UP * 10.0
	var wind: Vector3 = Wind.velocity()
	var pos := PackedVector3Array()
	pos.resize(n)
	for i: int in n:
		pos[i] = displaced(i, wind)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		# Tangente lissée (points voisins) : pas de cassure d'un segment à l'autre.
		var tangent: Vector3 = (pos[mini(i + 1, n - 1)] - pos[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = tangent.cross(eye - pos[i]).normalized()
		if not side.is_finite() or side.is_zero_approx():
			side = Vector3.RIGHT
		var f: float = clampf(_ages[i] / lifetime, 0.0, 1.0)
		var half: float = width_at(f) * 0.5
		var near: float = smoothstep(CAMERA_FADE_NEAR, CAMERA_FADE_FAR, pos[i].distance_to(eye))
		var col := Color(color, alpha_at(f) * near)
		_mesh.surface_set_color(col)
		_mesh.surface_add_vertex(pos[i] + side * half)
		_mesh.surface_set_color(col)
		_mesh.surface_add_vertex(pos[i] - side * half)
	_mesh.surface_end()
