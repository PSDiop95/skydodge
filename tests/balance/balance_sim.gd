extends SceneTree
## Simulateur d'équilibrage (mesure, pas un test) : rejoue de VRAIES parties de survie avec
## des pilotes automatiques et affiche la durée de vie, les impacts, les évitements et le
## temps de réaction offert par chaque menace.
## Lancement (temps simulé, 60 Hz) :
##   Godot --headless --fixed-fps 60 --path . --script res://tests/balance/balance_sim.gd -- [graines] [durée_max_s]
## Sortie : lignes `BAL ...` (tableau lisible) et `BALCSV ...` (par partie).
## Pilotes : passif (aucune entrée), lent (réaction 0,9 s), vif (réaction 0,45 s),
## circulaire (virage serré permanent : l'exploit connu depuis la Phase 5).

const SCENE := "res://scenes/gameplay/survival_level.tscn"

var seeds: int = 6
var max_time: float = 240.0
var policies: Array[String] = ["passif", "circulaire", "lent", "vif"]
## Variantes de réglage testées sans modifier les fichiers : `aam.turn_rate_degrees=75`,
## `sam.max_speed=55`, `drone.max_speed=34`, `curve.interval_scale=0.8`, `curve.cap_bonus=1`,
## `health.max_resistance=100`. Appliquées en mémoire seulement.
const PROFILE_PATHS: Dictionary = {
	"aam": "res://resources/enemies/air_to_air_missile.tres",
	"sam": "res://resources/enemies/surface_to_air_missile.tres",
	"drone": "res://resources/enemies/kamikaze_drone.tres",
}
var policy: String = "passif"
var scene: Node
var _seen: Dictionary = {}       # id menace -> temps simulé de première vue
var _warn: Array[float] = []     # temps de réaction offert (s) par menace
var _warn_by_type: Dictionary = {}
var _hits: int = 0
var _damage_taken: float = 0.0
var _sim: float = 0.0
var _ended: bool = false
var _result: Dictionary = {}
var _dodges: int = 0
var _hit_bins: Dictionary = {}  # politique -> Array[int] impacts par tranche de 30 s
var _logged: Dictionary = {}
## Ressources modifiées, gardées en mémoire : sinon le cache les libère avant la partie.
var _held: Array[Resource] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		seeds = int(args[0])
	if args.size() > 1:
		max_time = float(args[1])
	for i in range(2, args.size()):
		_apply_override(args[i])
	_main.call_deferred()


func _main() -> void:
	var table: Array[String] = []
	var warn_all: Dictionary = {}
	for pol: String in policies:
		var lifes: Array[float] = []
		var avoided: int = 0
		var hits: int = 0
		var levels: Array[int] = []
		var scores: Array[int] = []
		var credits: Array[int] = []
		var cap: int = 0
		for s in seeds:
			var r: Dictionary = await _play(pol, 1000 + s * 17)
			lifes.append(r["time"])
			avoided += int(r["avoided"])
			hits += int(r["hits"])
			levels.append(int(r["level"]))
			scores.append(int(r["score"]))
			credits.append(int(r["credits"]))
			if r["time"] >= max_time - 0.5:
				cap += 1
			print("BALCSV %s,%d,%.1f,%d,%d,%d,%d,%d" % [pol, s, r["time"], r["score"], r["avoided"], r["hits"], r["level"], r["credits"]])
			for k: String in r["warn_by_type"]:
				if not warn_all.has(k):
					warn_all[k] = []
				warn_all[k].append_array(r["warn_by_type"][k])
		lifes.sort()
		var mean: float = 0.0
		for v in lifes:
			mean += v
		mean /= lifes.size()
		table.append("BAL %-10s vie moy %6.1f s  méd %6.1f  min %5.1f  max %6.1f | niveau moy %.1f | score moy %5.0f | crédits moy %5.1f | évités %3d  impacts %3d | plafond %d/%d" % [
			pol, mean, lifes[lifes.size() / 2], lifes[0], lifes[-1], _avg_i(levels), _avg_i(scores), _avg_i(credits), avoided, hits, cap, seeds])
	for line in table:
		print(line)
	for pol: String in _hit_bins:
		print("BALBINS %-10s impacts par tranche de 30 s : %s" % [pol, str(_hit_bins[pol])])
	for k: String in warn_all:
		var a: Array = warn_all[k]
		a.sort()
		print("BALWARN %-14s n=%3d  réaction offerte : min %.2f s  p10 %.2f  méd %.2f  max %.2f" % [k, a.size(), a[0], a[a.size() / 10], a[a.size() / 2], a[-1]])
	quit()


