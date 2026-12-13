extends SceneTree
## Vent : profil, nuages qui dérivent, filets d'air, secousses visuelles, tourbillons d'aile.
## Tout est visuel : on vérifie aussi que la trajectoire de l'avion n'est pas modifiée.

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
	_test_profile()
	await _test_scene_wind()
	print("WIND: %d vérifications, %d échec(s)" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_profile() -> void:
	# Arrange
	var w := WindProfile.new()
	w.speed = 10.0
	w.gust_strength = 0.5
	# Act
	var lo: float = 99.0
	var hi: float = -99.0
	for i: int in 400:
		var g: float = w.gust(float(i) * 0.05)
		lo = minf(lo, g)
		hi = maxf(hi, g)
	# Assert
	_expect(lo >= 0.5 - 0.001 and hi <= 1.5 + 0.001 and hi - lo > 0.5, "rafales entre 0,5 et 1,5 (%.2f–%.2f)" % [lo, hi])
	_expect(is_equal_approx(w.direction().length(), 1.0) and is_zero_approx(w.direction().y), "direction horizontale unitaire")
	_expect(is_equal_approx(w.velocity(0.0).length(), 10.0 * w.gust(0.0)), "vitesse = direction × vitesse × rafale")


func _test_scene_wind() -> void:
	# Arrange
	var scene: Node = (load("res://scenes/gameplay/flight_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var scenery: OceanScenery = scene.scenery
	var a: PlayerAircraft = scene.aircraft
	var wind := Vector3(10, 0, 0)
	# Nuages
	var cloud: Node3D = scenery._clouds[0]
	var c0: Vector3 = cloud.position
	scenery.drift_clouds(2.0, wind)
	_expect(scenery.cloud_count() >= 6 and is_equal_approx(cloud.position.x - c0.x, 20.0),
		"nuages : dérive de 20 m en 2 s à 10 m/s")
	cloud.position = Vector3(OceanScenery.CLOUD_WRAP_RADIUS - 1.0, 300, 0)
	scenery.drift_clouds(1.0, wind)
	_expect(cloud.position.x < 0.0 and is_equal_approx(cloud.position.y, 300.0), "nuage au bord : renvoyé de l'autre côté, même altitude")
	# Filets d'air
	var streaks: WindStreaks = scene.get_node("WindStreaks")
	streaks.step(0.016, wind)
	var inside: bool = true
	for i: int in streaks.streak_count:
		inside = inside and streaks.is_inside(streaks.position_of(i) - a.global_position)
	_expect(inside, "filets d'air : tous dans la boîte autour de l'avion")
	_expect(streaks.relative_air(wind).dot(a.velocity) < 0.0, "air relatif opposé au déplacement de l'avion")
	a.global_position += Vector3(0, 0, -500)
	streaks.step(0.016, wind)
	inside = true
	for i: int in streaks.streak_count:
		inside = inside and streaks.is_inside(streaks.position_of(i) - a.global_position)
	_expect(inside, "avion déplacé de 500 m : filets recyclés autour de lui")
	# Secousses : visuelles, sans effet sur la trajectoire
	var buffet: WindBuffet = a.get_node("WindBuffet")
	var calm: float = buffet.amplitude()
	scene.boost.press()
	_expect(buffet.amplitude() > calm * 1.3, "boost : secousses plus fortes")
	var moved: bool = false
	var offsets: Array[float] = []
	for i: int in 20:
		buffet.step(0.03)
		offsets.append(a.visual_offset.z)
	moved = offsets.max() - offsets.min() > 0.001
	_expect(moved and absf(a.visual_offset.z) <= deg_to_rad(Wind.profile().buffet_degrees) * 1.7,
		"secousses : modèle qui oscille, amplitude bornée")
	scene.boost.reset()
	var twin: PlayerAircraft = (load("res://scenes/aircraft/player_aircraft.tscn") as PackedScene).instantiate()
	twin.zone = a.zone
	root.add_child(twin)
	twin.reset_orientation(Vector3(0, 80, 0), 0.0)
	a.reset_orientation(Vector3(0, 80, 0), 0.0)
	for i: int in 60:
		buffet.step(1.0 / 60.0)
		a.step(1.0 / 60.0)
		twin.step(1.0 / 60.0)
	_expect(a.global_position.distance_to(twin.global_position) < 0.01, "secousses sans effet sur la trajectoire")
	twin.queue_free()
	# Tourbillons d'aile
	var vort: WingVortices = a.get_node("WingVortices")
	a.input_vector = Vector2.ZERO
	vort.update()
	_expect(not vort.is_emitting(), "vol calme : pas de tourbillons d'aile")
	a.input_vector = Vector2(1, 0)
	vort.update()
	_expect(vort.is_emitting(), "virage serré : tourbillons d'aile")
	a.input_vector = Vector2.ZERO
	vort.update()
	_expect(not vort.is_emitting(), "fin du virage : les filets cessent")
	scene.boost.press()
	vort.update()
	var ribbons: Array = vort._trails
	_expect(ribbons.size() == 2 and (ribbons[0] as RibbonTrail).lifetime > WingVortices.LIFETIME_NORMAL,
		"boost : filets plus longs (effet de vitesse)")
	scene.boost.reset()
	_test_ribbon()
	scene.queue_free()
	await process_frame


func _test_ribbon() -> void:
	# Arrange : ruban attaché à un point qui avance de 1 m par image
	var anchor := Node3D.new()
	root.add_child(anchor)
	var ribbon := RibbonTrail.new()
	anchor.add_child(ribbon)
	ribbon.start()
	# Act
	for i: int in 20:
		anchor.global_position = Vector3(0, 50, -float(i))
		ribbon.step(1.0 / 60.0)
	# Assert : un point par image (bande continue), largeur et opacité décroissantes
	_expect(ribbon.point_count() == 20, "ruban : un point par image (%d), pas d'échantillons espacés" % ribbon.point_count())
	_expect(ribbon.width_at(0.0) == 0.0 and ribbon.width_at(0.5) > 0.0 and ribbon.width_at(1.0) > ribbon.width_at(0.5),
		"ruban : pointe fine au saumon (pas de départ carré), s'élargit comme une fumée")
	_expect(ribbon.alpha_at(0.0) == 0.0 and ribbon.alpha_at(0.3) > 0.0 and ribbon.alpha_at(1.0) == 0.0,
		"ruban : apparaît en fondu au saumon, s'efface vers la queue")
	var head: Vector3 = ribbon.displaced(0, Vector3.ZERO) - ribbon._points[0]
	var tail_i: int = ribbon.point_count() - 1
	var tail: Vector3 = ribbon.displaced(tail_i, Vector3.ZERO) - ribbon._points[tail_i]
	_expect(head.length() < 0.01 and tail.length() > head.length(), "ruban : collé au saumon, flotte en vieillissant (%.2f m)" % tail.length())
	var surf: Array = ribbon.mesh.surface_get_arrays(0)
	_expect((surf[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 40, "ruban : une seule bande de 2 × 20 sommets")
	ribbon.stop()
	for i: int in 40:
		ribbon.step(1.0 / 60.0)
	_expect(ribbon.point_count() == 0, "arrêt : la bande s'efface entièrement")
	anchor.free()
