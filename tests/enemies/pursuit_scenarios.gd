extends SceneTree
## Scénarios de poursuite déterministes contre un avion qui avance (diagnostic du
## 2026-11-27 : en poursuite pure, le missile air-air ratait un avion en ligne droite).
## Profils, planning d'apparition, PlayerAircraft, esquive et leurres RÉELS ; apparition
## calculée comme `ThreatManager.spawn_default` (côté air-air fixé au lieu du tirage).
## Impact : recouvrement géométrique rayon d'impact / boîte de la hurtbox, ignoré pendant
## la fenêtre de protection de l'esquive (comme AircraftHealth).
## Trace détaillée : res://build/diagnostics/pursuit_trace.txt (dossier ignoré par Git).
## Lancement : Godot --headless --path . --script res://tests/enemies/pursuit_scenarios.gd
## Diagnostic : `-- --probe` balaie les déclenchements (esquive, virage tardif, leurre).

const AIRCRAFT_SCENE := "res://scenes/aircraft/player_aircraft.tscn"
const AAM_SCENE := "res://scenes/enemies/air_to_air_missile.tscn"
const SAM_SCENE := "res://scenes/enemies/surface_to_air_missile.tscn"
const DRONE_SCENE := "res://scenes/enemies/kamikaze_drone.tscn"
const SCHEDULE := "res://resources/gameplay/threat_test_schedule.tres"
const FLIGHT_SCENE := "res://scenes/gameplay/flight_test.tscn"
const TRACE_PATH := "res://build/diagnostics/pursuit_trace.txt"
const DT: float = 1.0 / 60.0
const TRACE_INTERVAL: float = 0.25
## Distance de déclenchement de l'esquive tardive (≈ 0,35 s avant impact à 85 m/s).
const LATE_DODGE_DISTANCE: float = 30.0
## Distance de déclenchement du virage serré tardif.
const LATE_TURN_DISTANCE: float = 60.0
## Distance de déclenchement du virage serré anticipé.
const EARLY_TURN_DISTANCE: float = 100.0
## Angle de poursuite maximal toléré (cap / ligne de visée) sans manœuvre : avec
## l'anticipation, le cap vise le point d'interception, pas l'avion ; l'angle vaut
## l'angle d'anticipation (≈ 20° en montée). Marge exigée : la moitié du cône (60°).
const STABLE_PURSUIT_ANGLE: float = 30.0
## Distance de largage du leurre.
const FLARE_DISTANCE: float = 120.0

