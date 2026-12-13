extends SceneTree
## Tests headless de l'environnement Océan : disposition, variantes, décors sans collision.
## Lancement : Godot --headless --path . --script res://tests/environment/ocean_tests.gd

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_layout()
	await _test_scenery()
	_test_ships_move()
	await process_frame
	print("OCEAN: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _test_layout() -> void:
	var a: Array[Dictionary] = OceanLayout.build(0)
	var a2: Array[Dictionary] = OceanLayout.build(0)
	_expect(a.size() > 10, "variante 0 : décors générés (%d)" % a.size())
	var same: bool = a.size() == a2.size()
	for i in mini(a.size(), a2.size()):
		same = same and a[i]["position"] == a2[i]["position"] and a[i]["name"] == a2[i]["name"]
	_expect(same, "même variante = même disposition (reproductible)")
	var sigs: Array[String] = []
	for v in OceanLayout.VARIANT_COUNT:
		var s: String = ""
		for e: Dictionary in OceanLayout.build(v):
			s += "%s%s;" % [e["name"], e["position"]]
		sigs.append(s)
	_expect(sigs[0] != sigs[1] and sigs[1] != sigs[2] and sigs[0] != sigs[2], "les %d variantes sont différentes" % OceanLayout.VARIANT_COUNT)
	for v in OceanLayout.VARIANT_COUNT:
		var clear: bool = true
		var overlap: bool = false
		var cloud_ok: bool = true
		var solid: Array[Dictionary] = []
		for e: Dictionary in OceanLayout.build(v):
			var p: Vector3 = e["position"]
			var d: float = Vector2(p.x, p.z).length()
			if e["kind"] == "ship":
				continue
			if e["kind"] == "cloud":
				cloud_ok = cloud_ok and d >= OceanLayout.CLOUD_MIN_RADIUS and p.y >= OceanLayout.CLOUD_MIN_Y and p.y <= OceanLayout.CLOUD_MAX_Y
			else:
				clear = clear and d >= 500.0
				solid.append(e)
		for i in solid.size():
			for j in range(i + 1, solid.size()):
				var pi: Vector3 = solid[i]["position"]
				var pj: Vector3 = solid[j]["position"]
				if Vector2(pi.x, pi.z).distance_to(Vector2(pj.x, pj.z)) < 60.0:
					overlap = true
		_expect(clear, "variante %d : cœur de combat (r<500 m) dégagé" % v)
		_expect(cloud_ok, "variante %d : nuages hors cœur, altitude %d–%d m" % [v, int(OceanLayout.CLOUD_MIN_Y), int(OceanLayout.CLOUD_MAX_Y)])
		_expect(not overlap, "variante %d : aucun chevauchement de décors" % v)
	_test_content()
	_expect(OceanLayout.build(OceanLayout.VARIANT_COUNT).size() == OceanLayout.build(0).size(), "variante hors plage ramenée dans la plage")


func _test_content() -> void:
	for v in OceanLayout.VARIANT_COUNT:
		var kinds: Dictionary = {}
		var ships_ok: bool = true
		var ship_count: int = 0
		for e: Dictionary in OceanLayout.build(v):
			kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
			if e["kind"] == "ship":
				ship_count += 1
				var dir: Vector3 = e["dir"]
				var rng_s: Vector2 = OceanLayout.ship_range(e)
				ships_ok = ships_ok and OceanLayout.ship_min_distance(e) >= 500.0 and is_equal_approx(dir.length(), 1.0) \
					and rng_s.x < 0.0 and rng_s.y > 0.0
		_expect(int(kinds.get("main_island", 0)) == 1, "variante %d : une île principale" % v)
		_expect(int(kinds.get("platform", 0)) == 2, "variante %d : 2 plateformes militaires" % v)
		_expect(ship_count == 4, "variante %d : 4 navires (porte-avions, 2 destroyers, patrouilleur)" % v)
		_expect(ships_ok, "variante %d : trajectoires des navires hors du cœur de combat (≥ 500 m)" % v)


func _test_ships_move() -> void:
	var sc := OceanScenery.new()
	root.add_child(sc)
	sc.apply_variant(0)
	var start: Array[Vector3] = []
	for s: Dictionary in sc._ships:
		start.append((s["node"] as Node3D).global_position)
	_expect(start.size() == 4, "4 navires animés instanciés")
	for s: Dictionary in sc._ships:
		sc._process(10.0)
	var moved: bool = true
	var wakes: bool = true
	for i in start.size():
		var s2: Dictionary = sc._ships[i]
		moved = moved and (s2["node"] as Node3D).global_position.distance_to(start[i]) > 20.0
		wakes = wakes and s2["wake"] != null
	_expect(moved, "les navires avancent (≥ 20 m en 10 s)")
	_expect(wakes, "chaque navire a un sillage")
	# Recyclage : au-delà de la fin de trajectoire, retour au début (jamais d'envol).
	var sh: Dictionary = sc._ships[0]
	sh["s"] = float(sh["max"]) - 0.1
	sc._process(1.0)
	_expect(float(sh["s"]) == float(sh["min"]), "navire recyclé en fin de trajectoire")
	sc.queue_free()


func _test_scenery() -> void:
	var sc := OceanScenery.new()
	root.add_child(sc)
	sc.apply_variant(1)
	await process_frame
	_expect(sc.spawned_count() > 25, "kit GLB chargé, pièces instanciées (%d)" % sc.spawned_count())
	var bodies: int = 0
	var tris: int = 0
	for c in sc.get_children():
		if c is CollisionObject3D or c.find_children("*", "CollisionObject3D", true, false).size() > 0:
			bodies += 1
		if c is MeshInstance3D and c.mesh:
			tris += c.mesh.get_faces().size() / 3
	_expect(bodies == 0, "aucun corps de collision dans les décors")
	_expect(tris < 6000, "budget triangles décor < 6000 (%d)" % tris)
	sc.apply_variant(2)
	await process_frame
	await process_frame
	_expect(sc.spawned_count() > 25 and sc.get_child_count() == sc.spawned_count(), "changement de variante : anciens décors libérés")
	sc.queue_free()
	await process_frame
	var m: MissionDefinition = load("res://resources/missions/survive_90s.tres")
	_expect(OceanLayout.variant_for(m) == OceanLayout.variant_for(m) and OceanLayout.variant_for(null) == 0, "variante de mission reproductible, 0 sans mission")
