extends SceneTree
## Tests headless Phase 4 (boost, leurres, esquive, interactions, HUD).
##   Godot --headless --path . --script res://tests/gameplay/survival_tests.gd
## Code de sortie 0 = succès, 1 = au moins un échec.
## Les collisions sont vérifiées avec le vrai moteur physique (await physics_frame).

const AIRCRAFT_SCENE: String = "res://scenes/aircraft/player_aircraft.tscn"
const FLIGHT_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const AAM_SCENE: String = "res://scenes/enemies/air_to_air_missile.tscn"
const SAM_SCENE: String = "res://scenes/enemies/surface_to_air_missile.tscn"
const DRONE_SCENE: String = "res://scenes/enemies/kamikaze_drone.tscn"
const SCHEDULE: String = "res://resources/gameplay/threat_test_schedule.tres"
const DT: float = 1.0 / 60.0
const EPS: float = 0.05

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_profiles()
	await _test_boost_activation()
	await _test_boost_energy()
	await _test_boost_refusal()
	await _test_boost_speed()
	await _test_boost_not_invulnerable()
	await _test_flare_stock()
	await _test_flare_recharge()
	await _test_flare_diverts_compatible()
	await _test_flare_ignores_incompatible()
	await _test_flare_single_use()
	await _test_flare_conditions()
	await _test_flare_expiry_resumes_pursuit()
	await _test_flare_detonation_and_manager()
	await _test_flare_saves_player_physics()
	await _test_dodge_timing()
	await _test_dodge_direction_and_control()
	await _test_dodge_bounds()
	await _test_dodge_protection_window()
	await _test_dodge_protection_physics()
	await _test_interactions()
	await _test_flight_scene_integration()
	print("SURVIVAL: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _near(a: float, b: float, eps: float = EPS) -> bool:
	return absf(a - b) <= eps


func _physics_frames(n: int) -> void:
	for i: int in n:
		await physics_frame


func _new_aircraft() -> PlayerAircraft:
	var a: PlayerAircraft = (load(AIRCRAFT_SCENE) as PackedScene).instantiate()
	root.add_child(a)
	# APRÈS add_child : un set_process(false) fait avant l'entrée dans l'arbre est
	# annulé au _ready (l'avion avançait un nombre variable de frames : test instable).
	a.set_process(false)
	(a.get_node("Flares") as FlareController).set_process(false)
	return a


func _steps(a: PlayerAircraft, seconds: float) -> void:
	for i: int in int(round(seconds / DT)):
		a.step(DT)


func _new_threat(path: String) -> Threat:
	var t: Threat = (load(path) as PackedScene).instantiate()
	t.set_process(false)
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


## Leurre de test autonome, lancé à `pos` (immobile, sans gravité).
func _new_flare(pos: Vector3, serial: int) -> Flare:
	var f := Flare.new()
	root.add_child(f)
	var p := FlareProfile.new()
	p.gravity = 0.0
	f.launch(pos, Vector3.ZERO, serial, p)
	f.set_process(false)
	return f


# --- Profils -----------------------------------------------------------------

func _test_profiles() -> void:
	var b: BoostProfile = load("res://resources/aircraft/f16_boost.tres")
	_expect(b.forward_multiplier == 1.6 and b.move_multiplier == 1.25 and b.max_energy == 100.0
		and b.drain_rate == 35.0 and b.regen_rate == 20.0 and b.regen_delay == 0.5
		and b.min_activation_energy == 15.0, "profil boost = valeurs validées")
	var f: FlareProfile = load("res://resources/aircraft/f16_flares.tres")
	_expect(f.max_stock == 3 and f.recharge_interval == 6.0, "profil leurres = valeurs validées")
	var d: DodgeProfile = load("res://resources/aircraft/f16_dodge.tres")
	_expect(d.duration == 0.45 and d.invulnerability_duration == 0.2 and d.cooldown == 3.0,
		"profil esquive = valeurs validées")
	var aam: ThreatProfile = load("res://resources/enemies/air_to_air_missile.tres")
	var sam: ThreatProfile = load("res://resources/enemies/surface_to_air_missile.tres")
	var drone: ThreatProfile = load("res://resources/enemies/kamikaze_drone.tres")
	_expect(aam.heat_seeking and sam.heat_seeking and not drone.heat_seeking,
		"air-air et sol-air sensibles aux leurres, drone insensible")


# --- Boost -------------------------------------------------------------------

func _test_boost_activation() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var b: BoostController = a.boost
	var events: Array[String] = []
	b.started.connect(func() -> void: events.append("start"))
	b.stopped.connect(func() -> void: events.append("stop"))
	_expect(not b.active and _near(b.energy, 100.0), "boost inactif et jauge pleine au départ")
	_expect(b.press() and b.active and a.is_boosting(), "pression : boost actif")
	_expect(b.press() and events.count("start") == 1, "pression répétée : pas de double démarrage")
	b.release()
	_expect(not b.active and events == ["start", "stop"], "relâchement : boost arrêté (signaux)")
	a.queue_free()
	await process_frame


func _test_boost_energy() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var b: BoostController = a.boost
	b.press()
	_steps(a, 1.0)
	_expect(_near(b.energy, 65.0, 0.1), "consommation 35/s : 100 -> 65 en 1 s (%.2f)" % b.energy)
	b.release()
	_steps(a, 0.5)
	_expect(_near(b.energy, 65.0, 0.1), "aucune régénération pendant le délai de 0,5 s (%.2f)" % b.energy)
	_steps(a, 1.0)
	_expect(_near(b.energy, 85.0, 0.4), "régénération 20/s après le délai (%.2f)" % b.energy)
	_steps(a, 5.0)
	_expect(b.energy == 100.0, "régénération plafonnée à l'énergie max")
	# Épuisement : arrêt automatique à 0, jamais négatif.
	b.press()
	var stopped: Array[int] = [0]
	b.stopped.connect(func() -> void: stopped[0] += 1)
	var t: float = 0.0
	while b.active and t < 10.0:
		a.step(DT)
		t += DT
		_checks += 0
	_expect(not b.active and b.energy == 0.0 and stopped[0] == 1,
		"énergie à 0 : arrêt automatique, jauge non négative")
	_expect(_near(t, 100.0 / 35.0, 2.0 * DT), "durée du boost plein = 100/35 s (%.3f)" % t)
	# Bouton toujours tenu : pas de redémarrage automatique quand la jauge remonte.
	_steps(a, 2.0)
	_expect(not b.active and b.energy > 15.0, "pas de redémarrage sans nouvelle pression")
	a.queue_free()
	await process_frame


func _test_boost_refusal() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var b: BoostController = a.boost
	var refused: Array[int] = [0]
	b.activation_refused.connect(func() -> void: refused[0] += 1)
	b.energy = 14.9
	_expect(not b.press() and not b.active and refused[0] == 1, "énergie 14,9 < 15 : activation refusée")
	b.energy = 15.0
	_expect(b.press() and b.active, "énergie 15 : activation acceptée (seuil inclus)")
	b.release()
	b.energy = 0.0
	_expect(not b.press() and refused[0] == 2, "jauge vide : activation refusée")
	a.queue_free()
	await process_frame


## Cap quelconque (≠ 0) : prouve que les tests ne dépendent d'aucun axe monde.
const TEST_HEADING: float = 2.0
const TEST_START: Vector3 = Vector3(0, 100, 0)


func _test_boost_speed() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var p: AircraftFlightProfile = a.profile
	var turn: float = deg_to_rad(p.turn_rate_degrees)
	a.reset_orientation(TEST_START, TEST_HEADING)
	a.input_vector = Vector2(1, 0)
	_steps(a, 1.5)
	_expect(_near(a.velocity.length(), p.forward_speed) and a.velocity.normalized().dot(a.forward()) > 0.9999,
		"sans boost : vitesse de croisière selon l'axe avant local")
	_expect(_near(absf(a.yaw_rate), turn, 0.01), "sans boost : virage au taux nominal")
	a.boost.press()
	_steps(a, 0.5)
	_expect(_near(a.velocity.length(), p.forward_speed * 1.6) and a.velocity.normalized().dot(a.forward()) > 0.9999,
		"boost en virage : ×1,6 selon l'axe avant local (%.1f m/s)" % a.velocity.length())
	_steps(a, 0.6)
	_expect(absf(a.yaw_rate) > turn * 1.15 and absf(a.yaw_rate) <= turn * 1.25 + 0.0001,
		"boost : maniabilité vers ×1,25, bornée (%.1f°/s)" % rad_to_deg(absf(a.yaw_rate)))
	# Boost en montée : toujours le long de l'axe avant (aucune composante monde imposée).
	a.input_vector = Vector2(0, 1)
	_steps(a, 0.5)
	_expect(a.pitch > deg_to_rad(15.0) and a.velocity.normalized().dot(a.forward()) > 0.9999
		and a.velocity.y > 0.0, "boost en montée : accélération le long de l'axe avant incliné")
	a.boost.release()
	a.step(DT)
	_expect(_near(a.velocity.length(), p.forward_speed), "après boost : vitesse de croisière")
	a.queue_free()
	await process_frame


func _test_boost_not_invulnerable() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var m: ThreatManager = _new_manager(a)
	await _physics_frames(2)
	var h: AircraftHealth = a.get_node("Health")
	a.boost.press()
	_expect(not h.is_protected(), "boost actif : aucune protection")
	var t: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + a.forward() * 12.0, -a.forward())
	for i: int in 90:
		await physics_frame
		if not t.active:
			break
	_expect(h.resistance < h.profile.max_resistance, "boost actif : la collision inflige des dégâts")
	m.queue_free()
	a.queue_free()
	await process_frame


