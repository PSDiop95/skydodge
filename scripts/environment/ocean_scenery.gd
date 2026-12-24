class_name OceanScenery
extends Node3D
## Instancie les décors du kit Blender (`ocean_kit.glb`) selon `OceanLayout`.
## Décors avec volumes simplifiés, un seul GLB chargé, matériaux partagés par le kit.

## Sillage : blanc translucide, non éclairé (peu coûteux, ne masque pas la mer).
static var _wake_material: StandardMaterial3D
static var _cloud_material: StandardMaterial3D

## Décors solides : l'avion qui les touche s'écrase. Nuages, écume et sillages exclus.
const SOLID_KINDS: Array[String] = ["island", "main_island", "spire", "reef", "platform", "ship"]
## Reliefs coniques (îles, aiguilles, récifs) : volume = cône inscrit dans la boîte du mesh,
## rétréci pour suivre les flancs ; plateformes et navires : boîte du mesh.
const CONE_KINDS: Array[String] = ["island", "main_island", "spire", "reef"]
## Part du demi-côté de la boîte retenue comme rayon de base du cône (îles irrégulières).
const CONE_BASE_SHARE: float = 0.85

const KIT_PATH: String = "res://assets/environments/ocean/ocean_kit.glb"

var escort_meshes: Array[MeshInstance3D] = []
var carrier: MeshInstance3D
var main_island: MeshInstance3D
var variant: int = 0
var _kit: Node
var _spawned: int = 0
## Navires en mouvement : {node, wake, base, dir, s, min, max, speed}.
var _ships: Array[Dictionary] = []
## Volumes solides : {node, aabb (locale au mesh), cone, kind}. Suivent les navires.
var _colliders: Array[Dictionary] = []
## Nuages : dérivent avec le vent, recyclés de l'autre côté au-delà de `CLOUD_WRAP_RADIUS`.
var _clouds: Array[Node3D] = []
## Rayon horizontal au-delà duquel un nuage est renvoyé de l'autre côté (m).
const CLOUD_WRAP_RADIUS: float = 1700.0


func spawned_count() -> int:
	return _spawned


## Reconstruit le décor pour la variante `v` (reproductible).
func apply_variant(v: int) -> void:
	variant = posmod(v, OceanLayout.VARIANT_COUNT)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_ships.clear()
	_colliders.clear()
	_clouds.clear()
	escort_meshes.clear()
	carrier = null
	main_island = null
	_spawned = 0
	if _kit == null:
		var packed: PackedScene = load(KIT_PATH) as PackedScene
		if packed == null:
			push_warning("OceanScenery: kit introuvable (%s)" % KIT_PATH)
			return
		_kit = packed.instantiate()
	for e: Dictionary in OceanLayout.build(variant):
		_place(e)


func _place(e: Dictionary) -> void:
	var node: MeshInstance3D = _add_piece(String(e["name"]), e)
	if e["name"] == "ship_carrier":
		carrier = node
		carrier.add_child(preload("res://assets/recon/flight_deck.glb").instantiate())
	if e["kind"] == "main_island":
		main_island = node
	if node != null and String(e["kind"]) == "cloud":
		_clouds.append(node)
	if node != null and SOLID_KINDS.has(String(e["kind"])):
		_colliders.append({"node": node, "aabb": node.mesh.get_aabb(),
			"cone": CONE_KINDS.has(String(e["kind"])), "kind": String(e["kind"])})
	if String(e["foam"]) != "":
		_add_piece(String(e["foam"]), e)
	if String(e["kind"]) == "ship" and node != null:
		if node != carrier:
			escort_meshes.append(node)
		var wake: MeshInstance3D = _add_piece(String(e["wake"]), e)
		var range_s: Vector2 = OceanLayout.ship_range(e)
		_ships.append({"node": node, "wake": wake, "base": e["position"], "dir": e["dir"], "yaw": e["yaw"],
			"stern": float(e["stern"]), "s": 0.0, "min": range_s.x,
			"max": range_s.y, "speed": float(e["speed"])})
		_move_ship(_ships.back())


## Les navires avancent à vitesse constante ; au bout de leur trajectoire (hors de vue,
## dans le brouillard) ils sont recyclés à l'autre extrémité.
func _process(delta: float) -> void:
	drift_clouds(delta, Wind.velocity())
	for ship: Dictionary in _ships:
		ship["s"] = float(ship["s"]) + float(ship["speed"]) * delta
		if float(ship["s"]) > float(ship["max"]):
			ship["s"] = float(ship["min"])
		_move_ship(ship)


func reset_carrier() -> void:
	for ship: Dictionary in _ships:
		if ship["node"] == carrier:
			ship["s"] = 0.0
			_move_ship(ship)


func _move_ship(ship: Dictionary) -> void:
	var dir: Vector3 = ship["dir"]
	var pos: Vector3 = (ship["base"] as Vector3) + dir * float(ship["s"])
	var basis := Basis(Vector3.UP, float(ship["yaw"]))
	(ship["node"] as Node3D).transform = Transform3D(basis, pos)
	var wake: Node3D = ship["wake"]
	if wake:
		# Le sillage part de la poupe (+Z local) et s'étire derrière le navire.
		wake.transform = Transform3D(basis, pos + basis * Vector3(0.0, 0.0, float(ship["stern"])))


