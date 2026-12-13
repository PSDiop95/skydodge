extends SceneTree
## Effets Phase 7 : explosions en couches, écume au ras de l'eau, préchauffage des shaders.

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
	_test_explosion_layers()
	_test_water_spray()
	_test_smoke_trail()
	_test_flare_smoke_lingers()
	await _test_warmup_in_scene()
	print("EFFECTS: %d vérifications, %d échec(s)" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _test_explosion_layers() -> void:
	# Arrange
	var pool := ExplosionPool.new()
	pool.pool_size = 2
	root.add_child(pool)
	var core: MeshInstance3D = pool.get_child(0)
	var fire: MeshInstance3D = pool.get_child(1)
	var smoke: MeshInstance3D = pool.get_child(2)
	# Act : explosion de 0,6 s
	pool.spawn(Vector3(0, 10, 0), 4.0, 0.6)
	pool._process(0.05)
	# Assert
	_expect(core.visible and fire.visible, "début : noyau et boule de feu visibles")
	pool._process(0.4)
	_expect(not core.visible and fire.visible and smoke.visible, "milieu : noyau éteint, feu et fumée")
	_expect(smoke.global_position.y > 10.0, "la fumée monte (%.2f m)" % smoke.global_position.y)
	pool._process(0.3)
	_expect(not fire.visible and smoke.visible and pool.active_count() == 1, "après le feu : la fumée persiste")
	pool._process(0.5)
	_expect(pool.active_count() == 0 and not smoke.visible, "fin : emplacement libéré (1,08 s)")
	pool.flash(Vector3.ZERO)
	pool._process(0.05)
	_expect(not (pool.get_child(5) as MeshInstance3D).visible, "flash bref : pas de fumée")
	pool.spawn(Vector3.ZERO)
	pool.spawn(Vector3.ZERO)
	_expect(pool.active_count() == 2, "pool saturé : réutilisation sans allocation")
	pool.free()


func _test_water_spray() -> void:
	# Arrange
	var target := Node3D.new()
	root.add_child(target)
	var spray := WaterSpray.new()
	spray.target = target
	root.add_child(spray)
	# Act / Assert : en altitude, rien
	target.global_position = Vector3(0, 40, 0)
	spray.step(1.0)
	_expect(spray.active_count() == 0, "à 40 m : aucune écume")
	_expect(WaterSpray.intensity(40.0, 16.0) == 0.0 and WaterSpray.intensity(0.0, 16.0) == 1.0,
		"intensité : 0 au-dessus de 16 m, 1 au contact")
	target.global_position = Vector3(0, 3, 0)
	spray.step(0.5)
	var low: int = spray.active_count()
	_expect(low >= 5, "à 3 m : écume émise (%d taches en 0,5 s)" % low)
	var spot: Transform3D = spray.spot_transform(0)
	_expect(spot.origin.y > 0.0 and spot.origin.y < 0.2 and spot.basis.get_scale().x >= spray.start_size,
		"taches posées sur l'eau (y = %.2f m)" % spot.origin.y)
	target.global_position = Vector3(0, 13, 0)
	var spray2 := WaterSpray.new()
	spray2.target = target
	root.add_child(spray2)
	spray2.step(0.5)
	_expect(spray2.active_count() < low, "plus haut, moins d'écume (%d < %d)" % [spray2.active_count(), low])
	target.global_position = Vector3(0, 40, 0)
	spray.step(2.0)
	_expect(spray.active_count() == 0, "les taches s'estompent puis disparaissent")
	spray.free()
	spray2.free()
	target.free()


func _test_smoke_trail() -> void:
	# Arrange : fumée qui grossit, sans vent puis avec vent
	var anchor := Node3D.new()
	root.add_child(anchor)
	var trail := TrailEffect.new()
	trail.start_size = 0.5
	trail.end_size = 3.0
	trail.segment_count = 10
	trail.sample_interval = 0.1
	anchor.add_child(trail)
	# Act
	for i: int in 10:
		anchor.global_position = Vector3(0, 50, -float(i) * 10.0)
		trail.step(0.1)
	var newest: float = (trail.puff(0, Vector3.ZERO)[0] as Transform3D).basis.get_scale().x
	var oldest: float = (trail.puff(trail.multimesh.visible_instance_count - 1, Vector3.ZERO)[0] as Transform3D).basis.get_scale().x
	# Assert
	_expect(oldest > newest * 2.0, "fumée : les volutes anciennes sont plus larges (%.2f > %.2f)" % [oldest, newest])
	_expect(trail.size_at(0.0) == 0.5 and trail.size_at(1.0) == 3.0, "fumée : taille de 0,5 à 3 m")
	_expect(TrailEffect.camera_fade(1.0) == 0.0 and TrailEffect.camera_fade(12.0) == 1.0
		and TrailEffect.camera_fade(5.0) > 0.0, "fumée effacée collée à la caméra, pleine au loin")
	var legacy := TrailEffect.new()
	_expect(legacy.size_at(1.0) < legacy.size_at(0.0), "style fin historique conservé par défaut (rétrécit)")
	legacy.free()
	var last: int = trail.multimesh.visible_instance_count - 1
	var still: Vector3 = (trail.puff(last, Vector3.ZERO)[0] as Transform3D).origin
	var blown: Vector3 = (trail.puff(last, Wind.velocity())[0] as Transform3D).origin
	var p_old: Vector3 = blown - still
	var dir: Vector3 = Wind.profile().direction()
	_expect(Wind.profile().speed > 0.0, "vent de la carte chargé (%.1f m/s)" % Wind.profile().speed)
	_expect(Vector3(p_old.x, 0, p_old.z).dot(dir) > 1.0, "fumée : les volutes anciennes dérivent dans le sens du vent")
	trail.stop_emitting()
	trail.step(0.3)
	_expect(trail.has_visible_puffs(), "arrêt : la fumée reste visible un moment")
	trail.step(1.5)
	_expect(not trail.has_visible_puffs(), "arrêt : la fumée s'estompe puis disparaît")
	anchor.free()


func _test_flare_smoke_lingers() -> void:
	# Arrange
	var flare := Flare.new()
	root.add_child(flare)
	var profile: FlareProfile = load("res://resources/aircraft/f16_flares.tres")
	flare.launch(Vector3(0, 50, 0), Vector3(0, -5, 10), 1, profile)
	for i: int in 30:
		flare._process(1.0 / 30.0)
		(flare.get_node("Trail") as TrailEffect)._process(1.0 / 30.0)
	# Act
	flare.deactivate()
	# Assert
	var trail: TrailEffect = flare.get_node("Trail")
	_expect(not flare.active and flare.visible and trail.has_visible_puffs(),
		"leurre éteint : plus une cible, mais sa fumée reste")
	_expect(not (flare.get_node("Glow") as Node3D).visible, "leurre éteint : plus d'incandescence")
	for i: int in 100:
		trail._process(1.0 / 30.0)
		flare._process(1.0 / 30.0)
	_expect(not flare.visible, "fumée dissipée : leurre entièrement masqué")
	flare.launch(Vector3(0, 50, 0), Vector3.ZERO, 2, profile)
	_expect(not trail.has_visible_puffs(), "leurre recyclé : aucune ancienne fumée")
	flare.free()


func _test_warmup_in_scene() -> void:
	# Arrange / Act
	var scene: Node = (load("res://scenes/gameplay/flight_test.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var w: ShaderWarmup = scene.get_node_or_null("ShaderWarmup")
	# Assert
	_expect(w != null and w.copies() == 3, "préchauffage : 3 copies de menaces dessinées")
	if w != null:
		var c: Node = w.get_child(0)
		_expect(c.process_mode == Node.PROCESS_MODE_DISABLED and (c as Node3D).visible,
			"copies visibles mais inertes")
	var tm: ThreatManager = scene.get_node("ThreatManager")
	_expect(tm.active_count() == 0, "aucune menace de jeu créée par le préchauffage")
	_expect(scene.get_node_or_null("WaterSpray") != null, "écume présente dans la scène de vol")
	for i: int in 5:
		await process_frame
	_expect(scene.get_node_or_null("ShaderWarmup") == null, "préchauffage supprimé après quelques images")
	scene.queue_free()
	await process_frame
