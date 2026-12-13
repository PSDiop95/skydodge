extends SceneTree
## Crash : percuter un décor solide ou plonger dans l'eau détruit l'avion et termine la partie.
## Règle validée par l'utilisateur le 2026-12-13.

const FLIGHT_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"

var _checks: int = 0
var _fails: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
	print(("  OK   " if ok else "  FAIL ") + label)


func _run() -> void:
	await _test_hit_volumes()
	await _test_structure_crash_in_flight_scene()
	await _test_survival_run_ends_on_crash()
	await _test_survival_run_ends_in_water()
	print("CRASH: %d vérifications, %d échec(s)" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _solid(scenery: OceanScenery, kind: String) -> MeshInstance3D:
	for c: Dictionary in scenery._colliders:
		if String(c["kind"]) == kind:
			return c["node"]
	return null


func _test_hit_volumes() -> void:
	# Arrange
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var scenery: OceanScenery = scene.scenery
	var island: MeshInstance3D = _solid(scenery, "main_island")
	var ship: MeshInstance3D = _solid(scenery, "ship")
	var box: AABB = island.global_transform * island.mesh.get_aabb()
	# Act / Assert
	_expect(scenery.solid_count() >= 15, "décors solides enregistrés (%d)" % scenery.solid_count())
	var foot: Vector3 = island.global_position + Vector3(0, 3, 0)
	_expect(scenery.hit_test(foot, 1.5) == "main_island", "au pied de l'île principale : collision")
	_expect(scenery.hit_test(Vector3(foot.x, box.end.y + 20.0, foot.z), 1.5) == "",
		"au-dessus du sommet : pas de collision")
	var flank: Vector3 = Vector3(box.end.x - 2.0, box.end.y - 5.0, island.global_position.z)
	_expect(scenery.hit_test(flank, 1.5) == "", "coin de la boîte hors du cône (pas de mur invisible)")
	_expect(scenery.hit_test(Vector3(0, 30, 0), 1.5) == "", "centre de la zone dégagé")
	var ship_pos: Vector3 = ship.global_position + Vector3(0, 3, 0)
	_expect(scenery.hit_test(ship_pos, 1.5) == "ship", "coque d'un navire : collision")
	for i: int in 60:
		await process_frame
	var moved: Vector3 = ship.global_position + Vector3(0, 3, 0)
	_expect(moved.distance_to(ship_pos) > 1.0 and scenery.hit_test(moved, 1.5) == "ship",
		"le volume suit le navire en mouvement")
	scene.queue_free()
	await process_frame


func _test_structure_crash_in_flight_scene() -> void:
	# Arrange
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var island: MeshInstance3D = _solid(scene.scenery, "island")
	var health: AircraftHealth = scene.health
	var dodge: DodgeController = scene.dodge
	# Act : l'avion est placé dans une île, en pleine esquive (invulnérable aux menaces)
	dodge.try_dodge(Vector2.RIGHT, 0.0)
	scene.aircraft.global_position = island.global_position + Vector3(0, 2, 0)
	scene._process(0.016)
	# Assert
	_expect(health.state == AircraftHealth.State.DESTROYED, "collision avec une île : avion détruit, même en esquive")
	_expect(scene.crashed_into == "island", "décor percuté identifié (%s)" % scene.crashed_into)
	_expect(scene.explosions.active_count() >= 1, "explosion du crash")
	scene.queue_free()
	await process_frame


func _test_survival_run_ends_on_crash() -> void:
	# Arrange
	var scene: Node = (load(SURVIVAL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var platform: MeshInstance3D = _solid(scene.scenery, "platform")
	var ended: Array[Dictionary] = []
	scene.session.run_ended.connect(func(r: Dictionary) -> void: ended.append(r))
	# Act
	scene.aircraft.global_position = platform.global_position + Vector3(0, 4, 0)
	scene._process(0.016)
	scene.session.step(scene.session.ending_delay + 0.1)
	await process_frame
	# Assert
	_expect(not ended.is_empty() and not scene.session.is_running(), "Survie : crash sur plateforme = fin de partie")
	_expect(scene.results.visible, "Survie : écran de résultats affiché après le crash")
	scene.queue_free()
	await process_frame


func _test_survival_run_ends_in_water() -> void:
	# Arrange
	var scene: Node = (load(SURVIVAL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var ended: Array[Dictionary] = []
	scene.session.run_ended.connect(func(r: Dictionary) -> void: ended.append(r))
	var a: PlayerAircraft = scene.aircraft
	a.reset_orientation(Vector3(0, 5, 0), 0.0)
	# Act : piqué vers l'eau
	for i: int in 120:
		a.input_vector = Vector2(0, -1)
		a.step(1.0 / 60.0)
		if scene.health.state == AircraftHealth.State.DESTROYED:
			break
	var splashes: int = scene.explosions.active_count()
	scene.session.step(scene.session.ending_delay + 0.1)
	await process_frame
	# Assert
	_expect(not ended.is_empty(), "Survie : plongeon dans l'eau = fin de partie")
	_expect(splashes >= 2, "gerbe d'eau en plus de l'explosion (%d)" % splashes)
	scene.queue_free()
	await process_frame
