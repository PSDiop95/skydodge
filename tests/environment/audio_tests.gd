extends SceneTree
## Tests headless d'AudioManager : bus, réglages, boucles, anti-saturation, priorité des alertes.
## Lancement : Godot --headless --path . --script res://tests/environment/audio_tests.gd

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var am: Node = root.get_node("AudioManager")
	_test_buses_and_settings(am)
	await _test_loops(am)
	await _test_antisaturation(am)
	_test_assets()
	print("AUDIO: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _test_buses_and_settings(am: Node) -> void:
	for b: StringName in AudioManager.BUSES:
		_expect(AudioServer.get_bus_index(b) != -1, "bus %s créé" % b)
	am.set_volume(&"Music", 0.25)
	_expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music"))), 0.25), "volume musique indépendant (0,25)")
	_expect(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"SFX"))), am.volume(&"SFX")), "les autres bus ne bougent pas")
	am.set_muted(&"Ambience", true)
	_expect(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Ambience")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "désactivation d'un seul bus")
	am.set_volume(&"SFX", 7.0)
	_expect(am.volume(&"SFX") == 1.0, "volume borné à 1")
	am.save_settings()
	am.set_volume(&"Music", 0.9)
	am.set_muted(&"Ambience", false)
	am.load_settings()
	_expect(is_equal_approx(am.volume(&"Music"), 0.25) and am.is_muted(&"Ambience"), "réglages persistés et rechargés")
	am.set_muted(&"Ambience", false)
	am.set_volume(&"Music", 0.6)
	am.save_settings()


func _test_loops(am: Node) -> void:
	am.set_gameplay_active(true)
	await process_frame
	_expect(am.is_engine_playing() and am.is_ambience_playing(), "moteur et ambiance en boucle pendant la partie")
	var w: AudioStreamWAV = load(AudioManager.ENGINE_PATH)
	am._loop(AudioManager.ENGINE_PATH)
	_expect(w.loop_mode == AudioStreamWAV.LOOP_FORWARD and w.loop_end > 1000, "boucle moteur configurée")
	am.set_engine_boost(true)
	for i in 30:
		await process_frame
	var boosted: float = am.engine_pitch()
	am.set_engine_boost(false)
	for i in 60:
		await process_frame
	_expect(boosted > 1.1 and am.engine_pitch() < boosted, "hauteur du moteur monte au boost puis redescend (%.2f)" % boosted)
	am.play_music(&"menu", 0.1)
	_expect(am.current_music() == &"menu", "musique de menu lancée")
	am.play_music(&"gameplay", 0.1)
	_expect(am.current_music() == &"gameplay", "changement de musique")
	am.set_gameplay_active(false)
	_expect(not am.is_engine_playing() and not am.is_ambience_playing(), "arrêt propre moteur/ambiance")
	am.play_music(&"", 0.1)


func _test_antisaturation(am: Node) -> void:
	await create_timer(1.1).timeout
	_expect(am.play_sfx(&"explosion"), "premier effet accepté")
	_expect(not am.play_sfx(&"explosion"), "répétition immédiate refusée (intervalle minimal)")
	_expect(not am.play_sfx(&"inconnu"), "effet inconnu refusé sans erreur")
	# Rafale : jamais plus que la polyphonie, quel que soit le nombre de demandes.
	var keys: Array = [&"boost", &"flare", &"dodge", &"refused", &"impact", &"collect", &"reward", &"ui_click", &"ui_back", &"explosion"]
	for k: StringName in keys:
		am.play_sfx(k)
	_expect(am.active_sfx_count() <= AudioManager.SFX_POLYPHONY, "polyphonie bornée (%d ≤ %d)" % [am.active_sfx_count(), AudioManager.SFX_POLYPHONY])
	# Saturation totale : une alerte passe quand même.
	await create_timer(1.0).timeout
	for p: AudioStreamPlayer in am._sfx_players:
		p.stream = load("res://assets/audio/sfx/destroyed.wav")
		p.play()
	_expect(am.active_sfx_count() == AudioManager.SFX_POLYPHONY, "banc : tous les lecteurs occupés")
	_expect(not am.play_sfx(&"collect"), "effet ordinaire refusé quand tout est occupé")
	_expect(am.play_sfx(&"missile_alert"), "alerte missile prioritaire acceptée malgré la saturation")


func _test_assets() -> void:
	var missing: Array[String] = []
	for k: StringName in AudioManager.SFX:
		if not ResourceLoader.exists(AudioManager.SFX[k]["path"]):
			missing.append(String(k))
	for k: StringName in AudioManager.MUSIC:
		if not ResourceLoader.exists(AudioManager.MUSIC[k]):
			missing.append(String(k))
	_expect(missing.is_empty(), "tous les fichiers audio référencés existent %s" % [missing])
