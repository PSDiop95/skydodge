extends SceneTree
## Tests headless Phase 3 (menaces, collisions, dégâts, nettoyage).
##   Godot --headless --path . --script res://tests/enemies/threat_tests.gd
## Code de sortie 0 = succès, 1 = au moins un échec.

const AIRCRAFT_SCENE: String = "res://scenes/aircraft/player_aircraft.tscn"
const FLIGHT_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const AAM_SCENE: String = "res://scenes/enemies/air_to_air_missile.tscn"
const SAM_SCENE: String = "res://scenes/enemies/surface_to_air_missile.tscn"
const DRONE_SCENE: String = "res://scenes/enemies/kamikaze_drone.tscn"
const SCHEDULE: String = "res://resources/gameplay/threat_test_schedule.tres"
const DT: float = 1.0 / 60.0

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_health()
	await _test_manager_pools()
	await _test_air_to_air()
	await _test_surface_to_air()
	await _test_kamikaze()
	await _test_launcher_same_frame()
	await _test_launcher_retire()
	_test_detection_time()
	await _test_spawn_relative_to_heading()
	await _test_pursuit_after_u_turn()
	await _test_cleanup_real_distance()
	await _test_surface_to_air_lead()
	await _test_detection_marker()
	await _test_collision_damage()
	await _test_single_hit_and_destroyed()
	await _test_feedback()
	await _test_flight_scene()
	print("THREATS: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _new_aircraft() -> PlayerAircraft:
	var a: PlayerAircraft = (load(AIRCRAFT_SCENE) as PackedScene).instantiate()
	root.add_child(a)
	# Après add_child : `_ready` réactiverait le processing.
	a.set_process(false)
	return a


func _new_target(pos: Vector3) -> Node3D:
	var t := Node3D.new()
	root.add_child(t)
	t.global_position = pos
	return t


func _new_threat(path: String) -> Threat:
	var t: Threat = (load(path) as PackedScene).instantiate()
	root.add_child(t)
	return t


func _new_manager(target: Node3D) -> ThreatManager:
	var m := ThreatManager.new()
	m.air_to_air_scene = load(AAM_SCENE)
	m.surface_to_air_scene = load(SAM_SCENE)
	m.kamikaze_scene = load(DRONE_SCENE)
	m.schedule = load(SCHEDULE)
	m.auto_spawn = false
	root.add_child(m)
	m.target = target
	return m


func _physics_frames(n: int) -> void:
	for i: int in n:
		await physics_frame


# --- Résistance -------------------------------------------------------------

func _test_health() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	var h: AircraftHealth = a.get_node("Health")
	var states: Array = []
	var destroyed_count: Array[int] = [0]
	h.state_changed.connect(func(_p: int, c: int) -> void: states.append(c))
	h.destroyed.connect(func() -> void: destroyed_count[0] += 1)
	var maxr: float = h.profile.max_resistance
	_expect(h.state == AircraftHealth.State.NORMAL and is_equal_approx(h.resistance, maxr),
		"résistance initiale pleine, état NORMAL")
	var hurt: Area3D = a.get_node("Hurtbox")
	_expect(hurt.collision_layer == CollisionLayers.PLAYER_HURTBOX
		and hurt.collision_mask == CollisionLayers.THREATS, "hurtbox : couche joueur, masque menaces")
	_expect(h.apply_damage(10.0) == 10.0 and h.state == AircraftHealth.State.NORMAL,
		"dégât léger : reste NORMAL (au-dessus du seuil)")
	_expect(h.apply_damage(0.0) == 0.0 and h.apply_damage(-5.0) == 0.0, "dégât nul/négatif ignoré")
	h.apply_damage(maxr * (1.0 - h.profile.damaged_ratio))
	_expect(h.state == AircraftHealth.State.DAMAGED, "NORMAL -> DAMAGED sous le seuil (%.0f)" % h.resistance)
	var remaining: float = h.resistance
	var applied: float = h.apply_damage(maxr * 10.0)
	_expect(h.state == AircraftHealth.State.DESTROYED and h.resistance == 0.0,
		"DAMAGED -> DESTROYED à résistance nulle")
	_expect(is_equal_approx(applied, remaining),
		"dégât final borné à la résistance restante (%.0f)" % applied)
	_expect(h.apply_damage(50.0) == 0.0 and h.resistance == 0.0, "aucun dégât après destruction")
	_expect(destroyed_count[0] == 1, "signal destroyed émis une seule fois")
	_expect(states == [AircraftHealth.State.DAMAGED, AircraftHealth.State.DESTROYED],
		"séquence d'états NORMAL -> DAMAGED -> DESTROYED")
	await physics_frame
	_expect(not hurt.monitoring, "hurtbox désactivée après destruction")
	h.reset()
	await physics_frame
	_expect(h.state == AircraftHealth.State.NORMAL and is_equal_approx(h.resistance, maxr) and hurt.monitoring,
		"reset : NORMAL, pleine résistance, hurtbox réactivée")
	a.queue_free()
	await process_frame


# --- Pools et apparition ----------------------------------------------------

func _test_manager_pools() -> void:
	var target: Node3D = _new_target(Vector3(0, 8, 0))
	var m: ThreatManager = _new_manager(target)
	await physics_frame
	var all_ok: bool = true
	for type: ThreatManager.Type in ThreatManager.Type.values():
		var pool: Array[Threat] = m.pool(type)
		all_ok = all_ok and pool.size() == m.pool_size_per_type
		for t: Threat in pool:
			all_ok = all_ok and not t.active and not t.visible and not t.is_processing() \
				and t.collision_layer == CollisionLayers.THREATS and t.collision_mask == 0 \
				and not t.monitoring and not t.monitorable
	_expect(all_ok, "pools pré-instanciés, inactifs, couche menaces, sans surveillance")
	_expect(m.active_count() == 0, "aucune menace active au départ")

	var aam: Threat = m.spawn_default(ThreatManager.Type.AIR_TO_AIR)
	_expect(aam is AirToAirMissile and aam.active and aam.visible and aam.has_lock and aam.target == target,
		"missile air-air initialisé (actif, visible, verrouillé)")
	_expect(aam.global_position.z < target.global_position.z - 100.0 and absf(aam.global_position.x) > 10.0,
		"missile air-air apparaît devant, sur un flanc")
	_expect(aam.velocity.normalized().dot((target.global_position - aam.global_position).normalized()) > 0.99,
		"missile air-air lancé vers la cible")
	var sam: Threat = m.spawn_default(ThreatManager.Type.SURFACE_TO_AIR)
	_expect(sam is SurfaceToAirMissile and sam.active and sam.global_position.y < 3.0
		and sam.global_position.z < target.global_position.z - 100.0, "missile sol-air initialisé au sol, devant")
	var drone: Threat = m.spawn_default(ThreatManager.Type.KAMIKAZE)
	_expect(drone is KamikazeDrone and drone.active and drone.global_position.z < target.global_position.z - 100.0,
		"drone kamikaze initialisé à distance")
	_expect(m.active_count() == 3, "3 menaces actives")
	await physics_frame
	var shape: CollisionShape3D = aam.get_node("CollisionShape3D")
	_expect(aam.monitorable and not shape.disabled,
		"collision activée sur menace active")

	# Plafond d'instances simultanées.
	for i: int in 20:
		m.spawn_default(ThreatManager.Type.KAMIKAZE)
		m.spawn_default(ThreatManager.Type.AIR_TO_AIR)
	_expect(m.active_count() <= m.schedule.max_active, "plafond max_active respecté (%d)" % m.active_count())

	# Expiration -> retour au pool, réutilisation sans nouvelle instance.
	var before: int = m.get_child_count()
	var expired: Array[Threat] = []
	m.threat_expired.connect(func(t: Threat) -> void: expired.append(t))
	aam.age = aam.profile.lifetime
	aam.step(DT)
	_expect(expired.has(aam) and not aam.active and not aam.visible, "expiration -> menace rendue au pool")
	m.clear_all()
	_expect(m.active_count() == 0, "clear_all vide toutes les menaces")
	var reused: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, Vector3(0, 8, -50), Vector3.BACK)
	_expect(reused != null and m.get_child_count() == before, "réutilisation du pool sans instanciation")

	# Apparition automatique selon le planning.
	m.clear_all()
	m.auto_spawn = true
	m.reset_timers()
	m._process(m.schedule.initial_delay + 0.01)
	_expect(m.active_count() >= 1, "apparition automatique après le délai initial")
	m.queue_free()
	target.queue_free()
	await process_frame