func _bin_hit() -> void:
	if not _hit_bins.has(policy):
		_hit_bins[policy] = []
	var bins: Array = _hit_bins[policy]
	var i: int = int(_sim / 30.0)
	while bins.size() <= i:
		bins.append(0)
	bins[i] += 1


func _apply_override(arg: String) -> void:
	var kv: PackedStringArray = arg.split("=")
	if kv.size() != 2:
		return
	var path: PackedStringArray = kv[0].split(".")
	var value: float = float(kv[1])
	if path[0] == "pols":
		policies.assign(kv[1].split(","))
		return
	if PROFILE_PATHS.has(path[0]):
		var res: Resource = load(PROFILE_PATHS[path[0]])
		_held.append(res)
		res.set(path[1], value)
	elif path[0] == "curve":
		var curve: DifficultyCurve = load("res://resources/gameplay/survival_difficulty.tres")
		_held.append(curve)
		for tier: DifficultyTier in curve.tiers:
			if path[1] == "interval_scale":
				tier.air_to_air_interval *= value
				tier.surface_to_air_interval *= value
				tier.kamikaze_interval *= value
			elif path[1] == "cap_bonus":
				tier.max_active += int(value)
	elif path[0] == "health":
		var rp: Resource = load("res://resources/aircraft/f16_resistance.tres")
		_held.append(rp)
		rp.set(path[1], value)
	print("OVERRIDE ", arg)


func _avg_i(a: Array[int]) -> float:
	var t: float = 0.0
	for v in a:
		t += float(v)
	return t / maxf(a.size(), 1)


## Une partie complète : retourne les métriques.
func _play(pol: String, seed_value: int) -> Dictionary:
	policy = pol
	_seen.clear()
	_warn_by_type.clear()
	_hits = 0
	_damage_taken = 0.0
	_sim = 0.0
	_ended = false
	_result = {}
	_dodges = 0
	scene = (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	scene.threats.set_seed(seed_value)
	scene.director.reset()
	scene.session.start_run()
	scene.threats.threat_spawned.connect(_on_spawned)
	scene.health.damaged.connect(func(a: float, _r: float, _s: Node) -> void:
		_hits += 1
		_damage_taken += a
		_bin_hit())
	scene.session.run_ended.connect(func(r: Dictionary) -> void:
		_ended = true
		_result = r)
	process_frame.connect(_bot_tick)
	while not _ended and _sim < max_time:
		await process_frame
		_sim += get_process_time_step_safe()
	process_frame.disconnect(_bot_tick)
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"boost", &"flares", &"dodge"]:
		Input.action_release(a)
	var res: Dictionary = {}
	if _ended:
		res = _result.duplicate()
	else:
		res = {"time": _sim, "score": scene.session.tracker.score(), "level": scene.director.level(), "avoided": scene.session.missiles_avoided}
	res["time"] = float(res.get("time", _sim))
	res["hits"] = _hits
	res["warn_by_type"] = _warn_by_type.duplicate(true)
	res["credits"] = _credits_for(res["time"])
	scene.free()
	await process_frame
	return res


func get_process_time_step_safe() -> float:
	return 1.0 / 60.0


