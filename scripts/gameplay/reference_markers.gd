class_name ReferenceMarkers
extends MultiMeshInstance3D
## Repères visuels PROVISOIRES posés sur l'eau (bouées), en grille recyclée autour de
## l'avion dans toutes les directions : rendent la vitesse et les virages perceptibles
## en vol libre. Un seul draw call (MultiMesh). Les instances ne sont réécrites que
## lorsqu'elles changent de cellule. Décor sans collision.
## Déplace aussi l'océan (`ocean`) sous l'avion : traité APRÈS l'avion (ajouté après lui
## dans l'arbre), donc sans retard d'une frame.

@export_range(2, 16, 1) var grid_size: int = 8
@export_range(10.0, 500.0, 5.0) var spacing: float = 70.0
@export var marker_size: Vector3 = Vector3(1.5, 8.0, 1.5)
@export var color: Color = Color(0.95, 0.45, 0.2)
## Faux = bâtons invisibles et non calculés (l'océan continue de suivre l'avion).
@export var show_markers: bool = true

## Plan d'eau qui suit l'avion (texture en coordonnées monde : elle ne glisse pas).
var ocean: Node3D

var _target: Node3D
## Positions courantes (le serveur de rendu factice en headless ne les conserve pas).
var _positions: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	visible = show_markers
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := BoxMesh.new()
	mesh.size = marker_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = grid_size * grid_size
	_positions.resize(grid_size * grid_size)
	for i: int in _positions.size():
		_positions[i] = Vector3(INF, INF, INF)


func set_target(target: Node3D) -> void:
	_target = target
	update_markers()


func span() -> float:
	return spacing * grid_size


## Chaque instance occupe la cellule de la grille (modulo `grid_size`) la plus proche
## de l'avion : la grille reste centrée sur lui quel que soit son cap.
func update_markers() -> void:
	if _target == null:
		return
	var p: Vector3 = _target.global_position
	if ocean:
		ocean.global_position = Vector3(p.x, 0.0, p.z)
	if not show_markers:
		return
	var half: float = span() * 0.5
	for i: int in grid_size:
		for j: int in grid_size:
			var x: float = _wrap_axis(float(i) * spacing, p.x, half)
			var z: float = _wrap_axis(float(j) * spacing, p.z, half)
			var idx: int = i * grid_size + j
			var pos := Vector3(x, marker_size.y * 0.5, z)
			if pos != _positions[idx]:
				_positions[idx] = pos
				multimesh.set_instance_transform(idx, Transform3D(Basis.IDENTITY, pos))


func _process(_delta: float) -> void:
	update_markers()


## Coordonnée `base + k·span` la plus proche de `center`.
func _wrap_axis(base: float, center: float, half: float) -> float:
	var s: float = span()
	return base + s * floor((center - base + half) / s)


func marker_position(idx: int) -> Vector3:
	return _positions[idx]
