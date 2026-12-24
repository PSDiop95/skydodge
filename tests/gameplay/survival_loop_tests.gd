extends SceneTree
## Tests headless Phase 5 (boucle Survie : score, difficulté, directeur d'apparition,
## fin de partie, résultats, rejouabilité).
##   Godot --headless --path . --script res://tests/gameplay/survival_loop_tests.gd
## Code de sortie 0 = succès, 1 = au moins un échec.

const SURVIVAL_SCENE: String = "res://scenes/gameplay/survival_level.tscn"
const SCORE_PROFILE: String = "res://resources/gameplay/survival_score.tres"
const CURVE: String = "res://resources/gameplay/survival_difficulty.tres"
const SCHEDULE: String = "res://resources/gameplay/threat_test_schedule.tres"
const AAM_SCENE: String = "res://scenes/enemies/air_to_air_missile.tscn"
const SAM_SCENE: String = "res://scenes/enemies/surface_to_air_missile.tscn"
const DRONE_SCENE: String = "res://scenes/enemies/kamikaze_drone.tscn"
const DT: float = 1.0 / 60.0
const AA: int = 0
const SAM: int = 1
const DRONE: int = 2

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_score_rules()
	_test_score_single_attribution()
	_test_score_freeze_and_limits()
	_test_formatting()
	_test_difficulty_values()
	_test_difficulty_progression()
	_test_difficulty_configurable()
	await _test_director_timing_and_caps()
	await _test_director_rules()
	await _test_director_determinism()
	await _test_scene_game_over()
	print("SURVIVAL_LOOP: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _tracker() -> ScoreTracker:
	return ScoreTracker.new(load(SCORE_PROFILE) as ScoreProfile)


# --- Score -------------------------------------------------------------------

func _test_score_rules() -> void:
	var p: ScoreProfile = load(SCORE_PROFILE)
	_expect(p.points_per_second == 10.0 and p.avoided_bonus == 25 and p.dodge_bonus == 15,
		"profil de score validé : 10 pts/s, +25 évitement, +15 esquive")
	var t: ScoreTracker = _tracker()
	for i: int in 20:
		t.advance(0.5, 20.0)
	_expect(_near(t.time, 10.0) and t.score() == 100, "10 s de survie = 100 points (%d)" % t.score())
	_expect(_near(t.distance, 400.0) and t.score() == 100, "distance comptée (400 m) mais sans effet sur le score")
	t.begin_threat(1)
	_expect(t.resolve_avoided(1) == 25 and t.score() == 125, "menace évitée : +25")
	t.begin_threat(2)
	_expect(t.mark_dodged(2) == 15 and t.score() == 140, "esquive réussie : +15")
	t.begin_threat(3)
	t.mark_impacted(3)
	_expect(t.score() == 140, "impact : ni bonus ni retrait")
	_expect(t.avoided_count == 1 and t.dodged_count == 1, "compteurs : 1 évitée, 1 esquivée")


func _test_score_single_attribution() -> void:
	var t: ScoreTracker = _tracker()
	t.begin_threat(7)
	t.resolve_avoided(7)
	_expect(t.resolve_avoided(7) == 0 and t.bonus_points == 25, "double expiration : bonus unique")
	_expect(t.mark_dodged(7) == 0 and t.bonus_points == 25, "esquive après évitement : aucun bonus")
	t.begin_threat(8)
	t.mark_dodged(8)
	_expect(t.mark_dodged(8) == 0, "double impact_avoided sur la même activation : +15 une seule fois")
	_expect(t.resolve_avoided(8) == 0 and t.bonus_points == 40,
		"menace esquivée puis expirée : +15 seulement, pas de +25 (%d)" % t.bonus_points)
	t.begin_threat(9)
	t.mark_impacted(9)
	_expect(t.resolve_avoided(9) == 0 and t.mark_dodged(9) == 0, "menace impactée : plus aucun bonus")
	_expect(t.resolve_avoided(12345) == 0 and t.mark_dodged(12345) == 0,
		"menace inconnue (jamais apparue en partie) : aucun bonus")
	# Pool : la même instance réactivée est une nouvelle activation.
	t.begin_threat(7)
	_expect(t.resolve_avoided(7) == 25, "réactivation depuis le pool : nouvelle attribution possible")
	t.begin_threat(10)
	t.discard_threat(10)
	_expect(t.resolve_avoided(10) == 0, "menace retirée sans résolution : aucun bonus")


func _test_score_freeze_and_limits() -> void:
	var t: ScoreTracker = _tracker()
	t.advance(0.0)
	t.advance(-5.0, 100.0)
	_expect(t.time == 0.0 and t.distance == 0.0 and t.score() == 0, "temps nul ou négatif : aucun effet")
	t.advance(1.0, -3.0)
	_expect(t.distance == 0.0, "distance négative ignorée")
	var u: ScoreTracker = _tracker()
	for i: int in 10:
		u.advance(0.1)
	_expect(u.score() == 10, "10 × 0,1 s = 10 points exactement (arrondi flottant) (%d)" % u.score())
	var v: ScoreTracker = _tracker()
	for i: int in 3600:
		v.advance(DT)
	_expect(v.score() == 600, "3 600 frames à 60 Hz = 600 points (%d)" % v.score())
	var w: ScoreTracker = _tracker()
	w.advance(3600.0)
	_expect(w.score() == 36000, "grand pas de temps (1 h) : 36 000 points")
	t.begin_threat(1)
	var before: int = t.score()
	t.freeze()
	t.advance(10.0, 500.0)
	_expect(t.resolve_avoided(1) == 0 and t.score() == before and t.time == 1.0,
		"score figé : ni temps, ni distance, ni bonus après freeze()")
	t.begin_threat(2)
	_expect(t.mark_dodged(2) == 0 and t.score() == before, "score figé : nouvelle menace sans effet")
	t.reset()
	_expect(t.score() == 0 and t.time == 0.0 and not t.frozen and t.avoided_count == 0,
		"reset : score, temps, compteurs et gel remis à zéro")
	_expect(t.resolve_avoided(1) == 0, "reset : anciennes activations oubliées")


func _test_formatting() -> void:
	_expect(SurvivalHud.format_score(0) == "0" and SurvivalHud.format_score(12345) == "12 345"
		and SurvivalHud.format_score(1234567) == "1 234 567", "format du score (milliers séparés)")
	_expect(SurvivalHud.format_time(83.9) == "01:23" and SurvivalHud.format_time(0.0) == "00:00",
		"format du temps mm:ss")
	_expect(SurvivalHud.format_distance(850.4) == "850 m" and SurvivalHud.format_distance(1250.0) == "1,25 km",
		"format de la distance (m, km)")


# --- Difficulté --------------------------------------------------------------

func _test_difficulty_values() -> void:
	var c: DifficultyCurve = load(CURVE)
	_expect(c.is_valid() and c.max_level() == 5 and c.initial_delay == 3.0, "courbe valide : 5 paliers, délai initial 3 s")
	var expected: Array = [
		[0.0, 8.0, 0.0, 7.0, 2], [30.0, 7.0, 12.0, 6.0, 3], [60.0, 6.0, 10.0, 5.0, 4],
		[100.0, 5.5, 9.0, 4.5, 5], [150.0, 5.0, 8.0, 4.0, 6]]
	var ok: bool = true
	for i: int in expected.size():
		var e: Array = expected[i]
		ok = ok and c.level_at(e[0]) == i + 1 and _near(c.interval_at(AA, e[0]), e[1]) \
			and _near(c.interval_at(SAM, e[0]), e[2]) and _near(c.interval_at(DRONE, e[0]), e[3]) \
			and c.max_active_at(e[0]) == e[4]
	_expect(ok, "valeurs validées aux débuts de palier (niveaux, intervalles, plafonds)")
	_expect(c.level_at(29.99) == 1 and c.level_at(59.99) == 2 and c.level_at(99.99) == 3
		and c.level_at(149.99) == 4, "niveaux : changement exactement aux débuts de palier")
	_expect(c.interval_at(SAM, 29.99) == 0.0 and c.interval_at(SAM, 30.0) == 12.0, "sol-air absent avant 30 s")
	_expect(c.level_at(10000.0) == 5 and _near(c.interval_at(AA, 10000.0), 5.0)
		and _near(c.interval_at(DRONE, 10000.0), 4.0) and c.max_active_at(10000.0) == 6,
		"plafond : tout reste constant après 150 s (même à 10 000 s)")
	_expect(_near(c.interval_at(AA, 15.0), 7.5) and _near(c.interval_at(DRONE, 80.0), 4.75),
		"interpolation linéaire entre paliers (AA 7,5 s à 15 s ; drone 4,75 s à 80 s)")


func _test_difficulty_progression() -> void:
	var c: DifficultyCurve = load(CURVE)
	var monotonic: bool = true
	var smooth: bool = true
	var cap_ok: bool = true
	var steps_ok: bool = true
	var worst_jump: float = 0.0
	var prev: Array[float] = [c.interval_at(AA, 0.0), c.interval_at(SAM, 0.0), c.interval_at(DRONE, 0.0)]
	var prev_cap: int = c.max_active_at(0.0)
	var t: float = DT
	while t <= 400.0:
		for type: int in 3:
			var v: float = c.interval_at(type, t)
			if prev[type] > 0.0:
				var jump: float = absf(v - prev[type])
				worst_jump = maxf(worst_jump, jump)
				monotonic = monotonic and v <= prev[type] + 0.000001 and v > 0.0
				smooth = smooth and jump < 0.01
			prev[type] = v
		var cap: int = c.max_active_at(t)
		cap_ok = cap_ok and cap <= 6
		steps_ok = steps_ok and cap >= prev_cap and cap - prev_cap <= 1
		prev_cap = cap
		t += DT
	_expect(monotonic, "intervalles jamais rallongés (difficulté croissante) sur 400 s")
	_expect(smooth, "aucun saut d'intervalle entre deux frames (pire écart %.4f s)" % worst_jump)
	_expect(cap_ok, "plafond de menaces actives jamais au-delà de 6")
	_expect(steps_ok, "plafond croissant, par pas de 1 au plus")


func _test_difficulty_configurable() -> void:
	var c := DifficultyCurve.new()
	var a := DifficultyTier.new()
	a.start_time = 0.0
	a.air_to_air_interval = 10.0
	a.surface_to_air_interval = 0.0
	a.kamikaze_interval = 0.0
	a.max_active = 1
	var b := DifficultyTier.new()
	b.start_time = 20.0
	b.air_to_air_interval = 2.0
	b.surface_to_air_interval = 3.0
	b.kamikaze_interval = 0.0
	b.max_active = 4
	c.tiers = [a, b]
	_expect(c.is_valid() and _near(c.interval_at(AA, 10.0), 6.0) and c.interval_at(DRONE, 50.0) == 0.0
		and c.max_active_at(25.0) == 4 and c.level_at(25.0) == 2, "courbe construite en code : paramètres pris en compte")
	var bad := DifficultyCurve.new()
	bad.tiers = [b, a]
	_expect(not bad.is_valid() and not DifficultyCurve.new().is_valid(), "courbe mal ordonnée ou vide : détectée invalide")


# --- Directeur d'apparition --------------------------------------------------

## Banc : cible immobile (les menaces ne sont pas avancées : elles restent actives,
## ce qui sature le plafond) + ThreatManager réel + directeur. Rien n'est traité par
## les frames : seul `director.step` fait avancer le temps.
func _make_bench(altitude: float = 100.0, seed_value: int = 1234) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var target := Node3D.new()
	target.position = Vector3(0, altitude, 0)
	holder.add_child(target)
	var tm := ThreatManager.new()
	tm.air_to_air_scene = load(AAM_SCENE)
	tm.surface_to_air_scene = load(SAM_SCENE)
	tm.kamikaze_scene = load(DRONE_SCENE)
	tm.schedule = load(SCHEDULE)
	tm.auto_spawn = false
	holder.add_child(tm)
	tm.target = target
	tm.set_seed(seed_value)
	tm.process_mode = Node.PROCESS_MODE_DISABLED
	var d := ThreatDirector.new()
	d.curve = load(CURVE)
	d.manager = tm
	holder.add_child(d)
	d.process_mode = Node.PROCESS_MODE_DISABLED
	return {"holder": holder, "target": target, "tm": tm, "d": d}


func _free_bench(bench: Dictionary) -> void:
	(bench["holder"] as Node).queue_free()
	await process_frame


func _test_director_timing_and_caps() -> void:
	var bench: Dictionary = _make_bench()
	var tm: ThreatManager = bench["tm"]
	var d: ThreatDirector = bench["d"]
	var target: Node3D = bench["target"]
	var nodes_before: int = tm.get_child_count()
	for i: int in 300:
		d.step(DT)
	_expect(d.spawned_count == 0 and tm.active_count() == 0, "directeur à l'arrêt : aucune apparition")
	d.start()
	var log: Array = []  # [t, type, distance, min_separation]
	d.threat_directed.connect(func(th: Threat, type: ThreatManager.Type) -> void:
		var sep: float = INF
		for o: Threat in tm.active_threats():
			if o != th:
				sep = minf(sep, o.global_position.distance_to(th.global_position))
		log.append([d.elapsed, int(type), th.global_position.distance_to(target.global_position), sep]))
	var cap_ok: bool = true
	var first_t: float = -1.0
	# Les menaces restent actives (non avancées) : on en retire une sur deux régulièrement
	# pour laisser tourner les apparitions sur 200 s.
	var t: float = 0.0
	while t < 200.0:
		d.step(DT)
		t += DT
		cap_ok = cap_ok and tm.active_count() <= mini(tm.max_active, 6) \
			and tm.max_active == d.curve.max_active_at(d.elapsed)
		if first_t < 0.0 and d.spawned_count > 0:
			first_t = d.elapsed
		if fmod(t, 4.0) < DT:
			var act: Array[Threat] = tm.active_threats()
			for k: int in range(0, act.size(), 2):
				act[k].deactivate()
	_expect(first_t >= 3.0 and first_t < 3.0 + DT * 2.0, "première apparition après le délai initial de 3 s (%.2f s)" % first_t)
	_expect(cap_ok, "plafond de la difficulté respecté à chaque frame (jamais plus de 6)")
	var gap_ok: bool = true
	var min_gap: float = INF
	var sam_before_30: bool = false
	var dist_ok: bool = true
	var min_dist: float = INF
	var sep_ok: bool = true
	var types: Dictionary = {AA: 0, SAM: 0, DRONE: 0}
	for i: int in log.size():
		if i > 0:
			var g: float = log[i][0] - log[i - 1][0]
			min_gap = minf(min_gap, g)
			gap_ok = gap_ok and g >= 1.5 - 0.001
		sam_before_30 = sam_before_30 or (log[i][1] == SAM and log[i][0] < 30.0)
		min_dist = minf(min_dist, log[i][2])
		dist_ok = dist_ok and log[i][2] >= 255.0
		sep_ok = sep_ok and log[i][3] >= 40.0
		types[log[i][1]] += 1
	_expect(log.size() > 40, "apparitions sur 200 s : %d" % log.size())
	_expect(gap_ok, "au moins 1,5 s entre deux apparitions (min %.3f s)" % min_gap)
	_expect(not sam_before_30, "aucun sol-air avant le niveau 2 (30 s)")
	var first_sam: float = -1.0
	for e: Array in log:
		if e[1] == SAM:
			first_sam = e[0]
			break
	_expect(first_sam >= 35.9 and first_sam <= 42.0,
		"introduction progressive : premier sol-air à mi-intervalle après 30 s (%.2f s)" % first_sam)
	_expect(types[AA] > 0 and types[SAM] > 0 and types[DRONE] > 0,
		"les 3 types apparaissent (AA %d, SAM %d, drone %d)" % [types[AA], types[SAM], types[DRONE]])
	_expect(dist_ok, "distances d'apparition conservées : au moins 255 m de la cible (min %.1f m)" % min_dist)
	_expect(sep_ok, "séparation d'au moins 40 m avec les menaces actives")
	_expect(tm.get_child_count() == nodes_before, "aucune instanciation pendant le jeu (%d nœuds)" % nodes_before)
	await _free_bench(bench)

	# Intervalles : menaces retirées dès leur apparition (aucun plafond), un seul type.
	var b2: Dictionary = _make_bench()
	var tm2: ThreatManager = b2["tm"]
	var d2: ThreatDirector = b2["d"]
	var c := DifficultyCurve.new()
	var tier := DifficultyTier.new()
	tier.air_to_air_interval = 4.0
	tier.surface_to_air_interval = 0.0
	tier.kamikaze_interval = 0.0
	tier.max_active = 6
	c.tiers = [tier]
	c.initial_delay = 1.0
	d2.curve = c
	d2.reset()
	d2.start()
	var times: Array[float] = []
	d2.threat_directed.connect(func(th: Threat, _ty: ThreatManager.Type) -> void:
		times.append(d2.elapsed)
		th.deactivate())
	for i: int in 60 * 30:
		d2.step(DT)
	var iv_ok: bool = times.size() >= 7
	for i: int in range(1, times.size()):
		iv_ok = iv_ok and absf(times[i] - times[i - 1] - 4.0) <= DT * 1.5
	_expect(iv_ok, "intervalle respecté : un air-air toutes les 4 s (%d apparitions)" % times.size())
	# Report : plafond atteint, l'apparition due est retardée puis faite dès qu'une place se libère.
	tier.max_active = 1
	d2.reset()
	d2.start()
	times.clear()
	var keep: Array[Threat] = []
	d2.threat_directed.disconnect(d2.threat_directed.get_connections()[0]["callable"])
	d2.threat_directed.connect(func(th: Threat, _ty: ThreatManager.Type) -> void:
		times.append(d2.elapsed)
		keep.append(th))
	for i: int in 60 * 10:
		d2.step(DT)
	_expect(times.size() == 1 and tm2.active_count() == 1, "plafond atteint : apparition suivante reportée (1 active)")
	keep[0].deactivate()
	d2.step(DT)
	_expect(times.size() == 2, "place libérée : apparition reportée faite immédiatement (non perdue)")
	await _free_bench(b2)

	# Pool d'un type plein (4 air-air actifs) : les autres types continuent d'apparaître.
	var b3: Dictionary = _make_bench()
	var tm3: ThreatManager = b3["tm"]
	var d3: ThreatDirector = b3["d"]
	var c3 := DifficultyCurve.new()
	var tier3 := DifficultyTier.new()
	tier3.air_to_air_interval = 2.0
	tier3.surface_to_air_interval = 0.0
	tier3.kamikaze_interval = 3.0
	tier3.max_active = 6
	c3.tiers = [tier3]
	c3.initial_delay = 0.5
	d3.curve = c3
	d3.reset()
	var tgt: Node3D = b3["target"]
	for k: int in tm3.pool(ThreatManager.Type.AIR_TO_AIR).size():
		tm3.spawn(ThreatManager.Type.AIR_TO_AIR, tgt.global_position + Vector3(-300 + k * 60, 0, 300), Vector3.FORWARD)
	var drones: Array[int] = [0]
	d3.threat_directed.connect(func(th: Threat, ty: ThreatManager.Type) -> void:
		if int(ty) == DRONE:
			drones[0] += 1
		th.deactivate())
	d3.start()
	for i: int in 60 * 20:
		d3.step(DT)
	_expect(not tm3.has_free(ThreatManager.Type.AIR_TO_AIR) and drones[0] >= 5,
		"pool air-air plein : les drones apparaissent quand même (%d), pas de famine" % drones[0])
	await _free_bench(b3)


func _test_director_rules() -> void:
	# Pas de sol-air au-dessus de 250 m.
	var high: Dictionary = _make_bench(300.0)
	var dh: ThreatDirector = high["d"]
	# Compteur dans un tableau : une lambda GDScript capture les entiers par valeur.
	var sam_high: Array[int] = [0]
	dh.threat_directed.connect(func(th: Threat, ty: ThreatManager.Type) -> void:
		if int(ty) == SAM:
			sam_high[0] += 1
		th.deactivate())
	dh.start()
	for i: int in 60 * 120:
		dh.step(DT)
	_expect(sam_high[0] == 0 and dh.spawned_count > 10,
		"joueur à 300 m : aucun sol-air (%d autres apparitions)" % dh.spawned_count)
	(high["target"] as Node3D).position.y = 100.0
	for i: int in 60 * 20:
		dh.step(DT)
	_expect(sam_high[0] > 0, "redescendu à 100 m : les sol-air reprennent (%d)" % sam_high[0])
	await _free_bench(high)
	# Séparation : une menace active posée sur le flanc droit de l'air-air
	# (+30 ; +4 ; -280 dans le repère du cap) l'oblige à apparaître sur le flanc gauche.
	var b: Dictionary = _make_bench()
	var tm: ThreatManager = b["tm"]
	var d: ThreatDirector = b["d"]
	var target: Node3D = b["target"]
	var right_flank: Vector3 = target.global_position + tm.heading_basis() * Vector3(30, 4, -280)
	var blockers: Array[Threat] = [tm.spawn(ThreatManager.Type.SURFACE_TO_AIR, right_flank, Vector3.UP)]
	var aa_x: Array[float] = []
	var too_close: Array[bool] = [false]
	d.threat_directed.connect(func(th: Threat, ty: ThreatManager.Type) -> void:
		for o: Threat in tm.active_threats():
			if o != th and o.global_position.distance_to(th.global_position) < 40.0:
				too_close[0] = true
		if int(ty) == AA:
			aa_x.append((th.global_position - target.global_position).dot(tm.heading_basis() * Vector3.RIGHT))
		if th != blockers[0]:
			th.deactivate())
	d.start()
	for i: int in 60 * 60:
		d.step(DT)
	var all_left: bool = aa_x.size() >= 4
	for x: float in aa_x:
		all_left = all_left and x < 0.0
	_expect(not too_close[0], "séparation : aucune apparition à moins de 40 m d'une menace active")
	_expect(all_left, "flanc droit occupé : tous les air-air apparaissent à gauche (%d)" % aa_x.size())
	# Arrêt : plus aucune apparition, même longtemps après.
	d.stop()
	var n: int = d.spawned_count
	for b2: Threat in blockers:
		b2.deactivate()
	for i: int in 60 * 30:
		d.step(DT)
	_expect(d.spawned_count == n, "directeur arrêté : aucune apparition en 30 s")
	d.reset()
	_expect(d.elapsed == 0.0 and d.level() == 1 and not d.running and tm.max_active == 2,
		"reset : temps, niveau 1 et plafond initial (2)")
	target.position = Vector3.ZERO
	await _free_bench(b)


func _spawn_sequence(seed_value: int) -> Array:
	var b: Dictionary = _make_bench(100.0, seed_value)
	var d: ThreatDirector = b["d"]
	var out: Array = []
	d.threat_directed.connect(func(th: Threat, ty: ThreatManager.Type) -> void:
		out.append([snappedf(d.elapsed, 0.001), int(ty), th.global_position.snapped(Vector3.ONE * 0.01)])
		th.deactivate())
	d.start()
	for i: int in 60 * 90:
		d.step(DT)
	(b["holder"] as Node).free()
	return out


func _test_director_determinism() -> void:
	var a: Array = _spawn_sequence(42)
	var b: Array = _spawn_sequence(42)
	var c: Array = _spawn_sequence(7)
	_expect(a.size() > 10 and a == b, "graine fixe : séquence d'apparitions identique (%d)" % a.size())
	_expect(a != c, "graine différente : positions différentes")
	await process_frame


# --- Scène : fin de partie, résultats, rejouabilité ---------------------------

func _test_scene_game_over() -> void:
	var gm: Node = root.get_node("GameManager")
	var scene: Node = (load(SURVIVAL_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 5:
		await process_frame
	var session: SurvivalSession = scene.get_node("SurvivalSession")
	var director: ThreatDirector = scene.get_node("ThreatDirector")
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var health: AircraftHealth = a.get_node("Health")
	var results: ResultsScreen = scene.get_node("ResultsScreen")
	var controls: Node = scene.get_node("FlightControls")
	var hud: SurvivalHud = scene.get_node("SurvivalHudLayer/SurvivalHud")
	_expect(gm.current_state == gm.State.PLAYING and session.phase == SurvivalSession.Phase.RUNNING
		and director.running and not tm.auto_spawn, "scène Survie : PLAYING, partie lancée, directeur actif, auto_spawn coupé")
	_expect(not results.visible and controls.visible, "résultats masqués, commandes visibles")
	var pool_nodes: int = tm.get_child_count()

	# Câblage réel des signaux : expiration = +25, esquive = +15 et son bonus de style,
	# sans les +25 ensuite.
	var dodge: int = 15 + StyleWatcher.PROFILE.dodge_points
	var base: int = session.score()
	var t1: Threat = tm.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -200), Vector3.BACK)
	t1.expired.emit(t1)
	_expect(session.score() == base + 25, "scène : menace expirée = +25 (%d -> %d)" % [base, session.score()])
	var t2: Threat = tm.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -200), Vector3.BACK)
	health.impact_avoided.emit(t2)
	t2.expired.emit(t2)
	_expect(session.score() == base + 25 + dodge, "scène : esquive puis expiration = +15 et le style seulement (%d)" % session.score())
	var t3: Threat = tm.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -200), Vector3.BACK)
	t3.impacted.emit(t3)
	_expect(session.score() == base + 25 + dodge, "scène : impact sans bonus")
	session.step(2.0)
	_expect(session.tracker.time >= 2.0 and session.tracker.distance > 0.0, "scène : temps et distance avancent")
	hud.refresh()
	_expect(hud.get_node("%ScoreLabel").text == SurvivalHud.format_score(session.score()),
		"HUD : score affiché = score de la session")

	# Destruction -> ENDING : directeur arrêté, score figé, résultat calculé une fois.
	var runs_ended: Array = []
	var runs_ending: Array = []
	session.run_ended.connect(func(r: Dictionary) -> void: runs_ended.append(r))
	session.run_ending.connect(func(r: Dictionary) -> void: runs_ending.append(r))
	var spawned_before: int = director.spawned_count
	var t4: Threat = tm.spawn(ThreatManager.Type.KAMIKAZE, a.global_position + Vector3(0, 0, -200), Vector3.BACK)
	health.apply_damage(1000.0)
	var frozen_score: int = session.score()
	_expect(session.phase == SurvivalSession.Phase.ENDING and not director.running and session.tracker.frozen,
		"destruction : ENDING, directeur arrêté, score figé")
	_expect(session.result.get("score", -1) == frozen_score and session.result.is_read_only(),
		"résultat calculé à la destruction, en lecture seule (%d)" % frozen_score)
	t4.expired.emit(t4)
	session.step(0.5)
	_expect(session.score() == frozen_score and session.tracker.time == session.result["time"],
		"après destruction : ni bonus ni temps (score %d)" % session.score())
	_expect(health.apply_damage(50.0) == 0.0, "aucun dégât après destruction")
	var left_before: float = session._ending_left
	health.destroyed.emit()
	_expect(session.phase == SurvivalSession.Phase.ENDING and session.result["score"] == frozen_score
		and runs_ending.size() == 1 and session._ending_left == left_before,
		"second signal destroyed : une seule transition (séquence non relancée)")
	# Menace encore active pendant l'explosion : nettoyée au passage aux résultats.
	var lingering: Threat = tm.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(30, 0, -280), Vector3.BACK)
	Input.action_press(&"boost")
	for i: int in 3:
		await process_frame
	_expect(not a.boost.active and not a.is_processing(), "commandes neutralisées : boost refusé, avion figé")
	Input.action_release(&"boost")
	director.step(30.0)
	_expect(director.spawned_count == spawned_before, "aucune apparition après la destruction")

	# Interruption mobile pendant ENDING : la séquence reprend à la reprise.
	gm._notification(NOTIFICATION_APPLICATION_PAUSED)
	_expect(gm.current_state == gm.State.PAUSED and paused, "interruption pendant ENDING : PAUSED, arbre en pause")
	var left: float = session._ending_left
	for i: int in 10:
		await process_frame
	_expect(session.phase == SurvivalSession.Phase.ENDING and session._ending_left == left,
		"en pause : compte à rebours de fin suspendu")
	gm.change_state(gm.State.PLAYING)
	session.step(1.5)
	_expect(session.phase == SurvivalSession.Phase.ENDED and gm.current_state == gm.State.RESULTS,
		"reprise : fin de séquence et passage à RESULTS")
	_expect(runs_ended.size() == 1 and tm.active_count() == 0 and lingering != null and not lingering.active,
		"run_ended émis une fois, menaces restantes nettoyées")
	_expect(results.visible and not controls.visible and not hud.visible,
		"écran de résultats affiché, commandes et HUD de jeu masqués")
	_expect(results.shown == session.result and results.get_node("%ScoreValue").text == SurvivalHud.format_score(frozen_score)
		and results.get_node("%LevelValue").text == "%d / 5" % session.result["level"],
		"résultats : score final, niveau affichés")
	session.step(5.0)
	for i: int in 5:
		await process_frame
	_expect(runs_ended.size() == 1 and session.result["score"] == frozen_score and session.phase == SurvivalSession.Phase.ENDED,
		"résultat stable après la fin de partie")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.RESULTS, "pause sans effet sur l'écran de résultats")

	# Rejouer : nouvelle partie propre, sans rechargement de scène.
	var scene_id: int = scene.get_instance_id()
	results.replay_button.pressed.emit()
	results.replay_button.pressed.emit()
	await process_frame
	_expect(scene.get_instance_id() == scene_id and is_instance_valid(scene), "rejouer : même scène (pas de rechargement)")
	_expect(gm.current_state == gm.State.PLAYING and session.phase == SurvivalSession.Phase.RUNNING,
		"rejouer : PLAYING et partie relancée")
	_expect(session.tracker.time < 0.2 and session.score() < 2 and session.tracker.bonus_points == 0
		and session.result.is_empty(), "rejouer : score, temps et résultat remis à zéro")
	_expect(director.running and director.elapsed < 0.2 and director.level() == 1 and tm.max_active == 2,
		"rejouer : difficulté au niveau 1, plafond initial")
	_expect(tm.active_count() == 0 and health.state == AircraftHealth.State.NORMAL
		and health.resistance == health.profile.max_resistance, "rejouer : aucune menace, résistance pleine")
	var fc: FlareController = a.get_node("Flares")
	_expect(fc.stock == fc.profile.max_stock and a.boost.energy == a.boost.profile.max_energy
		and a.dodge.is_available() and a.is_processing(), "rejouer : leurres, boost, esquive, pilotage réinitialisés")
	_expect(not results.visible and controls.visible and hud.visible, "rejouer : résultats masqués, commandes et HUD visibles")
	_expect(health._shielded.is_empty(), "rejouer : aucune menace protégée résiduelle")

	# Trois parties d'affilée : aucune trace des précédentes.
	var ok: bool = true
	for run: int in 3:
		session.step(float(run + 1))
		var tt: Threat = tm.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position + Vector3(30, 0, -280), Vector3.BACK)
		if tt:
			tt.expired.emit(tt)
		health.apply_damage(1000.0)
		session.step(2.0)
		ok = ok and gm.current_state == gm.State.RESULTS and results.visible \
			and session.result["time"] >= float(run + 1) and session.result["time"] < float(run + 1) + 0.5
		results.replay_button.pressed.emit()
		await process_frame
		ok = ok and session.score() < 2 and tm.active_count() == 0 and gm.current_state == gm.State.PLAYING
	_expect(ok, "3 parties d'affilée : fin, résultats et remise à zéro corrects à chaque fois")
	_expect(tm.get_child_count() == pool_nodes, "pools inchangés après plusieurs parties (%d nœuds)" % pool_nodes)
	scene.queue_free()
	await process_frame