# --- Comportements ----------------------------------------------------------

func _test_air_to_air() -> void:
	var target: Node3D = _new_target(Vector3(0, 8, 0))
	var t: Threat = _new_threat(AAM_SCENE)
	await process_frame
	t.set_process(false)
	t.activate(Vector3(30, 8, -150), Vector3.BACK, target)
	t.set_process(false)
	var max_turn: float = deg_to_rad(t.profile.turn_rate_degrees) * DT + 0.0001
	var turn_ok: bool = true
	var angle0: float = t.velocity.angle_to(target.global_position - t.global_position)
	for i: int in 30:
		var before: Vector3 = t.velocity
		t.step(DT)
		turn_ok = turn_ok and before.angle_to(t.velocity) <= max_turn
	var angle1: float = t.velocity.angle_to(target.global_position - t.global_position)
	_expect(angle1 < angle0, "poursuite : cap corrigé vers la cible (%.1f° -> %.1f°)" % [rad_to_deg(angle0), rad_to_deg(angle1)])
	_expect(turn_ok, "virage borné par turn_rate (trajectoire progressive)")
	_expect(t.speed > t.profile.initial_speed and t.speed <= t.profile.max_speed, "accélération bornée")
	var d0: float = t.global_position.distance_to(target.global_position)
	for i: int in 30:
		t.step(DT)
	_expect(t.global_position.distance_to(target.global_position) < d0, "le missile se rapproche")
	# Cible soudain derrière le missile : verrouillage perdu, vol droit.
	target.global_position = t.global_position - t.velocity.normalized() * 30.0
	t.step(DT)
	var v: Vector3 = t.velocity.normalized()
	for i: int in 20:
		t.step(DT)
	_expect(not t.has_lock and t.velocity.normalized().is_equal_approx(v), "perte de verrouillage -> vol droit")
	# Hors manager (aucune désactivation) : le désarmement seul empêche un 2e impact.
	t.activate(Vector3(0, 8, -50), Vector3.BACK, target)
	t.set_process(false)
	var first: float = t.consume_impact()
	_expect(first == t.profile.damage and t.consume_impact() == 0.0 and t.active,
		"consume_impact : dégâts une seule fois même si la menace reste active")
	t.queue_free()
	target.queue_free()
	await process_frame


