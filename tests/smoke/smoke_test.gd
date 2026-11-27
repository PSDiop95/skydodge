extends SceneTree
## Smoke test headless. Lancement :
##   Godot --headless --path . --script res://tests/smoke/smoke_test.gd
## Code de sortie 0 = succès, 1 = au moins un échec.

const BOOT_SCENE: String = "res://scenes/main/boot.tscn"

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_project_settings()
	await _check_boot_scene()
	_check_game_manager()
	print("SMOKE: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _check_project_settings() -> void:
	_expect(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "mobile",
		"renderer = mobile")
	_expect(ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_LANDSCAPE,
		"orientation = paysage")
	_expect(ProjectSettings.get_setting("application/run/main_scene") == BOOT_SCENE,
		"scène principale = boot.tscn")
	_expect(Engine.get_version_info().major == 4 and Engine.get_version_info().minor == 7,
		"Godot 4.7.x")


func _check_boot_scene() -> void:
	var packed: PackedScene = load(BOOT_SCENE)
	_expect(packed != null, "boot.tscn se charge")
	if packed == null:
		return
	var boot: Node = packed.instantiate()
	root.add_child(boot)
	await process_frame
	await process_frame
	var info: Label = boot.get_node_or_null("%InfoLabel")
	_expect(info != null and info.text.contains("état BOOT"), "boot affiche l'état")
	boot.queue_free()
	await process_frame


func _check_game_manager() -> void:
	var gm: Node = root.get_node_or_null("GameManager")
	_expect(gm != null, "autoload GameManager présent")
	if gm == null:
		return
	var events: Array = []
	var on_change := func(prev: int, cur: int) -> void: events.append([prev, cur])
	gm.state_changed.connect(on_change)
	_expect(gm.current_state == gm.State.BOOT, "état initial BOOT")
	_expect(not gm.change_state(gm.State.PLAYING), "BOOT -> PLAYING refusé")
	_expect(gm.change_state(gm.State.MAIN_MENU), "BOOT -> MAIN_MENU")
	_expect(gm.change_state(gm.State.PLAYING), "MAIN_MENU -> PLAYING")
	gm.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_expect(gm.current_state == gm.State.PAUSED and paused, "interruption -> PAUSED + arbre en pause")
	_expect(gm.change_state(gm.State.PLAYING) and not paused, "PAUSED -> PLAYING relance l'arbre")
	_expect(events.size() == 4, "signal state_changed émis à chaque transition (%d)" % events.size())
	gm.state_changed.disconnect(on_change)
