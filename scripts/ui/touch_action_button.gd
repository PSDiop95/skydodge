class_name TouchActionButton
extends Control
## Bouton tactile rond multitouch. Presse/relâche l'action d'InputMap `action`
## pour que les systèmes de gameplay lisent clavier et tactile de la même façon.
## La zone tactile est le rectangle du contrôle (plus large que le cercle dessiné).

signal pressed
signal released

@export var action: StringName
@export var label: String = ""
@export var color: Color = Color(1, 1, 1, 0.3)
@export var pressed_color: Color = Color(1, 0.75, 0.2, 0.75)
@export var font_size: int = 34

var is_pressed: bool = false
var _touch_index: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * touch.position
		if touch.pressed and _touch_index == -1 and Rect2(Vector2.ZERO, size).has_point(local):
			_touch_index = touch.index
			_set_pressed(true)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			release()
			get_viewport().set_input_as_handled()


func release() -> void:
	_touch_index = -1
	_set_pressed(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release()


func _set_pressed(value: bool) -> void:
	if value == is_pressed:
		return
	is_pressed = value
	if action != &"" and InputMap.has_action(action):
		if value:
			Input.action_press(action)
		else:
			Input.action_release(action)
	if value:
		pressed.emit()
	else:
		released.emit()
	queue_redraw()


func _draw() -> void:
	var r: float = minf(size.x, size.y) * 0.5
	var c: Vector2 = size * 0.5
	draw_circle(c, r * (0.92 if is_pressed else 1.0), pressed_color if is_pressed else color)
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.6), 3.0, true)
	if label != "":
		var font: Font = get_theme_default_font()
		var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		draw_string(font, c + Vector2(-text_size.x * 0.5, font_size * 0.35), label,
			HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color.WHITE)