func _test_surface_to_air() -> void:
	var target: Node3D = _new_target(Vector3(0, 10, -40))
	var t: SurfaceToAirMissile = _new_threat(SAM_SCENE)
	await process_frame
	t.activate(Vector3(0, 1.5, -200), Vector3.UP, target)
	t.set_process(false)
	var start: Vector3 = t.global_position
	await process_frame  # le lanceur est ajouté en différé à côté du missile
	t.activate(Vector3(0, 1.5, -200), Vector3.UP, target)
	t.set_process(false)
	var launcher: SamLauncher = t.launcher
	_expect(launcher.get_parent() == t.get_parent() and launcher.visible, "lanceur frère du missile, visible")
	_expect(t.phase == SurfaceToAirMissile.Phase.WARNING and launcher.global_position.y == 0.0,
		"sol-air : phase d'alerte, lanceur au sol")
	var blink_seen: Array[bool] = [false, false]
	for i: int in int((t.profile.arming_delay - 0.1) / DT):
		t.step(DT)
		blink_seen[0 if launcher.is_warning_visible() else 1] = true
	_expect(t.global_position.distance_to(start) < 0.01, "immobile sur le lanceur pendant l'alerte")
	_expect(blink_seen[0] and blink_seen[1], "voyant d'alerte clignotant")
	for i: int in 12:
		t.step(DT)
	_expect(t.phase == SurfaceToAirMissile.Phase.CLIMB, "lancement après arming_delay")
	var y0: float = t.global_position.y
	t.step(DT)
	_expect(t.global_position.y > y0 and is_equal_approx(t.velocity.normalized().y, 1.0), "trajectoire ascendante")
	for i: int in int((t.climb_duration + 0.05) / DT):
		t.step(DT)
	_expect(t.phase == SurfaceToAirMissile.Phase.PURSUIT, "poursuite après la montée")
	var d0: float = t.global_position.distance_to(target.global_position)
	for i: int in 60:
		t.step(DT)
	_expect(t.has_lock and t.global_position.distance_to(target.global_position) < d0, "sol-air poursuit le joueur")
	_expect(launcher.global_position.z == -200.0, "le lanceur reste fixe au sol")
	t.queue_free()
	await process_frame
	_expect(not is_instance_valid(launcher), "lanceur libéré avec son missile")
	target.queue_free()
	await process_frame


