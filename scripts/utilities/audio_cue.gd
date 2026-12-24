class_name AudioCue
extends RefCounted
## Accès sûr à l'autoload AudioManager : sans effet (et sans erreur) s'il est absent,
## par exemple dans les tests headless chargés avant l'enregistrement des autoloads.

static func _manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("AudioManager") if tree else null


static func play(key: StringName, pitch: float = 1.0) -> void:
	var m: Node = _manager()
	if m:
		m.play_sfx(key, pitch)


static func music(key: StringName, fade: float = 1.0) -> void:
	var m: Node = _manager()
	if m:
		m.play_music(key, fade)


static func gameplay(active: bool) -> void:
	var m: Node = _manager()
	if m:
		m.set_gameplay_active(active)


static func engine_boost(boosting: bool) -> void:
	var m: Node = _manager()
	if m:
		m.set_engine_boost(boosting)


static func volume(bus: StringName) -> float:
	var m: Node = _manager()
	return m.volume(bus) if m else 1.0


static func set_volume(bus: StringName, value: float) -> void:
	var m: Node = _manager()
	if m:
		m.set_volume(bus, value)


static func save_volumes() -> void:
	var m: Node = _manager()
	if m:
		m.save_settings()
