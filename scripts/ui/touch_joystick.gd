class_name TouchJoystick
extends Control
## Joystick virtuel flottant : la base apparaît sous le doigt dans la zone du contrôle
## (moitié gauche de l'écran). Multitouch : suit uniquement l'index de son doigt.
## `output` : -1..1, X+ = droite, Y+ = monter (axe écran inversé).

signal output_changed(value: Vector2)

## Rayon de débattement du stick, en pixels de l'interface (référence 1920×1080).
@export var radius: float = 150.0
@export_range(0.0, 0.5, 0.01) var dead_zone: float = 0.08
@export var invert_y: bool = false
@export var base_color: Color = Color(1, 1, 1, 0.18)
@export var knob_color: Color = Color(1, 1, 1, 0.55)
## Position de repos de la base, relative au contrôle (0..1).
@export var rest_anchor: Vector2 = Vector2(0.35, 0.65)

var output: Vector2 = Vector2.ZERO
var _touch_index: int = -1
var _base: Vector2
var _knob: Vector2


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reset_visual()
	resized.connect(_reset_visual)


func is_active() -> bool:
	return _touch_index != -1


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var local: Vector2 = _to_local(touch.position)
		if touch.pressed and _touch_index == -1 and Rect2(Vector2.ZERO, size).has_point(local):
			_touch_index = touch.index
			_base = local
			_update_knob(local)
			get_viewport().set_input_as_handled()
		elif not touch.pressed and touch.index == _touch_index:
			release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update_knob(_to_local(drag.position))
			get_viewport().set_input_as_handled()


## Relâche le stick (fin de toucher, pause, perte de focus).
func release() -> void:
	_touch_index = -1
	_reset_visual()
	_set_output(Vector2.ZERO)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release()


func _update_knob(local: Vector2) -> void:
	var offset: Vector2 = (local - _base).limit_length(radius)
	_knob = _base + offset
	var v: Vector2 = offset / radius
	var length: float = v.length()
	if length < dead_zone:
		v = Vector2.ZERO
	else:
		# Remappe [dead_zone, 1] -> [0, 1] pour garder une réponse continue.
		v = v / length * ((length - dead_zone) / (1.0 - dead_zone))
	_set_output(Vector2(v.x, v.y if invert_y else -v.y))
	queue_redraw()


func _set_output(value: Vector2) -> void:
	if value != output:
		output = value
		output_changed.emit(value)


func _reset_visual() -> void:
	_base = size * rest_anchor
	_knob = _base
	queue_redraw()


## Zone dessinée courante (base du stick), en coordonnées globales du canevas.
func visual_rect() -> Rect2:
	return Rect2(get_global_rect().position + _base - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


func _to_local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _draw() -> void:
	draw_circle(_base, radius, base_color)
	draw_arc(_base, radius, 0.0, TAU, 48, Color(knob_color, 0.4), 3.0, true)
	draw_circle(_knob, radius * 0.42, knob_color if is_active() else Color(knob_color, 0.3))
