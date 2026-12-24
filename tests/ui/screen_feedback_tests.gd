extends SceneTree
## Tests headless de ScreenFeedback : liseré de dégâts, avion endommagé, traits de vitesse,
## alertes, bandeau de niveau, fondu d'entrée, coût nul au repos.
## Lancement : Godot --headless --path . --script res://tests/ui/screen_feedback_tests.gd

const LEVEL_SHOWN_MAX: float = 1.6
const AAM := "res://scenes/enemies/air_to_air_missile.tscn"
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_pure()
	await _test_signals()
	print("FEEDBACK: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _test_pure() -> void:
	_expect(ScreenFeedback.vignette_strength(0.0, false, 3.0) == 0.0, "repos : aucun liseré")
	_expect(ScreenFeedback.vignette_strength(1.0, false, 0.0) == 1.0, "impact : liseré maximal")
	_expect(ScreenFeedback.vignette_strength(0.0, true, 0.0) > 0.1, "avion endommagé : pulsation permanente")
	var lo: float = 1.0
	var hi: float = 0.0
	for i in 100:
		var v: float = ScreenFeedback.vignette_strength(0.0, true, i * 0.02)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	_expect(hi - lo > 0.15 and hi < 0.3, "la pulsation varie (%.2f–%.2f) sans masquer l'écran" % [lo, hi])


func _test_signals() -> void:
	var scene: Node = (load("res://scenes/gameplay/survival_level.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	var fb: ScreenFeedback = scene.feedback
	var health: AircraftHealth = scene.health
	var boost: BoostController = scene.boost
	var manager: ThreatManager = scene.threats
	var director: ThreatDirector = scene.director
	fb.set_process(false)  # pas de _process automatique : le test avance le temps lui-même
	_expect(fb.fade_left > 0.0 and fb.get_child(-1).visible, "début de partie : fondu d'entrée")
	_expect(fb.get_child(0).visible and fb.get_child(1).visible, "début de partie : calques dessinés à vide (préchauffage des shaders)")
	await process_frame
	fb._process(1.0)
	_expect(fb.fade_left == 0.0 and not fb.get_child(-1).visible, "fondu terminé : plus d'écran noir")
	_expect(not fb.get_child(0).visible and not fb.get_child(1).visible, "au repos : calques plein écran cachés (coût nul)")
	health.damaged.emit(10.0, 0.0, null)
	fb._process(0.01)
	_expect(fb.damage_flash > 0.9 and fb.get_child(0).visible, "impact : liseré affiché")
	fb._process(1.0)
	_expect(fb.damage_flash == 0.0 and not fb.get_child(0).visible, "le liseré s'éteint en moins d'1 s")
	health.state_changed.emit(AircraftHealth.State.NORMAL, AircraftHealth.State.DAMAGED)
	fb._process(0.3)
	_expect(fb.danger_active and fb.get_child(0).visible, "avion endommagé : liseré pulsé")
	_expect(not fb.get_child(1).visible, "avion endommagé : le calque coûteux des traits de vitesse reste caché")
	health.state_changed.emit(AircraftHealth.State.DAMAGED, AircraftHealth.State.NORMAL)
	fb._process(0.3)
	_expect(not fb.danger_active and not fb.get_child(0).visible, "retour à la normale : liseré éteint")
	boost.active = true
	for i in 30:
		fb._process(0.05)
	_expect(fb.speed_amount > 0.9 and fb.get_child(1).visible, "boost : traits de vitesse")
	boost.active = false
	for i in 60:
		fb._process(0.05)
	_expect(fb.speed_amount == 0.0 and not fb.get_child(1).visible, "fin du boost : traits éteints")
	var aam: Threat = (load(AAM) as PackedScene).instantiate()
	manager.threat_spawned.emit(aam, ThreatManager.Type.AIR_TO_AIR)
	fb._process(0.05)
	_expect(fb.alert_label.text == "ALERTE MISSILE" and fb.alert_left > 1.0, "apparition d'un missile : alerte")
	manager.threat_spawned.emit(aam, ThreatManager.Type.KAMIKAZE)
	_expect(fb.alert_label.text == "ALERTE DRONE", "apparition d'un drone : alerte drone")
	fb._process(2.0)
	_expect(fb.alert_left == 0.0 and not fb.alert_label.visible, "l'alerte disparaît d'elle-même")
	aam.free()
	director.elapsed = 31.0  # palier 2 (début à 30 s)
	fb._process(0.05)
	_expect(fb.level_label.text == "NIVEAU 2" and fb.level_left > 1.0, "nouveau palier : bandeau NIVEAU 2")
	fb._process(0.05)
	_expect(fb.level_left < LEVEL_SHOWN_MAX, "le bandeau ne se relance pas à chaque image")
	director.elapsed = 0.0
	fb.reset()
	_expect(not fb.get_child(0).visible and not fb.get_child(1).visible, "relance : aucun préchauffage répété")
	_expect(fb.level_left == 0.0, "nouvelle partie : bandeau remis à zéro")
	scene.free()