func _test_kamikaze() -> void:
	var target: Node3D = _new_target(Vector3(5, 8, 0))
	var t: Threat = _new_threat(DRONE_SCENE)
	await process_frame
	t.activate(Vector3(-5, 8, -150), Vector3.BACK, target)
	t.set_process(false)
	_expect(t.get_node_or_null("Visual/EngineEffect") != null, "drone : effet de propulsion présent")
	var d0: float = t.global_position.distance_to(target.global_position)
	var lateral: Array[float] = []
	for i: int in 120:
		t.step(DT)
		lateral.append(t.global_position.x)
	_expect(t.global_position.distance_to(target.global_position) < d0 - 20.0,
		"drone intercepte la cible (%.1f -> %.1f, lock=%s)" % [d0, t.global_position.distance_to(target.global_position), t.has_lock])
	_expect(t.speed <= t.profile.max_speed + 0.001, "vitesse du drone bornée")
	t.queue_free()
	target.queue_free()
	await process_frame


func _test_launcher_same_frame() -> void:
	# Régression : activation dans la frame d'instanciation, avant l'entrée du lanceur dans l'arbre.
	var target: Node3D = _new_target(Vector3(0, 10, -40))
	var t: SurfaceToAirMissile = _new_threat(SAM_SCENE)
	t.activate(Vector3(3, 1.5, -200), Vector3.UP, target)
	t.set_process(false)
	t.step(DT)
	await process_frame
	var l: SamLauncher = t.launcher
	_expect(l.is_inside_tree() and l.visible and l.global_position == Vector3(3, 0, -200),
		"activation immédiate : lanceur visible et placé une fois dans l'arbre")
	# Libération immédiate avant l'ajout différé : pas d'orphelin.
	var t2: SurfaceToAirMissile = _new_threat(SAM_SCENE)
	var l2: SamLauncher = t2.launcher
	t2.free()
	await process_frame
	_expect(not is_instance_valid(l2), "missile libéré avant l'ajout différé : lanceur libéré")
	t.queue_free()
	target.queue_free()
	await process_frame


func _test_launcher_retire() -> void:
	var target: Node3D = _new_target(Vector3(0, 10, -40))
	var t: SurfaceToAirMissile = _new_threat(SAM_SCENE)
	await process_frame
	t.activate(Vector3(0, 1.5, -200), Vector3.UP, target)
	t.set_process(false)
	var launcher: SamLauncher = t.launcher
	launcher.set_process(false)  # animation pilotée à la main
	t.deactivate()
	_expect(not t.visible and launcher.visible and launcher.retiring,
		"missile détruit -> lanceur toujours visible, retrait lancé")
	_expect(not launcher.is_warning_visible(), "voyant éteint au retrait")
	var prev_y: float = launcher.global_position.y
	var max_step: float = 0.0
	var steps: int = 0
	while launcher.visible and steps < 600:
		launcher._process(DT)
		max_step = maxf(max_step, prev_y - launcher.global_position.y)
		prev_y = launcher.global_position.y
		steps += 1
	var expected: int = int(ceil(launcher.retire_duration / DT))
	_expect(absi(steps - expected) <= 1, "retrait sur retire_duration (%d frames)" % steps)
	_expect(max_step < 0.2, "enfoncement progressif, sans saut (pas max %.3f m)" % max_step)
	_expect(not launcher.visible and not launcher.is_processing(), "lanceur masqué et inactif en fin de retrait")
	# Réutilisation par le pool : redéploiement propre, même en plein retrait.
	t.activate(Vector3(5, 1.5, -300), Vector3.UP, target)
	t.set_process(false)
	launcher.retire()
	launcher._process(DT * 10)
	t.activate(Vector3(8, 1.5, -320), Vector3.UP, target)
	_expect(launcher.visible and not launcher.retiring and launcher.scale == Vector3.ONE
		and launcher.global_position == Vector3(8, 0, -320), "redéploiement annule le retrait")
	t.queue_free()
	target.queue_free()
	await process_frame


## Temps de détection : délai entre l'apparition et l'arrivée sur le joueur,
## calculé à partir des données réelles (planning, profils, vitesse de l'avion).
const MIN_REACTION_TIME: float = 3.0