var _checks: int = 0
var _failures: int = 0
var _trace: FileAccess
var _schedule: ThreatSpawnSchedule


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/diagnostics"))
	_trace = FileAccess.open(TRACE_PATH, FileAccess.WRITE)
	_schedule = load(SCHEDULE)
	if OS.get_cmdline_user_args().has("--probe"):
		await _probe()
	else:
		await _test_scenarios()
		await _test_no_accumulation()
	_trace.close()
	print("Trace : ", ProjectSettings.globalize_path(TRACE_PATH))
	print("PURSUIT: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _log(line: String) -> void:
	_trace.store_line(line)


func _summary(name: String, r: Dictionary) -> void:
	print("  %-22s %-11s fin=%-30s t=%5.2fs min=%6.2fm verrou_perdu=%s" % [
		name, r.kind, r.end, r.t, r.min_dist, r.lock_loss])


# --- Critères ------------------------------------------------------------------

func _test_scenarios() -> void:
	var sides: Array[String] = ["AAM_droite", "AAM_gauche"]
	var all: Array[Dictionary] = []

	# A, B, C : un avion qui ne manœuvre pas est touché.
	for sc: Dictionary in [{"name": "A_ligne_droite"}, {"name": "B_montee", "pitch": 20.0},
			{"name": "C_descente", "pitch": -20.0, "y": 300.0}]:
		for kind: String in sides:
			var cfg: Dictionary = sc.duplicate()
			cfg.kind = kind
			var r: Dictionary = await _simulate(cfg)
			all.append(r)
			_summary(sc.name, r)
			_expect(r.end == "impact" and r.lock_loss == "non",
				"%s, %s : impact sans perte de verrouillage (t=%.2f s)" % [sc.name, kind, r.t])
			_expect(r.visible_at_spawn and r.pursuit_angle_max_before_end < STABLE_PURSUIT_ANGLE,
				"%s, %s : visible à l'apparition, poursuite stable (angle max %.1f°)" % [sc.name, kind, r.pursuit_angle_max_before_end])

	# D : virage à 90° — l'issue dépend du côté d'arrivée du missile.
	var d_evaded: int = 0
	for kind: String in sides:
		var r: Dictionary = await _simulate({"name": "D_virage_90", "kind": kind, "turn_at": 1.5, "turn_goal": 90.0})
		all.append(r)
		_summary("D_virage_90", r)
		_expect(r.end == "impact" or r.min_dist > 5.0,
			"D, %s : issue nette (impact ou passage à plus de 5 m : %s, min %.1f m)" % [kind, r.end, r.min_dist])
		if r.end != "impact":
			d_evaded += 1
	_expect(d_evaded >= 1, "D : un virage à 90° permet d'éviter au moins une des deux approches (%d/2)" % d_evaded)

	# E : demi-tour — le missile est semé (45 m/s contre 40 m/s, durée de vie 8 s).
	for kind: String in sides:
		var r: Dictionary = await _simulate({"name": "E_demi_tour", "kind": kind, "turn_at": 1.5, "turn_goal": 180.0})
		all.append(r)
		_summary("E_demi_tour", r)
		_expect(r.end != "impact" and r.min_dist > 10.0,
			"E, %s : demi-tour, missile semé (%s, min %.1f m)" % [kind, r.end, r.min_dist])

	# F : esquive tardive (déclenchée à 30 m, ≈ 0,35 s avant impact).
	for kind: String in sides:
		var r: Dictionary = await _simulate({"name": "F_esquive_tardive", "kind": kind, "dodge_at": LATE_DODGE_DISTANCE})
		all.append(r)
		_summary("F_esquive_tardive", r)
		_expect(r.dodged and r.end != "impact",
			"F, %s : esquive à %.0f m, impact évité (min %.2f m)" % [kind, LATE_DODGE_DISTANCE, r.min_dist])

	# G : leurre à 120 m — détournement effectif, joueur épargné.
	for kind: String in sides:
		var r: Dictionary = await _simulate({"name": "G_leurre_120m", "kind": kind, "flare_at": FLARE_DISTANCE})
		all.append(r)
		_summary("G_leurre_120m", r)
		_expect(r.decoyed and r.end != "impact",
			"G, %s : leurre à %.0f m, missile détourné, aucun impact (%s)" % [kind, FLARE_DISTANCE, r.end])

	# H : virage serré tardif. Trop tard (60 m, ≈ 0,7 s avant impact) : le missile suit, impact.
	# Plus tôt (100 m) : depuis l'équilibrage Phase 7 (cône air-air 60° -> 110°, virage 40 -> 70°/s),
	# un virage serré SEUL ne sème plus le missile : il faut un leurre, l'esquive ou le demi-tour.
	# (Avant : le cône était dépassé et le virage permanent évitait toutes les menaces.)
	for kind: String in sides:
		var r: Dictionary = await _simulate({"name": "H_virage_tardif", "kind": kind, "turn_at_dist": LATE_TURN_DISTANCE})
		all.append(r)
		_summary("H_virage_60m", r)
		_expect(r.end == "impact",
			"H, %s : virage serré à %.0f m, trop tard, impact (%s)" % [kind, LATE_TURN_DISTANCE, r.end])
		var r2: Dictionary = await _simulate({"name": "H_virage_anticipe", "kind": kind, "turn_at_dist": EARLY_TURN_DISTANCE})
		all.append(r2)
		_summary("H_virage_100m", r2)
		# Équilibrage Phase 7 (cône air-air 60° -> 110°, virage 40 -> 70°/s) : un virage serré
		# SEUL ne sème plus le missile (avant : le virage permanent évitait toutes les menaces).
		# Les parades restent le leurre (G), l'esquive (F) et le demi-tour (E).
		_expect(r2.end == "impact",
			"H, %s : virage serré seul à %.0f m, le missile garde son verrouillage, impact (%s, min %.1f m)" % [kind, EARLY_TURN_DISTANCE, r2.end, r2.min_dist])

	# Rotation progressive sur TOUTES les trajectoires.
	var turn_ok: bool = true
	var worst: float = 0.0
	for r: Dictionary in all:
		turn_ok = turn_ok and r.max_turn_ok
		worst = maxf(worst, r.max_turn_deg_per_s)
	_expect(turn_ok, "rotation progressive : jamais plus de 40 °/s (max mesuré %.1f °/s)" % worst)

	# Nettoyage après raté : visible jusqu'à 40 m réels, puis retiré ; durée de vie de sécurité.
	var misses: int = 0
	var cleanup_ok: bool = true
	for r: Dictionary in all:
		if r.end == "expiré (sans verrou, s'éloigne)":
			misses += 1
			cleanup_ok = cleanup_ok and r.expire_dist >= Threat.BEHIND_CLEANUP_DISTANCE \
				and r.expire_dist < Threat.BEHIND_CLEANUP_DISTANCE + 2.0 and not r.expired_too_early
		elif r.end.begins_with("expiré"):
			cleanup_ok = cleanup_ok and not r.expired_too_early
	_expect(misses >= 1 and cleanup_ok,
		"après un raté : menace conservée sous 40 m réels, retirée juste après (%d ratés vérifiés)" % misses)
	var life_ok: bool = true
	for r: Dictionary in all:
		life_ok = life_ok and r.t <= r.lifetime + DT * 2.0
	_expect(life_ok, "durée de vie de sécurité : aucune menace au-delà de sa durée de vie")


## Scène de test complète, apparitions automatiques pendant 90 s de jeu, avion en
## virage continu : nombre de menaces actives borné, aucune instanciation hors pool.
func _test_no_accumulation() -> void:
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 3:
		await process_frame
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var h: AircraftHealth = a.get_node("Health")
	h.profile = h.profile.duplicate()
	h.profile.max_resistance = 1.0e9  # jamais détruit : apparitions continues
	h.reset()
	var children: int = tm.get_child_count()
	var max_active: int = 0
	var frames: int = int(90.0 / DT)
	for i: int in frames:
		a.input_vector = Vector2(0.4, 0.0)
		tm._process(DT)
		a.step(DT)
		for t: Threat in tm.active_threats():
			t.step(DT)
		max_active = maxi(max_active, tm.active_count())
	_expect(max_active <= tm.schedule.max_active and max_active >= 3,
		"90 s d'apparitions : au plus %d menaces actives (max %d)" % [tm.schedule.max_active, max_active])
	_expect(tm.get_child_count() == children, "aucune instanciation hors pool (%d nœuds)" % tm.get_child_count())
	scene.queue_free()
	await process_frame


func _probe() -> void:
	for kind: String in ["AAM_droite", "AAM_gauche"]:
		for d: float in [15.0, 20.0, 25.0, 30.0, 40.0, 50.0]:
			_summary("esquive@%dm" % d, await _simulate({"name": "probe", "kind": kind, "dodge_at": d}))
		for d: float in [30.0, 45.0, 60.0, 80.0, 100.0]:
			_summary("virage@%dm" % d, await _simulate({"name": "probe", "kind": kind, "turn_at_dist": d}))
		for d: float in [80.0, 120.0, 160.0]:
			_summary("leurre@%dm" % d, await _simulate({"name": "probe", "kind": kind, "flare_at": d}))


# --- Simulation ----------------------------------------------------------------

## Recouvrement sphère (rayon r, centre c) / boîte de la hurtbox de l'avion.
func _hits(a: PlayerAircraft, box: Vector3, c: Vector3, r: float) -> bool:
	var local: Vector3 = a.global_transform.affine_inverse() * c
	var h: Vector3 = box * 0.5
	var q := Vector3(clampf(local.x, -h.x, h.x), clampf(local.y, -h.y, h.y), clampf(local.z, -h.z, h.z))
	return local.distance_to(q) <= r


func _simulate(cfg: Dictionary) -> Dictionary:
	var scenario: String = cfg.name
	var kind: String = cfg.kind
	var a: PlayerAircraft = (load(AIRCRAFT_SCENE) as PackedScene).instantiate()
	root.add_child(a)
	a.set_process(false)
	var fc: FlareController = a.get_node("Flares")
	fc.set_process(false)
	var box: Vector3 = ((a.get_node("Hurtbox/CollisionShape3D") as CollisionShape3D).shape as BoxShape3D).size
	a.reset_orientation(Vector3(0, cfg.get("y", 100.0), 0), 0.0)
	var forced_pitch: float = deg_to_rad(cfg.pitch) if cfg.has("pitch") else NAN
	if not is_nan(forced_pitch):
		a.pitch = forced_pitch
		a.step(0.0)
	var cam := ChaseCamera.new()
	root.add_child(cam)
	cam.set_process(false)
	cam.set_target(a)

	var scene_path: String = AAM_SCENE if kind.begins_with("AAM") else (SAM_SCENE if kind == "SAM" else DRONE_SCENE)
	var t: Threat = (load(scene_path) as PackedScene).instantiate()
	root.add_child(t)
	await process_frame
	t.set_process(false)
	var p: Vector3 = a.global_position
	var f: Vector3 = -a.global_basis.z
	f.y = 0.0
	var hb := Basis.looking_at(f.normalized(), Vector3.UP)
	var o: Vector3 = _schedule.air_to_air_offset
	var side: float = 1.0 if kind == "AAM_droite" else -1.0
	var start: Vector3 = p + hb * Vector3(o.x * side, o.y, o.z)
	t.activate(start, p - start, a)
	t.set_process(false)
	var visible_at_spawn: bool = cam.is_position_in_frustum(t.global_position)
	var expired: Array[bool] = [false]
	t.expired.connect(func(_x: Threat) -> void: expired[0] = true)

	_log("=== %s / %s ===" % [scenario, kind])
	_log("joueur0=%s cap=0 vitesse=%.1f | menace0=%s v0=%.1f vmax=%.1f virage=%.0f°/s cône=%.0f° portée=%.0f vie=%.1fs anticipation=%.1f" % [
		a.global_position, a.speed, start, t.speed, t.profile.max_speed, t.profile.turn_rate_degrees,
		t.profile.lock_cone_degrees, t.profile.tracking_range, t.profile.lifetime, t.profile.lead_factor])
	_log("  t(s)   dist(m)  v_menace  v_joueur  angle_poursuite(°)  verrou  cible")

	var elapsed: float = 0.0
	var next_trace: float = 0.0
	var turned: float = 0.0
	var turn_goal: float = deg_to_rad(cfg.get("turn_goal", 0.0))
	var late_turn: bool = false
	var dodged: bool = false
	var flare: Flare = null
	var decoyed: bool = false
	var end: String = "fin de simulation"
	var lock_loss: String = "non"
	var lost_lock: bool = false
	var min_dist: float = INF
	var max_turn_ok: bool = true
	var max_turn_deg: float = 0.0
	var max_turn: float = deg_to_rad(t.profile.turn_rate_degrees) * DT + 0.0001
	var angle_max: float = 0.0
	var expired_too_early: bool = false
	while elapsed < t.profile.lifetime + 0.5:
		var d0: float = t.global_position.distance_to(a.global_position)
		# Entrées du joueur.
		a.input_vector = Vector2.ZERO
		if turn_goal > 0.0 and elapsed >= cfg.get("turn_at", 0.0) and turned < turn_goal:
			a.input_vector = Vector2(1, 0)
		if cfg.has("turn_at_dist") and (late_turn or d0 <= cfg.turn_at_dist):
			late_turn = true
			a.input_vector = Vector2(1, 0)
		if cfg.has("dodge_at") and not dodged and d0 <= cfg.dodge_at:
			dodged = a.dodge.try_dodge(Vector2.ZERO, 0.0)
		if cfg.has("flare_at") and flare == null and d0 <= cfg.flare_at:
			flare = fc.deploy()
			decoyed = t.try_decoy(flare)
		var h0: float = a.heading
		a.step(DT)
		turned += absf(wrapf(a.heading - h0, -PI, PI))
		if not is_nan(forced_pitch):
			a.pitch = forced_pitch
			a.step(0.0)
		if flare != null and flare.active:
			flare.step(DT)
		var had_lock: bool = t.has_lock
		var to_t: Vector3 = t.target.global_position - t.global_position if is_instance_valid(t.target) else Vector3.FORWARD
		var pursuit_angle: float = rad_to_deg(t.heading.angle_to(to_t))
		var h_before: Vector3 = t.heading
		t.step(DT)
		elapsed += DT
		var turn_step: float = h_before.angle_to(t.heading)
		max_turn_deg = maxf(max_turn_deg, rad_to_deg(turn_step) / DT)
		if turn_step > max_turn:
			max_turn_ok = false
		var d: float = t.global_position.distance_to(a.global_position)
		min_dist = minf(min_dist, d)
		if not lost_lock and not late_turn and not dodged and flare == null:
			angle_max = maxf(angle_max, pursuit_angle if d > 15.0 else 0.0)
		if had_lock and not t.has_lock:
			lost_lock = true
			var reason: String = "portée (%.0f m)" % to_t.length() if to_t.length() > t.profile.tracking_range \
				else "cône (angle %.1f° > %.0f°)" % [pursuit_angle, t.profile.lock_cone_degrees]
			lock_loss = "%s à t=%.2fs, dist=%.1fm" % [reason, elapsed, to_t.length()]
			_log("  >> verrouillage perdu : " + lock_loss)
		if elapsed >= next_trace:
			_log("  %5.2f  %7.1f  %7.1f  %7.1f  %10.1f  %s  %s" % [elapsed, d, t.velocity.length(), a.velocity.length(),
				pursuit_angle, t.has_lock, "leurre" if t.target is Flare else "joueur"])
			next_trace += TRACE_INTERVAL
		if _hits(a, box, t.global_position, t.profile.hit_radius) and not a.dodge.is_invulnerable():
			end = "impact"
			break
		if expired[0]:
			if t.detonated_on_decoy:
				end = "explosé sur le leurre"
			else:
				end = _expiry_reason(t, a)
				# Retrait « s'éloigne » avant 40 m réels = visibilité écourtée.
				expired_too_early = end == "expiré (sans verrou, s'éloigne)" and d < Threat.BEHIND_CLEANUP_DISTANCE
			break
	var expire_dist: float = t.global_position.distance_to(a.global_position)
	_log("  FIN : %s à t=%.2fs, distance min %.2f m, distance finale %.1f m" % [end, elapsed, min_dist, expire_dist])
	var r := {"kind": kind, "end": end, "t": elapsed, "min_dist": min_dist, "lock_loss": lock_loss,
		"visible_at_spawn": visible_at_spawn, "max_turn_ok": max_turn_ok, "max_turn_deg_per_s": max_turn_deg,
		"pursuit_angle_max_before_end": angle_max, "dodged": dodged, "decoyed": decoyed,
		"expire_dist": expire_dist, "expired_too_early": expired_too_early, "lifetime": t.profile.lifetime}
	t.queue_free()
	a.queue_free()
	cam.queue_free()
	await process_frame
	return r


func _expiry_reason(t: Threat, a: PlayerAircraft) -> String:
	var d: float = t.global_position.distance_to(a.global_position)
	if t.age >= t.profile.lifetime:
		return "expiré (durée de vie)"
	if d > Threat.DESPAWN_DISTANCE:
		return "expiré (> 700 m)"
	if not t.has_lock:
		return "expiré (sans verrou, s'éloigne)"
	return "expiré (autre)"