## Récompense de partie estimée avec le profil d'économie réel.
func _credits_for(t: float) -> int:
	var eco: EconomyProfile = load("res://resources/economy/economy_profile.tres")
	if t < eco.min_run_seconds:
		return 0
	var c: int = 0
	for i in eco.run_tier_min_seconds.size():
		if t >= eco.run_tier_min_seconds[i]:
			c = eco.run_tier_credits[i]
	var extra: int = floori(maxf(t - eco.run_tier_min_seconds[eco.run_tier_min_seconds.size() - 1], 0.0) / eco.long_bonus_step_seconds)
	return mini(c + extra * eco.long_bonus_credits, eco.run_credits_cap)


func _on_spawned(t: Threat, type: ThreatManager.Type) -> void:
	if not _logged.has(type):
		_logged[type] = true
		print("PROFIL type=%d turn=%.0f speed=%.0f cone=%.0f" % [type, t.profile.turn_rate_degrees, t.profile.max_speed, t.profile.lock_cone_degrees])
	_seen[t.get_instance_id()] = _sim
	var a: Node3D = scene.aircraft
	var rel: Vector3 = t.global_position - a.global_position
	var closing: float = maxf(t.velocity.length(), 1.0)
	var key: String = ["air-air", "sol-air", "drone"][type]
	# Temps avant impact en ligne droite (aucune manœuvre du joueur) à l'apparition.
	var tti: float = rel.length() / maxf(closing + _closing_from_player(t), 1.0)
	if not _warn_by_type.has(key):
		_warn_by_type[key] = []
	_warn_by_type[key].append(tti)


func _closing_from_player(t: Threat) -> float:
	var a: PlayerAircraft = scene.aircraft
	var rel: Vector3 = (t.global_position - a.global_position)
	if rel.length() < 0.01:
		return 0.0
	return maxf(a.forward().dot(rel.normalized()), 0.0) * a.profile.forward_speed


# --- Pilotes -----------------------------------------------------------------

func _bot_tick() -> void:
	if scene == null or _ended:
		return
	var a: PlayerAircraft = scene.aircraft
	var stick := Vector2.ZERO
	var want_dodge: bool = false
	var want_flare: bool = false
	match policy:
		"passif":
			pass
		"circulaire":
			stick = Vector2(1.0, 0.0)
		_:
			var delay: float = 0.9 if policy == "lent" else 0.45
			var worst: Threat = null
			var worst_tti: float = 99.0
			for t: Threat in scene.threats.active_threats():
				if _sim - float(_seen.get(t.get_instance_id(), _sim)) < delay:
					continue
				var rel: Vector3 = t.global_position - a.global_position
				var closing: float = maxf(t.velocity.length(), 1.0)
				var tti: float = rel.length() / closing
				if tti < worst_tti:
					worst_tti = tti
					worst = t
			if worst != null and worst_tti < 4.0:
				var rel2: Vector3 = worst.global_position - a.global_position
				var b: Basis = a.flight_basis()
				# Esquive perpendiculaire à la ligne de visée, du côté le plus dégagé.
				var side: float = signf(b.x.dot(rel2)) * -1.0
				if side == 0.0:
					side = 1.0
				var up_pref: float = 0.3 if a.global_position.y < 150.0 else -0.3
				stick = Vector2(side, up_pref).normalized()
				want_flare = worst_tti < 2.2 and worst.profile.heat_seeking
				want_dodge = worst_tti < 0.55
	_apply(stick, want_dodge, want_flare)


func _apply(stick: Vector2, dodge: bool, flare: bool) -> void:
	_set_axis(&"move_right", &"move_left", stick.x)
	_set_axis(&"move_up", &"move_down", stick.y)
	if dodge:
		Input.action_press(&"dodge")
		_dodges += 1
	else:
		Input.action_release(&"dodge")
	if flare:
		Input.action_press(&"flares")
	else:
		Input.action_release(&"flares")


func _set_axis(pos: StringName, neg: StringName, v: float) -> void:
	if v > 0.0:
		Input.action_press(pos, v)
		Input.action_release(neg)
	elif v < 0.0:
		Input.action_press(neg, -v)
		Input.action_release(pos)
	else:
		Input.action_release(pos)
		Input.action_release(neg)