func _test_detection_time() -> void:
	var sched: ThreatSpawnSchedule = load(SCHEDULE)
	var fwd: float = (load("res://resources/aircraft/f16_flight_profile.tres") as AircraftFlightProfile).forward_speed
	var aam: ThreatProfile = load("res://resources/enemies/air_to_air_missile.tres")
	var drone: ThreatProfile = load("res://resources/enemies/kamikaze_drone.tres")
	var sam: ThreatProfile = load("res://resources/enemies/surface_to_air_missile.tres")
	var t_aam: float = Vector2(sched.air_to_air_offset.x, sched.air_to_air_offset.z).length() / (aam.max_speed + fwd)
	var t_drone: float = sched.kamikaze_distance / (drone.max_speed + fwd)
	var t_sam: float = sam.arming_delay + sched.surface_to_air_distance / (sam.max_speed + fwd)
	_expect(t_aam >= MIN_REACTION_TIME, "air-air : ≥ %.0f s avant impact (%.1f s)" % [MIN_REACTION_TIME, t_aam])
	_expect(t_drone >= MIN_REACTION_TIME, "drone : ≥ %.0f s avant impact (%.1f s)" % [MIN_REACTION_TIME, t_drone])
	_expect(t_sam >= MIN_REACTION_TIME, "sol-air : ≥ %.0f s avant impact (%.1f s)" % [MIN_REACTION_TIME, t_sam])
	for p: ThreatProfile in [aam, drone, sam]:
		_expect(p.tracking_range >= maxf(sched.kamikaze_distance, sched.surface_to_air_distance),
			"portée de poursuite ≥ distance d'apparition (%s)" % p.resource_path.get_file())


func _test_detection_marker() -> void:
	var target: Node3D = _new_target(Vector3(0, 8, 0))
	var all_ok: bool = true
	for path: String in [AAM_SCENE, SAM_SCENE, DRONE_SCENE]:
		var t: Threat = _new_threat(path)
		await process_frame
		t.activate(Vector3(0, 8, -250), Vector3.BACK, target)
		t.set_process(false)
		var marker: MeshInstance3D = t.get_node("DetectionMarker")
		var mat: StandardMaterial3D = marker.material_override
		all_ok = all_ok and mat.fixed_size and mat.disable_fog 			and mat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED
		_expect(t.is_marker_visible(), "%s : marqueur visible au loin" % path.get_file())
		t.global_position = Vector3(0, 8, -t.marker_hide_distance + 5.0)
		t.step(DT)
		_expect(not t.is_marker_visible(), "%s : marqueur masqué de près" % path.get_file())
		_expect(marker.get_parent() == t, "%s : marqueur hors du modèle (non agrandi)" % path.get_file())
		t.queue_free()
	_expect(all_ok, "marqueurs : taille écran fixe, billboard, hors brouillard")
	var colors: Dictionary = {}
	for path: String in [AAM_SCENE, SAM_SCENE, DRONE_SCENE]:
		var t: Threat = (load(path) as PackedScene).instantiate()
		colors[t.marker_color.to_html()] = true
		t.free()
	_expect(colors.size() == 3, "une couleur de marqueur par type de menace")
	target.queue_free()
	await process_frame


# --- Collisions réelles (moteur physique) -----------------------------------

func _test_collision_damage() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var m: ThreatManager = _new_manager(a)
	await _physics_frames(2)
	var h: AircraftHealth = a.get_node("Health")
	var hits: Array[int] = [0]
	h.damaged.connect(func(_x: float, _r: float, _s: Node) -> void: hits[0] += 1)
	var impacted: Array[Threat] = []
	m.threat_impacted.connect(func(t: Threat) -> void: impacted.append(t))
	var t: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(0, 0, -12), Vector3.BACK)
	for i: int in 90:
		await physics_frame
		if not impacted.is_empty():
			break
	_expect(impacted.has(t), "collision missile air-air ↔ avion détectée par la physique")
	_expect(hits[0] == 1 and is_equal_approx(h.resistance, h.profile.max_resistance - t.profile.damage),
		"dégâts du profil appliqués une fois (%.0f)" % h.resistance)
	_expect(not t.active and not t.visible, "menace détruite et rendue au pool après impact")

	var d: Threat = m.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -12), Vector3.BACK)
	impacted.clear()
	for i: int in 120:
		await physics_frame
		if not impacted.is_empty():
			break
	_expect(impacted.has(d) and hits[0] == 2, "collision drone ↔ avion détectée")

	# Menace qui passe à côté (hors hurtbox) : aucun dégât.
	var miss: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(6, 0, -12), Vector3.BACK)
	miss.has_lock = false
	await _physics_frames(40)
	_expect(hits[0] == 2, "menace passant à 6 m : aucun dégât")
	m.queue_free()
	a.queue_free()
	await process_frame