# --- Leurres -----------------------------------------------------------------

func _test_flare_stock() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var fc: FlareController = a.get_node("Flares")
	var refused: Array[int] = [0]
	fc.activation_refused.connect(func() -> void: refused[0] += 1)
	_expect(fc.stock == 3, "stock initial = 3")
	var launched: Array[Flare] = []
	for i: int in 3:
		launched.append(fc.deploy())
	_expect(fc.stock == 0 and not launched.has(null), "3 largages : stock 0, un leurre par activation")
	_expect(launched[0].serial != launched[1].serial and launched[1].serial != launched[2].serial,
		"chaque largage a un identifiant distinct")
	_expect(fc.deploy() == null and fc.stock == 0 and refused[0] == 1, "stock vide : largage refusé")
	_expect(launched[0].visible and launched[0].active, "leurre largué visible et actif")
	var p0: Vector3 = launched[0].global_position
	var y0: float = launched[0].global_position.y
	for i: int in 30:
		a.step(DT)
		launched[0].step(DT)
	_expect((launched[0].global_position - a.global_position).dot(a.forward()) < 0.0,
		"après 0,5 s, le leurre est derrière l'avion")
	_expect(launched[0].global_position.y < y0, "le leurre tombe (animation de largage)")
	_expect((launched[0].global_position - p0).dot(a.forward()) < a.profile.forward_speed * 0.5,
		"le leurre reste en arrière de l'avion")
	# Largage dans le repère de trajectoire : cap quelconque, en montée.
	fc.reset()
	a.reset_orientation(TEST_START, TEST_HEADING)
	a.pitch = deg_to_rad(30.0)
	a.step(0.0)
	var fp: FlareProfile = fc.profile
	var frame: Basis = a.flight_basis()
	var f: Flare = fc.deploy()
	_expect(f.global_position.is_equal_approx(a.global_position + frame * fp.eject_offset)
		and f.velocity.is_equal_approx(a.velocity * fp.inherit_velocity + frame * fp.eject_velocity),
		"largage : point et vitesse d'éjection dans le repère local de l'avion")
	fc.reset()
	_expect(fc.stock == 3, "reset : stock plein")
	a.queue_free()
	await process_frame


