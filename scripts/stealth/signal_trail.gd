class_name SignalTrail
extends Node3D
## Signaux à intercepter entre le départ et la cible. Ils guident l'approche à basse
## altitude, rechargent le boost et donnent une médaille s'ils sont tous pris.

signal collected(index: int, total: int)

const MODEL := preload("res://assets/fleet/signal.glb")
const BEAM := preload("res://assets/effects/spatial_fx_beam.gdshader")
const PICK_RADIUS := 15.0
const FIRST := 190.0
const SPACING := 78.0
const SWAY := 46.0

var points := PackedVector3Array()
var taken: Array[bool] = []
var count: int = 0
var _nodes: Array[Node3D] = []
var _clock: float = 0.0


## Tracé pur : ondule autour de l'axe départ → cible, à une altitude discrète.
## `is_blocked` (Vector3 -> bool) écarte les points placés dans un décor.
static func route(target: Vector3, amount: int, end_margin: float, is_blocked: Callable = Callable()) -> PackedVector3Array:
	var out := PackedVector3Array()
	var flat := Vector3(target.x, 0, target.z)
	var axis := flat.normalized()
	var side := Vector3(-axis.z, 0, axis.x)
	var last := maxf(flat.length() - end_margin, FIRST)
	for i: int in amount:
		var along := minf(FIRST + SPACING * i, FIRST + (last - FIRST) * float(i) / maxf(amount - 1, 1))
		var height := 36.0 + 14.0 * sin(i * 1.3 + 0.6)
		var point := axis * along + side * sin(i * 0.95) * SWAY + Vector3.UP * height
		if is_blocked.is_valid():
			for attempt: int in 8:
				if not is_blocked.call(point):
					break
				var shift := (attempt / 2 + 1) * 45.0 * (1.0 if attempt % 2 == 0 else -1.0)
				point = axis * along + side * shift + Vector3.UP * height
		out.append(point)
	return out


func build(route_points: PackedVector3Array) -> void:
	points = route_points
	var beam_mesh := CylinderMesh.new()
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	beam_mesh.top_radius = 1.1
	beam_mesh.bottom_radius = 1.1
	beam_mesh.height = 1.0
	beam_mesh.radial_segments = 8
	beam_mesh.rings = 1
	var glow := ShaderMaterial.new()
	glow.shader = BEAM
	glow.set_shader_parameter("tint", Color("#42e5ff"))
	glow.set_shader_parameter("strength", 0.75)
	for p: Vector3 in points:
		var node := Node3D.new()
		node.position = p
		var gem := MODEL.instantiate() as Node3D
		gem.scale = Vector3.ONE * 1.5
		node.add_child(gem)
		var beam := MeshInstance3D.new()
		beam.mesh = beam_mesh
		beam.material_override = glow
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.scale.y = p.y
		beam.position.y = -p.y * 0.5
		node.add_child(beam)
		add_child(node)
		_nodes.append(node)
	reset()


func reset() -> void:
	count = 0
	taken.resize(points.size())
	taken.fill(false)
	for node: Node3D in _nodes:
		node.show()


func is_complete() -> bool:
	return count == points.size()


## Prochain signal utile (le plus proche devant ou, à défaut, le plus proche), INF sinon.
func next_from(origin: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for i: int in points.size():
		if not taken[i]:
			var d := origin.distance_squared_to(points[i])
			if d < best_d:
				best_d = d
				best = points[i]
	return best


func step(delta: float, pilot: Vector3) -> void:
	_clock += delta
	for i: int in points.size():
		if taken[i]:
			continue
		_nodes[i].rotation.y = _clock * 1.8 + i
		if pilot.distance_to(points[i]) <= PICK_RADIUS:
			taken[i] = true
			count += 1
			_nodes[i].hide()
			collected.emit(i, points.size())