func _test_single_hit_and_destroyed() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var m: ThreatManager = _new_manager(a)
	await _physics_frames(2)
	var h: AircraftHealth = a.get_node("Health")
	var hits: Array[int] = [0]
	h.damaged.connect(func(_x: float, _r: float, _s: Node) -> void: hits[0] += 1)
	# Menace stationnaire dans la hurtbox (cas le plus défavorable).
	var t: Threat = m.spawn(ThreatManager.Type.KAMIKAZE, a.global_position, Vector3.BACK)
	t.set_process(false)
	await _physics_frames(20)
	_expect(hits[0] == 1, "menace immobile dans la hurtbox : un seul impact (%d)" % hits[0])
	_expect(t.consume_impact() == 0.0, "une menace désarmée ne peut plus infliger de dégâts")

	h.apply_damage(h.resistance)
	_expect(h.is_destroyed(), "avion détruit")
	await _physics_frames(2)
	var after: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position, Vector3.BACK)
	after.set_process(false)
	await _physics_frames(10)
	_expect(hits[0] == 2 and h.resistance == 0.0 and after.active, "aucune collision ni dégât après destruction")
	m.queue_free()
	a.queue_free()
	await process_frame


func _test_feedback() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	var h: AircraftHealth = a.get_node("Health")
	var fb: AircraftDamageFeedback = a.get_node("DamageFeedback")
	var visual: Node3D = a.get_node("Visual")
	h.apply_damage(5.0)
	_expect(fb.is_blinking() and not fb.is_smoking(), "impact -> clignotement, pas de fumée en NORMAL")
	for i: int in 30:
		fb._process(DT)
	_expect(not fb.is_blinking() and visual.visible, "fin du clignotement, modèle visible")
	h.apply_damage(h.resistance - 1.0)
	_expect(fb.is_smoking(), "DAMAGED -> fumée")
	h.apply_damage(5.0)
	_expect(not visual.visible and not fb.is_smoking(), "DESTROYED -> modèle masqué")
	h.reset()
	_expect(visual.visible and not fb.is_smoking(), "reset -> modèle visible, sans fumée")
	a.queue_free()
	await process_frame


# --- Intégration dans la scène de vol ---------------------------------------

# --- Vol libre : menaces relatives au cap ------------------------------------

## Coordonnées de `p` dans le repère horizontal du cap de `target` (Z- = devant).
func _local_to_heading(target: Node3D, p: Vector3) -> Vector3:
	var f: Vector3 = -target.global_basis.z
	f.y = 0.0
	var hb := Basis.looking_at(f.normalized(), Vector3.UP)
	return hb.inverse() * (p - target.global_position)


func _test_spawn_relative_to_heading() -> void:
	var target: Node3D = _new_target(Vector3(200, 60, -300))
	var m: ThreatManager = _new_manager(target)
	await physics_frame
	var sched: ThreatSpawnSchedule = m.schedule
	for deg: float in [0.0, 90.0, 180.0, -135.0]:
		target.rotation = Vector3(deg_to_rad(15.0), deg_to_rad(deg), deg_to_rad(-30.0))  # assiette + roulis ignorés
		m.clear_all()
		var aam: Threat = m.spawn_default(ThreatManager.Type.AIR_TO_AIR)
		var sam: Threat = m.spawn_default(ThreatManager.Type.SURFACE_TO_AIR)
		var drone: Threat = m.spawn_default(ThreatManager.Type.KAMIKAZE)
		var la: Vector3 = _local_to_heading(target, aam.global_position)
		var ls: Vector3 = _local_to_heading(target, sam.global_position)
		var ld: Vector3 = _local_to_heading(target, drone.global_position)
		_expect(is_equal_approx(la.z, sched.air_to_air_offset.z) and is_equal_approx(absf(la.x), absf(sched.air_to_air_offset.x)),
			"cap %d° : air-air devant, sur un flanc, dans le repère du joueur" % deg)
		_expect(is_equal_approx(ls.z, -sched.surface_to_air_distance) and absf(ls.x) <= sched.surface_to_air_spread + 0.01
			and sam.global_position.y < 3.0, "cap %d° : sol-air au sol devant le joueur" % deg)
		_expect(is_equal_approx(ld.z, -sched.kamikaze_distance), "cap %d° : drone devant le joueur" % deg)
		# Contrôle indépendant du repère : cap explicite (avant = (-sin, 0, -cos)).
		var fwd_h := Vector3(-sin(deg_to_rad(deg)), 0.0, -cos(deg_to_rad(deg)))
		var tp: Vector3 = target.global_position
		_expect((aam.global_position - tp).dot(fwd_h) > 200.0 and (sam.global_position - tp).dot(fwd_h) > 200.0
			and (drone.global_position - tp).dot(fwd_h) > 200.0, "cap %d° : les 3 menaces devant selon le cap explicite" % deg)
		_expect(aam.velocity.normalized().dot((target.global_position - aam.global_position).normalized()) > 0.99
			and drone.velocity.normalized().dot((target.global_position - drone.global_position).normalized()) > 0.99,
			"cap %d° : menaces lancées vers le joueur" % deg)
	m.queue_free()
	target.queue_free()
	await process_frame