func _test_flare_recharge() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var fc: FlareController = a.get_node("Flares")
	fc.deploy()
	fc.deploy()
	_expect(fc.stock == 1, "2 largages : stock 1")
	fc.step(5.9)
	_expect(fc.stock == 1 and _near(fc.recharge_progress(), 5.9 / 6.0, 0.01), "5,9 s : pas encore rechargé")
	fc.step(0.1)
	_expect(fc.stock == 2, "6 s : +1 leurre")
	fc.step(6.0)
	_expect(fc.stock == 3 and fc.recharge_progress() == 1.0, "12 s : stock plein")
	fc.step(100.0)
	_expect(fc.stock == 3, "stock jamais au-delà du maximum")
	fc.deploy()
	fc.step(3.0)
	fc.deploy()
	_expect(fc.stock == 1 and _near(fc.recharge_elapsed, 3.0, 0.01),
		"largage pendant une recharge : la progression est conservée")
	# Grand pas de temps : plusieurs leurres d'un coup, toujours borné.
	fc.step(30.0)
	_expect(fc.stock == 3 and fc.recharge_elapsed == 0.0, "grand pas de temps : stock borné à 3")
	a.queue_free()
	await process_frame


func _test_flare_diverts_compatible() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0, 10, 0)
	var aam: Threat = _new_threat(AAM_SCENE)
	aam.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	var flare: Flare = _new_flare(Vector3(0, 9, 2), 1001)
	var signals: Array[int] = [0]
	aam.decoyed.connect(func(_t: Threat, _f: Flare) -> void: signals[0] += 1)
	_expect(aam.try_decoy(flare) and aam.target == flare and aam.is_decoyed() and signals[0] == 1,
		"missile air-air détourné vers le leurre")
	_expect(aam.primary_target == target, "cible d'origine conservée pendant le détournement")
	var before: Vector3 = aam.heading
	for i: int in 30:
		aam.step(DT)
	var to_flare: Vector3 = (flare.global_position - aam.global_position).normalized()
	_expect(aam.heading.angle_to(to_flare) <= before.angle_to(to_flare) + 0.001,
		"le missile détourné vire vers le leurre")
	var sam: SurfaceToAirMissile = _new_threat(SAM_SCENE) as SurfaceToAirMissile
	sam.activate(Vector3(0, 1.5, -80), Vector3.UP, target)
	sam.phase = SurfaceToAirMissile.Phase.PURSUIT
	sam.heading = Vector3.BACK
	_expect(sam.try_decoy(flare) and sam.target == flare, "missile sol-air détourné vers le leurre")
	aam.deactivate()
	_expect(aam.decoy == null and aam.primary_target == null, "désactivation : état de leurre effacé")
	aam.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	_expect(not aam.is_decoyed() and aam.target == target, "réutilisation du pool : poursuite normale")
	for n: Node in [aam, sam, flare, target]:
		n.queue_free()
	await process_frame


func _test_flare_ignores_incompatible() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0, 10, 0)
	var drone: Threat = _new_threat(DRONE_SCENE)
	drone.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	var flare: Flare = _new_flare(Vector3(0, 9, 2), 2001)
	_expect(not drone.try_decoy(flare) and drone.target == target and not drone.is_decoyed(),
		"drone kamikaze : leurre sans effet")
	for i: int in 30:
		drone.step(DT)
	_expect(drone.target == target and drone.has_lock, "drone : poursuite du joueur inchangée")
	var aam: Threat = _new_threat(AAM_SCENE)
	aam.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	aam.has_lock = false
	_expect(not aam.try_decoy(flare), "missile ayant perdu le verrouillage : non détourné")
	aam.has_lock = true
	aam.deactivate()
	_expect(not aam.try_decoy(flare), "menace inactive : non détournée")
	for n: Node in [drone, aam, flare, target]:
		n.queue_free()
	await process_frame


