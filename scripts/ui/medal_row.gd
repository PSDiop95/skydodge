class_name MedalRow
extends Control
## Les trois médailles d'une opération, révélées une à une aux résultats.

const DELAY := 0.55
const STEP := 0.4
const POP := 0.3

var _mission: MissionDefinition
var _won := 0
var _fresh := 0
var _age := 0.0
var _heard := 0


func _init() -> void:
	custom_minimum_size.y = 128
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func present(mission: MissionDefinition, won: int, fresh: int) -> void:
	_mission = mission
	_won = won
	_fresh = fresh
	_age = 0.0
	_heard = 0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		set_process(false)
		return
	_age += delta
	for i: int in 3:
		var due := DELAY + STEP * i
		if _won & (1 << i) and not _heard & (1 << i) and _age >= due:
			_heard |= 1 << i
			AudioCue.play(&"medal", 1.0 + 0.13 * i)
			Haptics.pulse(30)
	queue_redraw()
	if _age > DELAY + STEP * 3 + POP:
		set_process(false)


func _draw() -> void:
	if _mission == null:
		return
	for i: int in 3:
		var bit := 1 << i
		var at := Vector2(size.x * (0.2 + 0.3 * i), 46)
		var t := clampf((_age - DELAY - STEP * i) / POP, 0.0, 1.0)
		var won: bool = _won & bit != 0 and t > 0.0
		var scale_up := 1.0 + 0.9 * (1.0 - t) * (1.0 - t) if won else 1.0
		if won and t < 1.0:
			draw_arc(at, 42 + 46 * t, 0, TAU, 32, Color(UiKit.GOLD, 1.0 - t), 5.0, true)
		UiKit.draw_medal(self, at, 40.0 * scale_up, won)
		var tint := UiKit.TEXT if won else Color("#6d879d")
		var text := _mission.medal_label(bit as MissionDefinition.Medal) + ("  +" if _fresh & bit else "")
		draw_string(UiKit.font("strong"), Vector2(at.x - 160, 118), text, HORIZONTAL_ALIGNMENT_CENTER, 320, 25, tint)