## Missile qui poursuit l'avion par l'arrière ; l'avion fait un demi-tour complet.
func _test_pursuit_after_u_turn() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	a.reset_orientation(Vector3(0, 100, 0), 0.0)
	var t: Threat = _new_threat(AAM_SCENE)
	await process_frame
	t.activate(Vector3(0, 100, 120), Vector3.FORWARD, a)
	t.set_process(false)
	# Hors manager, l'expiration n'émet que le signal (pas de désactivation).
	var expired: Array[bool] = [false]
	t.expired.connect(func(_t: Threat) -> void: expired[0] = true)
	var d0: float = t.global_position.distance_to(a.global_position)
	var turned: float = 0.0
	var alive: bool = true
	var locked: bool = true
	a.input_vector = Vector2(-1, 0)
	var min_d: float = d0
	for i: int in int(6.0 / DT):
		var h0: float = a.heading
		a.step(DT)
		turned += wrapf(a.heading - h0, -PI, PI)
		if turned >= PI:
			a.input_vector = Vector2.ZERO
		t.step(DT)
		if turned < PI:
			alive = alive and not expired[0]
			locked = locked and t.has_lock
		min_d = minf(min_d, t.global_position.distance_to(a.global_position))
	_expect(turned >= PI, "l'avion a effectué un demi-tour (%.0f°)" % rad_to_deg(turned))
	_expect(alive and locked, "verrouillage conservé, missile jamais retiré pendant le demi-tour (nettoyage hors axe Z)")
	_expect(min_d < 15.0, "le missile poursuit et rattrape l'avion après le demi-tour (min %.1f m)" % min_d)
	t.queue_free()
	a.queue_free()
	await process_frame


func _test_cleanup_real_distance() -> void:
	var target: Node3D = _new_target(Vector3(0, 50, 0))
	target.rotation.y = PI  # le joueur vole vers +Z : l'ancien critère « z > cible + 40 » serait faux
	var t: Threat = _new_threat(DRONE_SCENE)
	await process_frame
	var expired: Array[bool] = [false]
	t.expired.connect(func(_t: Threat) -> void: expired[0] = true)
	# Devant le joueur, en approche, à z > cible, SANS verrouillage : conservée
	# (l'ancien critère « z > cible + 40 » la retirerait).
	t.activate(Vector3(0, 50, 200), Vector3.FORWARD, target)
	t.set_process(false)
	t.has_lock = false
	for i: int in 10:
		t.step(DT)
	_expect(not expired[0], "menace en approche devant le joueur (z monde > cible) conservée")
	# Sans verrouillage et s'éloignant au-delà de 40 m : retirée.
	t.activate(Vector3(0, 50, -60), Vector3.FORWARD, target)
	t.set_process(false)
	t.has_lock = false
	t.step(DT)
	_expect(expired[0], "menace sans verrouillage qui s'éloigne : retirée")
	# Sans verrouillage mais en approche : conservée.
	expired[0] = false
	t.activate(Vector3(0, 50, -60), Vector3.BACK, target)
	t.set_process(false)
	t.has_lock = false
	t.step(DT)
	_expect(not expired[0], "menace sans verrouillage en approche : conservée")
	# Trop loin dans n'importe quelle direction : retirée.
	t.activate(Vector3(Threat.DESPAWN_DISTANCE + 10.0, 50, 0), Vector3.LEFT, target)
	t.set_process(false)
	t.step(DT)
	_expect(expired[0], "menace au-delà de %.0f m : retirée" % Threat.DESPAWN_DISTANCE)
	t.queue_free()
	target.queue_free()
	await process_frame