func _test_flare_single_use() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0, 10, 0)
	var aam: Threat = _new_threat(AAM_SCENE)
	aam.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	var flare: Flare = _new_flare(Vector3(0, 9, 2), 3001)
	var count: Array[int] = [0]
	aam.decoyed.connect(func(_t: Threat, _f: Flare) -> void: count[0] += 1)
	aam.try_decoy(flare)
	# Retour forcé sur le joueur, puis nouvelle tentative avec le même largage.
	flare.deactivate()
	aam.step(DT)
	_expect(aam.target == target, "leurre éteint : retour sur la cible d'origine")
	flare.launch(Vector3(0, 9, 2), Vector3.ZERO, 3001, flare.profile)
	_expect(not aam.try_decoy(flare) and count[0] == 1, "même largage : pas de second détournement")
	# Nœud recyclé pour un NOUVEAU largage : autorisé une fois.
	flare.launch(Vector3(0, 9, 2), Vector3.ZERO, 3002, flare.profile)
	_expect(aam.try_decoy(flare) and count[0] == 2, "nouveau largage : un détournement possible")
	_expect(not aam.try_decoy(flare) and count[0] == 2, "nouveau largage réévalué : refusé")
	for n: Node in [aam, flare, target]:
		n.queue_free()
	await process_frame


func _test_flare_conditions() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0, 10, 0)
	var aam: Threat = _new_threat(AAM_SCENE)
	var range_m: float = aam.profile.tracking_range
	aam.activate(Vector3(0, 10, -range_m - 50.0), Vector3.BACK, target)
	var far: Flare = _new_flare(Vector3(0, 10, 0), 4001)
	_expect(not aam.try_decoy(far), "leurre hors de la portée du missile : non détourné")
	aam.activate(Vector3(0, 10, -100), Vector3.BACK, target)
	# Leurre derrière le missile (hors cône de 60°).
	var behind: Flare = _new_flare(Vector3(0, 10, -150), 4002)
	_expect(not aam.try_decoy(behind), "leurre hors du cône du missile : non détourné")
	var cone: float = deg_to_rad(aam.profile.lock_cone_degrees)
	var inside: Flare = _new_flare(aam.global_position + Vector3(sin(cone * 0.9), 0, cos(cone * 0.9)) * 50.0, 4003)
	_expect(aam.try_decoy(inside), "leurre à 90 % du cône et dans la portée : détourné")
	for n: Node in [aam, far, behind, inside, target]:
		n.queue_free()
	await process_frame


func _test_flare_expiry_resumes_pursuit() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0, 10, 0)
	var aam: Threat = _new_threat(AAM_SCENE)
	aam.activate(Vector3(0, 10, -150), Vector3.BACK, target)
	var flare: Flare = _new_flare(Vector3(0, 10, -60), 5001)
	aam.try_decoy(flare)
	aam.step(DT)
	flare.age = flare.profile.lifetime
	flare.step(0.0)
	_expect(not flare.active, "leurre éteint après sa durée de vie")
	aam.step(DT)
	_expect(aam.target == target and not aam.is_decoyed() and aam.has_lock,
		"leurre éteint, joueur dans le cône : reprise de la poursuite")
	# Cas 2 : joueur hors du cône quand le leurre s'éteint -> verrouillage perdu définitivement.
	aam.activate(Vector3(0, 10, -150), Vector3.BACK, target)
	flare.launch(Vector3(0, 10, -60), Vector3.ZERO, 5002, flare.profile)
	aam.try_decoy(flare)
	target.global_position = Vector3(0, 10, -400)  # désormais derrière le missile
	flare.deactivate()
	aam.step(DT)
	_expect(aam.target == target and not aam.has_lock,
		"leurre éteint, joueur hors du cône : verrouillage perdu (comportement Phase 3)")
	# Cas 3 : nœud recyclé pour un autre largage -> le missile ne suit pas le nouveau leurre.
	target.global_position = Vector3(0, 10, 0)
	aam.activate(Vector3(0, 10, -150), Vector3.BACK, target)
	flare.launch(Vector3(0, 10, -60), Vector3.ZERO, 5003, flare.profile)
	aam.try_decoy(flare)
	flare.launch(Vector3(30, 10, -60), Vector3.ZERO, 5004, flare.profile)
	aam.step(DT)
	_expect(aam.target == target, "leurre recyclé : le missile reprend sa cible d'origine")
	for n: Node in [aam, flare, target]:
		n.queue_free()
	await process_frame


func _test_flare_detonation_and_manager() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var m: ThreatManager = _new_manager(a)
	var fc: FlareController = a.get_node("Flares")
	fc.threat_source = m
	await _physics_frames(2)
	var p: Vector3 = a.global_position
	var aam: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, p + Vector3(0, 0, -150), Vector3.BACK)
	var drone: Threat = m.spawn(ThreatManager.Type.KAMIKAZE, p + Vector3(5, 0, -150), Vector3.BACK)
	var result: Array = []
	fc.deployed.connect(func(f: Flare, n: int) -> void: result.append_array([f, n]))
	var flare: Flare = fc.deploy()
	_expect(result.size() == 2 and result[1] == 1, "largage via FlareController : 1 menace détournée sur 2")
	_expect(aam.target == flare and drone.target == a, "missile vers le leurre, drone vers le joueur")
	m.queue_free()
	a.queue_free()
	await process_frame
	# Détonation déterministe : missile placé contre un leurre immobile.
	var target := Node3D.new()
	root.add_child(target)
	var t: Threat = _new_threat(AAM_SCENE)
	target.global_position = Vector3(0, 10, 0)
	t.activate(Vector3(0, 10, -10), Vector3.BACK, target)
	var f: Flare = _new_flare(Vector3(0, 10, -8), 6001)
	var exp_flag: Array[int] = [0]
	t.expired.connect(func(_x: Threat) -> void: exp_flag[0] += 1)
	t.try_decoy(f)
	t.step(DT)
	_expect(exp_flag[0] == 1 and t.detonated_on_decoy and not t.is_armed(),
		"missile à moins de 3 m du leurre : explose sur le leurre, désarmé")
	for n: Node in [t, f, target]:
		n.queue_free()
	await process_frame