func _add_piece(piece: String, e: Dictionary) -> MeshInstance3D:
	var src: Node3D = _kit.get_node_or_null(piece) as Node3D
	var mi: MeshInstance3D = src as MeshInstance3D
	if mi == null:
		return null
	var inst := MeshInstance3D.new()
	inst.mesh = mi.mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if piece.begins_with("wake"):
		inst.material_override = _wake()
	elif piece.begins_with("cloud"):
		inst.material_override = _cloud()
	var s: float = float(e["scale"])
	inst.transform = Transform3D(Basis(Vector3.UP, float(e["yaw"])).scaled(Vector3(s, s, s)), e["position"])
	add_child(inst)
	_spawned += 1
	return inst


## Couleur des nuages pour l'ambiance de cette partie (matériau propre au niveau).
func tint_clouds(color: Color) -> void:
	var mat := _cloud().duplicate() as StandardMaterial3D
	mat.albedo_color = color
	mat.emission = color
	mat.emission_energy_multiplier = 0.35
	for c: Node3D in _clouds:
		(c as MeshInstance3D).material_override = mat


func cloud_count() -> int:
	return _clouds.size()


## Les nuages avancent avec le vent ; passé le bord, ils repartent du côté opposé
## (hors de vue, dans la brume).
func drift_clouds(delta: float, wind: Vector3) -> void:
	var step_v := Vector3(wind.x, 0.0, wind.z) * delta
	for c: Node3D in _clouds:
		var p: Vector3 = c.position + step_v
		if Vector2(p.x, p.z).length() > CLOUD_WRAP_RADIUS:
			p = Vector3(-p.x, p.y, -p.z) + step_v.normalized() * 10.0
		c.position = p


func register_station(station: Node3D) -> void:
	_colliders.append({"node": station, "aabb": AABB(Vector3(-13, 12, -13), Vector3(26, 50, 26)), "cone": false, "kind": "radar"})
	_colliders.append({"node": station, "aabb": AABB(Vector3(-24, 0, -24), Vector3(48, 12, 48)), "cone": false, "kind": "deck"})


func register_buoy(node: Node3D) -> void:
	_colliders.append({"node": node, "aabb": AABB(Vector3(-4, -3, -4), Vector3(8, 31, 8)), "cone": false, "kind": "buoy"})


func register_annex(node: Node3D) -> void:
	for side in [-1, 1]:
		_colliders.append({"node": node, "aabb": AABB(Vector3(side * 18 - 4, 11, -9), Vector3(8, 9, 18)), "cone": false, "kind": "annex"})


func solid_count() -> int:
	return _colliders.size()


## Nature du décor solide touché par une sphère (`at`, `radius` en mètres), "" sinon.
## ~20 volumes testés par image, rejet rapide par boîte : négligeable sur mobile.
func hit_test(at: Vector3, radius: float) -> String:
	for c: Dictionary in _colliders:
		var node: Node3D = c["node"]
		if c["kind"] == "radar" and not node.visible:
			continue
		var xf: Transform3D = node.global_transform
		var local: Vector3 = xf.affine_inverse() * at
		var r: float = radius / xf.basis.get_scale().x
		var box: AABB = c["aabb"]
		if not box.grow(r).has_point(local):
			continue
		if not bool(c["cone"]):
			return String(c["kind"])
		# Cône : rayon de base proportionnel à la boîte, nul au sommet.
		var center: Vector3 = box.get_center()
		var base_r: float = maxf(box.size.x, box.size.z) * 0.5 * CONE_BASE_SHARE
		var h: float = clampf((local.y - box.position.y) / box.size.y, 0.0, 1.0)
		var dist: float = Vector2(local.x - center.x, local.z - center.z).length()
		if dist < base_r * (1.0 - h) + r:
			return String(c["kind"])
	return ""


func _exit_tree() -> void:
	if is_instance_valid(_kit):
		_kit.free()
	_kit = null


static func _wake() -> StandardMaterial3D:
	if _wake_material == null:
		_wake_material = StandardMaterial3D.new()
		_wake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wake_material.albedo_color = Color(1, 1, 1, 0.45)
		_wake_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _wake_material


## Nuages : vus surtout par-dessous, l'éclairage seul les rend gris. Une émission douce
## les garde blancs et lisibles sur le ciel, sans transparence (coût mobile).
static func _cloud() -> StandardMaterial3D:
	if _cloud_material == null:
		_cloud_material = StandardMaterial3D.new()
		_cloud_material.albedo_color = Color(0.97, 0.98, 1.0)
		_cloud_material.emission_enabled = true
		_cloud_material.emission = Color(0.82, 0.88, 0.96)
		_cloud_material.emission_energy_multiplier = 0.55
		_cloud_material.roughness = 1.0
	return _cloud_material