## Distance minimale d'un missile sol-air déjà en poursuite (200 m de haut, vitesse max)
## contre un avion qui le croise à 40 m/s.
func _sam_min_distance(lead: float, start_x: float) -> float:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	a.reset_orientation(Vector3(start_x, 60, -250), -PI * 0.5)  # vole vers +X
	var t: SurfaceToAirMissile = _new_threat(SAM_SCENE)
	await process_frame
	t.profile = t.profile.duplicate()
	t.profile.lead_factor = lead
	var start := Vector3(0, 60, 0)
	t.activate(start, a.global_position - start, a)
	t.set_process(false)
	t.phase = SurfaceToAirMissile.Phase.PURSUIT
	t.speed = t.profile.max_speed
	t.heading = (a.global_position - start).normalized()
	var min_d: float = INF
	for i: int in int(8.0 / DT):
		a.step(DT)
		t.step(DT)
		min_d = minf(min_d, t.global_position.distance_to(a.global_position))
	t.queue_free()
	a.queue_free()
	await process_frame
	return min_d


func _test_surface_to_air_lead() -> void:
	var sam: ThreatProfile = load("res://resources/enemies/surface_to_air_missile.tres")
	var aam: ThreatProfile = load("res://resources/enemies/air_to_air_missile.tres")
	var drone: ThreatProfile = load("res://resources/enemies/kamikaze_drone.tres")
	_expect(sam.lead_factor == 1.0 and aam.lead_factor == 1.0 and drone.lead_factor == 0.0,
		"anticipation : missiles sol-air et air-air (1,0), drone en poursuite pure")
	# Temps d'interception : cible fixe = distance / vitesse ; cible plus rapide qui fuit = 0.
	_expect(is_equal_approx(Threat.intercept_time(Vector3(0, 0, -100), Vector3.ZERO, 50.0), 2.0)
		and Threat.intercept_time(Vector3(0, 0, -100), Vector3(0, 0, -64), 50.0) == 0.0
		and Threat.intercept_time(Vector3(0, 0, -1000), Vector3(40, 0, 0), 50.0) == Threat.MAX_LEAD_TIME,
		"temps d'interception : exact, nul sans solution, borné")
	for sx: float in [-100.0, -200.0, -300.0]:
		var pure: float = await _sam_min_distance(0.0, sx)
		var lead: float = await _sam_min_distance(sam.lead_factor, sx)
		_expect(lead < 2.0 and lead < pure,
			"sol-air anticipé intercepte un avion qui croise depuis x=%d (%.1f m contre %.1f m en poursuite pure)" % [sx, lead, pure])


func _test_flight_scene() -> void:
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 5:
		await process_frame
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var h: AircraftHealth = a.get_node("Health")
	var ex: ExplosionPool = scene.get_node("Explosions")
	var gauge: ProgressBar = scene.get_node("TestHud/ResistanceGauge")
	_expect(tm.target == a, "ThreatManager cible l'avion du joueur")
	tm._process(tm.schedule.initial_delay + 0.01)
	_expect(tm.active_count() >= 1, "menaces apparues dans la scène")
	h.apply_damage(30.0)
	_expect(is_equal_approx(gauge.value, h.resistance), "jauge de résistance synchronisée")
	h.apply_damage(1000.0)
	_expect(not a.is_processing() and not tm.auto_spawn and ex.active_count() >= 1,
		"destruction -> avion figé, apparitions stoppées, explosion")
	scene.call("respawn_for_test")
	_expect(a.is_processing() and tm.auto_spawn and tm.active_count() == 0
		and h.state == AircraftHealth.State.NORMAL, "réapparition de test")
	var p0: Vector3 = a.position
	var f0: Vector3 = a.forward()
	for i: int in 10:
		await process_frame
	_expect((a.position - p0).dot(f0) > 0.0, "pilotage toujours actif après réapparition")
	scene.queue_free()
	await process_frame