## Scénario complet avec le moteur physique : missile air-air de face à 180 m,
## avion en vol. Sans leurre : impact. Avec leurre largué à 0,33 s : aucun dégât.
func _test_flare_saves_player_physics() -> void:
	var damage: Array[float] = []
	for use_flare: bool in [false, true]:
		var a: PlayerAircraft = (load(AIRCRAFT_SCENE) as PackedScene).instantiate()
		root.add_child(a)
		var m: ThreatManager = _new_manager(a)
		var fc: FlareController = a.get_node("Flares")
		fc.threat_source = m
		await _physics_frames(2)
		var p: Vector3 = a.global_position
		var t: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, p + Vector3(0, 4, -180), Vector3(0, -4, 180))
		var h: AircraftHealth = a.get_node("Health")
		var hit: Array[int] = [0]
		t.impacted.connect(func(_x: Threat) -> void: hit[0] += 1)
		for i: int in 360:
			if use_flare and i == 20:
				fc.deploy()
			await physics_frame
			if not t.active:
				break
		damage.append(h.profile.max_resistance - h.resistance)
		_expect(not t.active, "missile retiré en fin de scénario (leurre=%s)" % use_flare)
		_expect(hit[0] == (0 if use_flare else 1), "impacts : %d (leurre=%s)" % [hit[0], use_flare])
		m.queue_free()
		a.queue_free()
		await process_frame
	_expect(damage[0] > 0.0 and damage[1] == 0.0,
		"leurre largué à temps : le missile change de trajectoire, aucun dégât (%.0f -> %.0f)" % damage)


# --- Esquive -----------------------------------------------------------------

func _test_dodge_timing() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var d: DodgeController = a.dodge
	var ev: Array[String] = []
	d.started.connect(func(_x: Vector2) -> void: ev.append("start"))
	d.finished.connect(func() -> void: ev.append("end"))
	d.ready_again.connect(func() -> void: ev.append("ready"))
	d.activation_refused.connect(func() -> void: ev.append("refused"))
	_expect(d.is_available(), "esquive disponible au départ")
	_expect(d.try_dodge(Vector2.ZERO, 0.0) and d.active, "activation de l'esquive")
	_expect(not d.try_dodge(Vector2.ZERO, 0.0) and ev.has("refused"), "refus pendant la manœuvre")
	_steps(a, 0.43)
	_expect(d.active, "manœuvre encore active à 0,43 s")
	_steps(a, 0.04)
	_expect(not d.active and ev.has("end"), "manœuvre terminée à 0,45 s")
	_expect(_near(d.cooldown_left, 3.0, 0.04), "cooldown de 3 s démarré (%.3f)" % d.cooldown_left)
	_expect(not d.try_dodge(Vector2.ZERO, 0.0), "refus pendant le cooldown")
	_steps(a, 2.9)
	_expect(not d.is_available() and not d.try_dodge(Vector2.ZERO, 0.0), "refus à 2,9 s de cooldown")
	_steps(a, 0.15)
	_expect(d.is_available() and ev.back() == "ready", "disponible après 3 s de cooldown")
	_expect(d.try_dodge(Vector2.ZERO, 0.0), "nouvelle esquive acceptée")
	_expect(_near(d.availability(), 0.0), "indicateur UI à 0 pendant la manœuvre")
	d.reset()
	_expect(d.is_available() and not d.active, "reset : disponible")
	a.queue_free()
	await process_frame


