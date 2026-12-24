extends CanvasLayer
## Charge et conserve uniquement les ressources du trajet menu / hangar / vol.
## Aucun nœud de partie n’est conservé entre deux scènes.
const HANGAR := "res://scenes/hangar/hangar.tscn"
const FLIGHT := "res://scenes/gameplay/survival_level.tscn"
const KIT := "res://assets/environments/ocean/ocean_kit.glb"
const PATHS := [HANGAR, FLIGHT, KIT,
	"res://assets/audio/music/gameplay_loop.wav", "res://assets/audio/music/stealth_loop.wav",
	"res://assets/audio/music/danger_loop.wav", "res://assets/audio/sfx/engine_loop.wav",
	"res://assets/audio/ambience/ocean_wind_loop.wav", "res://assets/ui/canvas_ui_screen_feedback.gdshader",
	"res://assets/ui/canvas_ui_screen_damage.gdshader"]
var _cache: Dictionary = {}
var _pending: Array[String] = []
var _destination := ""
var _cover: ColorRect
var _bar: ColorRect
var _shown_frames := 0


func _ready() -> void:
	layer = 30
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	for path: String in PATHS:
		if ResourceLoader.load_threaded_request(path) == OK:
			_pending.append(path)
	set_process(true)


func is_covered() -> bool:
	return _cover != null and _cover.visible


func go(path: String) -> void:
	if not _destination.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(path)
		return
	_destination = path
	_shown_frames = 0
	if not _cover:
		_make_cover()
	_cover.show()
	set_process(true)


func _make_cover() -> void:
	_cover = ColorRect.new()
	_cover.color = Color("#061328")
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	label.text = "SKY DODGE"
	label.add_theme_font_override("font", UiKit.font("title"))
	label.add_theme_font_size_override("font_size", 64)
	_cover.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar = ColorRect.new()
	_bar.color = Color("#ffbf56")
	_cover.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.position.y += 72


func _process(_dt: float) -> void:
	for i in range(_pending.size()-1,-1,-1):
		var path := _pending[i]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.remove_at(i)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_cache[path] = ResourceLoader.load_threaded_get(path)
	if _destination.is_empty():
		set_process(not _pending.is_empty())
		return
	_shown_frames += 1
	var ready := not _pending.has(_destination) and (_destination != FLIGHT or _pending.is_empty())
	_bar.size = Vector2(ready_bar_width(ready), 6)
	_bar.position.x = (_cover.size.x - _bar.size.x) * 0.5
	if not ready or _shown_frames < 2:
		return
	set_process(false)
	var packed := _cache.get(_destination) as PackedScene
	var err: Error
	if packed:
		# Séparer le coût de construction des nœuds du premier rendu 3D.
		var next := packed.instantiate()
		_bar.size.x = 398.0
		_bar.position.x = (_cover.size.x - _bar.size.x) * 0.5
		await RenderingServer.frame_post_draw
		err = get_tree().change_scene_to_node(next)
		if err != OK and is_instance_valid(next):
			next.free()
	else:
		err = get_tree().change_scene_to_file(_destination)
	if err == OK:
		await get_tree().scene_changed
		await RenderingServer.frame_post_draw
		if _destination == FLIGHT:
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
	else:
		push_error("Transition impossible vers " + _destination)
	_cover.hide()
	_destination = ""
	set_process(not _pending.is_empty())


func ready_bar_width(ready: bool) -> float:
	return 320.0 if ready else 320.0 * (1.0 - float(_pending.size()) / PATHS.size())