func _test_dodge_direction_and_control() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var d: DodgeController = a.dodge
	_expect(d.resolve_direction(Vector2(0, 1), 0.0) == Vector2(0, 1), "joystick vers le haut : esquive vers le haut")
	_expect(d.resolve_direction(Vector2(-0.8, 0.0), 0.5) == Vector2.LEFT, "le joystick prime sur le roulis")
	_expect(d.resolve_direction(Vector2(0.1, 0.0), -0.4) == Vector2.RIGHT, "joystick neutre, roulis à droite : droite")
	_expect(d.resolve_direction(Vector2.ZERO, 0.4) == Vector2.LEFT, "joystick neutre, roulis à gauche : gauche")
	_expect(d.resolve_direction(Vector2.ZERO, 0.0) == Vector2.RIGHT, "à plat et au neutre : droite par défaut")
	# Esquive selon l'orientation de l'avion : déplacement le long de son axe droit local.
	a.reset_orientation(TEST_START, TEST_HEADING)
	var right: Vector3 = a.flight_basis().x
	var p0: Vector3 = a.position
	d.try_dodge(Vector2.ZERO, 0.4)
	_steps(a, 0.5)
	var moved: Vector3 = a.position - p0
	var lateral: Vector3 = moved - a.forward() * moved.dot(a.forward())
	var dx: float = moved.dot(right)
	_expect(dx < -4.0 and lateral.normalized().dot(-right) > 0.99,
		"esquive à gauche : déplacement net le long de l'axe gauche local (%.2f m)" % dx)
	# Esquive vers le haut en montée : suit l'axe haut (incliné) de la trajectoire.
	a.reset_orientation(TEST_START, TEST_HEADING)
	d.reset()
	a.pitch = deg_to_rad(40.0)
	a.step(0.0)
	var up: Vector3 = a.flight_basis().y
	var fwd: Vector3 = a.forward()
	p0 = a.position
	d.try_dodge(Vector2(0, 1), 0.0)
	a.input_vector = Vector2(0, 1)  # assiette tenue (pas de retour à plat)
	_steps(a, 0.1)
	# Poussée mesurée directement : une projection du déplacement hors de l'axe avant
	# ne distinguerait pas le haut monde du haut de trajectoire.
	var thrust: Vector3 = a.dodge_velocity()
	_expect(thrust.length() > 1.0 and thrust.normalized().dot(a.flight_basis().y) > 0.999 and absf(up.y) < 0.9,
		"esquive vers le haut en montée : poussée selon l'axe haut incliné de la trajectoire")
	# Contrôle conservé : joystick opposé pendant la manœuvre réduit la course.
	a.reset_orientation(TEST_START, TEST_HEADING)
	d.reset()
	p0 = a.position
	d.try_dodge(Vector2.ZERO, 0.4)
	a.input_vector = Vector2(1, 0)
	_steps(a, 0.5)
	var dx_ctrl: float = (a.position - p0).dot(right)
	_expect(dx_ctrl > dx + 1.0 and a.velocity.dot(right) > 0.0,
		"joystick actif pendant l'esquive (%.2f m contre %.2f m)" % [dx_ctrl, dx])
	_expect(absf(d.roll_angle()) < 0.001 and not d.active, "roulis d'esquive nul après la manœuvre")
	a.input_vector = Vector2.ZERO
	d.reset()
	d.try_dodge(Vector2.RIGHT, 0.0)
	_steps(a, 0.225)
	_expect(d.roll_angle() < -PI * 0.8, "tonneau visuel vers la droite à mi-manœuvre")
	a.queue_free()
	await process_frame


func _test_dodge_bounds() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var z: FlightZone = a.zone
	# Plafond : esquive vers le haut + boost juste sous le plafond.
	a.reset_orientation(Vector3(0, z.ceiling - 0.5, 0), TEST_HEADING)
	a.dodge.try_dodge(Vector2(1, 1), 0.0)
	a.boost.press()
	var ok: bool = true
	for i: int in 40:
		a.step(DT)
		ok = ok and a.position.y <= z.ceiling + 0.0001
	_expect(ok, "esquive + boost sous le plafond : plafond jamais dépassé")
	# Eau : esquive vers le bas au ras de l'eau.
	a.boost.release()
	a.dodge.reset()
	a.reset_orientation(Vector3(0, z.min_altitude() + 0.5, 0), TEST_HEADING)
	a.dodge.try_dodge(Vector2(-1, -1), 0.0)
	ok = true
	for i: int in 40:
		a.step(DT)
		ok = ok and a.position.y >= z.min_altitude() - 0.0001
	_expect(ok, "esquive vers le bas au ras de l'eau : l'eau n'est jamais traversée")
	# Rayon : esquives répétées vers l'extérieur depuis le bord. Pas de mur (décision
	# validée) : le dépassement est borné par une course d'esquive, puis le virage de
	# retour ramène l'avion.
	var dp: DodgeProfile = a.dodge.profile
	var course: float = dp.thrust_speed * dp.duration
	a.dodge.reset()
	a.reset_orientation(Vector3(z.radius - 1.0, 100, 0), 0.0)  # cap 0 : axe droit = +X = extérieur
	var max_d: float = 0.0
	for i: int in int(12.0 / DT):
		if a.dodge.is_available():
			var outward: bool = a.flight_basis().x.dot(Vector3(a.position.x, 0.0, a.position.z)) > 0.0
			a.dodge.try_dodge(Vector2.RIGHT if outward else Vector2.LEFT, 0.0)
		a.step(DT)
		max_d = maxf(max_d, z.horizontal_distance(a.position))
	_expect(max_d <= z.radius + course,
		"esquives vers l'extérieur : dépassement du rayon borné à une course (max %.1f m, course %.1f m)" % [max_d, course])
	_expect(z.horizontal_distance(a.position) < z.radius, "le virage de retour ramène l'avion dans la zone")
	a.queue_free()
	await process_frame


func _test_dodge_protection_window() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var d: DodgeController = a.dodge
	var h: AircraftHealth = a.get_node("Health")
	_expect(not h.is_protected(), "hors esquive : aucune protection")
	d.try_dodge(Vector2.RIGHT, 0.0)
	var first: float = -1.0
	var last: float = -1.0
	var t: float = 0.0
	var step: float = 0.005
	while d.active:
		if h.is_protected():
			if first < 0.0:
				first = t
			last = t
		d.step(step)
		t += step
	_expect(_near(first, 0.125, 0.006) and _near(last, 0.325, 0.006),
		"protection de %.3f s à %.3f s (attendu 0,125 -> 0,325, centrée)" % [first, last])
	_expect(not h.is_protected(), "protection terminée avec la manœuvre")
	var p: DodgeProfile = d.profile.duplicate()
	p.invulnerability_duration = 0.0
	d.profile = p
	d.reset()
	d.try_dodge(Vector2.RIGHT, 0.0)
	var any: bool = false
	while d.active:
		any = any or (d.is_invulnerable() and absf(d.elapsed - 0.225) > 0.0001)
		d.step(step)
	_expect(not any, "invulnérabilité configurée à 0 : aucune protection")
	p.invulnerability_duration = 5.0
	d.reset()
	d.try_dodge(Vector2.RIGHT, 0.0)
	d.step(0.5)
	_expect(not d.is_invulnerable(), "protection bornée par la durée de la manœuvre")
	a.queue_free()
	await process_frame


func _test_dodge_protection_physics() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var m: ThreatManager = _new_manager(a)
	var h: AircraftHealth = a.get_node("Health")
	var avoided: Array[int] = [0]
	h.impact_avoided.connect(func(_s: Node) -> void: avoided[0] += 1)
	await _physics_frames(2)
	# Protection active, menace placée DANS la hurtbox.
	var d: DodgeController = a.dodge
	d.try_dodge(Vector2.RIGHT, 0.0)
	d.step(0.2)
	_expect(h.is_protected(), "fenêtre de protection active")
	var t: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position, Vector3.BACK)
	t.set_process(false)
	await _physics_frames(3)
	_expect(h.resistance == h.profile.max_resistance and avoided[0] >= 1 and t.is_armed(),
		"collision pendant la protection : aucun dégât, menace non consommée")
	# Fin de la fenêtre avec la menace toujours dans la hurtbox : l'impact s'applique.
	d.step(0.2)
	_expect(not h.is_protected(), "fenêtre de protection refermée")
	await _physics_frames(3)
	_expect(h.resistance < h.profile.max_resistance and not t.is_armed(),
		"menace encore superposée à la fin de la protection : dégâts appliqués")
	var after: float = h.resistance
	await _physics_frames(3)
	_expect(h.resistance == after, "un seul impact après la fin de la protection")
	t.deactivate()
	h.reset()
	await _physics_frames(2)
	# Même manœuvre, hors fenêtre (début) : dégâts.
	d.reset()
	d.try_dodge(Vector2.RIGHT, 0.0)
	d.step(0.05)
	_expect(d.active and not h.is_protected(), "début de manœuvre : pas encore protégé")
	var t2: Threat = m.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position, Vector3.BACK)
	t2.set_process(false)
	await _physics_frames(3)
	_expect(h.resistance < h.profile.max_resistance and not t2.active,
		"collision hors fenêtre de protection : dégâts appliqués")
	m.queue_free()
	a.queue_free()
	await process_frame


# --- Interactions ------------------------------------------------------------

func _test_interactions() -> void:
	# Poussée d'esquive identique avec ou sans boost.
	var a: PlayerAircraft = _new_aircraft()
	var b: PlayerAircraft = _new_aircraft()
	a.reset_orientation(TEST_START, TEST_HEADING)
	b.reset_orientation(TEST_START, TEST_HEADING)
	a.boost.press()
	a.dodge.try_dodge(Vector2.RIGHT, 0.0)
	b.dodge.try_dodge(Vector2.RIGHT, 0.0)
	var same: bool = true
	var right: Vector3 = a.flight_basis().x
	var pa0: Vector3 = a.position
	var pb0: Vector3 = b.position
	for i: int in 27:
		a.step(DT)
		b.step(DT)
		same = same and a.dodge_velocity().is_equal_approx(b.dodge_velocity())
	_expect(same, "poussée d'esquive non multipliée par le boost")
	_expect(_near((a.position - pa0).dot(right), (b.position - pb0).dot(right), 0.001),
		"joystick neutre : même déplacement latéral avec ou sans boost")
	_expect(a.boost.active and a.dodge.active == b.dodge.active and a.velocity.length() > b.velocity.length(),
		"boost et esquive simultanés : les deux actifs, avance plus rapide avec boost")
	# Leurres indépendants.
	var fc: FlareController = a.get_node("Flares")
	var energy: float = a.boost.energy
	var cd: float = a.dodge.cooldown_left
	fc.deploy()
	_expect(a.boost.energy == energy and a.dodge.cooldown_left == cd and a.boost.active,
		"largage : jauge de boost et cooldown d'esquive inchangés")
	a.boost.release()
	a.dodge.reset()
	var stock: int = fc.stock
	a.boost.press()
	a.dodge.try_dodge(Vector2.LEFT, 0.0)
	_steps(a, 0.5)
	_expect(fc.stock == stock, "boost et esquive : stock de leurres inchangé")
	a.queue_free()
	b.queue_free()
	await process_frame


# --- Scène de vol et HUD -----------------------------------------------------

## Durée (s) pendant laquelle un leurre largué en virage reste dans le champ de la caméra.
func _flare_seen(a: PlayerAircraft, fc: FlareController, cam: ChaseCamera, input: Vector2) -> float:
	fc.reset()
	a.reset_orientation(TEST_START, TEST_HEADING)
	a.input_vector = input
	for i: int in 30:
		a.step(DT)
	cam.snap()
	var f: Flare = fc.deploy()
	var seen: float = 0.0
	var t: float = 0.0
	while f.active and t < 3.0:
		if cam.is_position_in_frustum(f.global_position):
			seen += DT
		a.step(DT)
		f.step(DT)
		cam.follow(DT)
		t += DT
	return seen


func _test_flight_scene_integration() -> void:
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 5:
		await process_frame
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var cam: ChaseCamera = scene.get_node("ChaseCamera")
	# Non typé : FlightControls dépend de l'autoload GameManager, inconnu à la compilation
	# d'un script lancé par --script (même contournement que flight_tests.gd).
	var controls: Node = scene.get_node("FlightControls")
	var fc: FlareController = a.get_node("Flares")
	tm.auto_spawn = false
	_expect(fc.threat_source == tm, "leurres reliés au ThreatManager de la scène")
	_expect(controls.flares_button.badge == "3" and controls.boost_button.progress == 1.0
		and controls.dodge_button.available, "HUD initial : 3 leurres, jauge pleine, esquive prête")
	var fov0: float = cam.fov
	Input.action_press(&"boost")
	for i: int in 30:
		await process_frame
	_expect(a.boost.active, "action boost (bouton/clavier) : boost actif dans la scène")
	_expect(cam.fov > fov0 + 3.0, "caméra : champ élargi pendant le boost (%.1f° -> %.1f°)" % [fov0, cam.fov])
	_expect(controls.boost_button.progress < 1.0, "HUD : jauge de boost descend")
	Input.action_release(&"boost")
	for i: int in 3:
		await process_frame
	_expect(not a.boost.active, "relâchement : boost arrêté")
	Input.action_press(&"flares")
	await process_frame
	Input.action_release(&"flares")
	await process_frame
	_expect(fc.stock == 2 and controls.flares_button.badge == "2", "action leurres : 1 largué, HUD à 2")
	var launched: Flare = null
	for f: Flare in fc.pool():
		if f.active:
			launched = f
	var seen: float = 0.0
	var t_flare: float = 0.0
	while launched != null and launched.active and t_flare < 3.0:
		if cam.is_position_in_frustum(launched.global_position):
			seen += DT
		a.step(DT)
		launched.step(DT)
		cam.follow(DT)
		t_flare += DT
	_expect(seen >= 1.0, "leurre visible à la caméra pendant au moins 1 s (%.2f s)" % seen)
	# Visibilité du leurre selon le virage, cap quelconque. Le leurre garde la trajectoire
	# tangente pendant que la caméra suit l'avion : plus le virage est serré, plus il sort
	# tôt du champ (mesuré : 1,37 s en ligne droite, 0,50 s joystick à fond). Seuil de
	# 1 s exigé en virage léger ; plancher de 0,4 s en virage serré (point ouvert).
	var light: float = _flare_seen(a, fc, cam, Vector2(0.1, 0.0))
	_expect(light >= 1.0, "virage léger, cap quelconque : leurre visible au moins 1 s (%.2f s)" % light)
	var climb: float = _flare_seen(a, fc, cam, Vector2(0.0, 0.5))
	_expect(climb >= 0.4, "montée : leurre visible au moins 0,4 s (%.2f s)" % climb)
	var hard: float = _flare_seen(a, fc, cam, Vector2(1.0, 0.4))
	_expect(hard >= 0.4, "virage serré : leurre visible au moins 0,4 s (%.2f s)" % hard)
	a.input_vector = Vector2.ZERO
	Input.action_press(&"dodge")
	await process_frame
	Input.action_release(&"dodge")
	await process_frame
	_expect(a.dodge.active or a.dodge.cooldown_left > 0.0, "action esquive : manœuvre déclenchée")
	_expect(not controls.dodge_button.available, "HUD : bouton esquive indisponible")
	# Boost tenu pendant la pause puis relâché pendant la pause : arrêté à la reprise.
	Input.action_press(&"boost")
	await process_frame
	var gm: Node = root.get_node("GameManager")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.PAUSED, "pause active")
	Input.action_release(&"boost")
	var e: float = a.boost.energy
	await process_frame
	_expect(a.boost.energy == e, "pause : jauge figée")
	scene.call("_toggle_pause")
	for i: int in 2:
		await process_frame
	_expect(not a.boost.active, "relâchement pendant la pause pris en compte à la reprise")
	# Réapparition de test : systèmes remis à neuf.
	(a.get_node("Health") as AircraftHealth).apply_damage(1000.0)
	scene.call("respawn_for_test")
	_expect(fc.stock == 3 and a.boost.energy == 100.0 and a.dodge.is_available(),
		"réapparition : leurres, jauge et esquive réinitialisés")
	# Boost tenu pendant la destruction : pas de relance automatique à la réapparition.
	Input.action_press(&"boost")
	await process_frame
	_expect(a.boost.active, "boost actif avant destruction")
	(a.get_node("Health") as AircraftHealth).apply_damage(1000.0)
	for i: int in 3:
		await process_frame
	scene.call("respawn_for_test")
	for i: int in 3:
		await process_frame
	_expect(not a.boost.active, "réapparition, bouton toujours tenu : boost non relancé")
	Input.action_release(&"boost")
	await process_frame
	Input.action_press(&"boost")
	await process_frame
	_expect(a.boost.active, "nouvel appui après réapparition : boost actif")
	Input.action_release(&"boost")
	scene.queue_free()
	await process_frame
