class_name TouchActionButton
extends Control
## Bouton tactile rond multitouch. Presse/relâche l'action d'InputMap `action`
## pour que les systèmes de gameplay lisent clavier et tactile de la même façon.
## La zone tactile est le rectangle du contrôle (plus large que le cercle dessiné).

signal pressed
signal released

@export var action: StringName
@export var label: String = ""
@export var color: Color = Color(0.02, 0.09, 0.18, 0.66)
@export var pressed_color: Color = Color(1, 0.75, 0.2, 0.75)
@export var font_size: int = 34

@export var progress_color: Color = Color(0.35, 0.9, 1.0, 0.95)
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var refused_color: Color = Color(1.0, 0.25, 0.2, 0.9)

var is_pressed: bool = false
## Mécanique disponible. Indisponible : bouton grisé (il reste pressable pour
## que le refus soit signalé par un retour visuel et sonore).
var available: bool = true:
	set(value):
		if value != available:
			available = value
			queue_redraw()
## Anneau de progression 0..1 (jauge, recharge, cooldown). < 0 = aucun anneau.
var progress: float = -1.0:
	set(value):
		# Redessin seulement si le changement est visible (1/100 de tour).
		if absf(value - progress) >= 0.01 or (value < 0.0) != (progress < 0.0):
			progress = value
			queue_redraw()
## Petit texte affiché sous le libellé (ex. quantité de leurres).
var badge: String = "":
	set(value):
		if value != badge:
			badge = value
			queue_redraw()

var _touch_index: int = -1
var _flash_left: float = 0.0
var _flash_tint: Color = Color.WHITE

const FLASH_DURATION: float = 0.25


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


## Retour visuel bref : activation réussie (`refused = false`) ou refusée.
func flash(refused: bool = false) -> void:
	_flash_tint = refused_color if refused else flash_color
	_flash_left = FLASH_DURATION
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash_left = 0.0
		set_process(false)
	queue_redraw()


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
	var dim: float = 1.0 if available else 0.4
	var fill: Color = pressed_color if is_pressed else color
	draw_circle(c, r * (0.92 if is_pressed else 1.0), Color(fill, fill.a * dim))
	if _flash_left > 0.0:
		var f: float = _flash_left / FLASH_DURATION
		draw_circle(c, r * (1.0 + 0.12 * (1.0 - f)), Color(_flash_tint, _flash_tint.a * f * 0.5))
	draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.6 * dim), 3.0, true)
	if progress >= 0.0:
		var ring: Color = progress_color if available else Color(0.8, 0.8, 0.8, 0.7)
		draw_arc(c, r - 9.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48, ring, 10.0, true)
	_draw_icon(c + Vector2(0, -r * 0.4), r * 0.27, Color(1, 1, 1, 0.45 + 0.55 * dim))
	var font: Font = UiKit.font("strong")
	var text_color := Color(1, 1, 1, 0.5 + 0.5 * dim)
	if label != "":
		var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var y: float = (r * 0.28 if action != &"" else font_size * 0.35)
		draw_string(font, c + Vector2(-text_size.x * 0.5, y), label,
			HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, text_color)
	if badge != "":
		var bs: int = int(font_size * 1.1)
		var bsize: Vector2 = font.get_string_size(badge, HORIZONTAL_ALIGNMENT_CENTER, -1, bs)
		draw_string(font, c + Vector2(-bsize.x * 0.5, r * 0.34 + bs * 0.9), badge,
			HORIZONTAL_ALIGNMENT_CENTER, -1, bs, text_color)


## Pictogramme de l'action : reconnaissable sans lire.
func _draw_icon(at: Vector2, s: float, tint: Color) -> void:
	match action:
		&"boost":
			for i: int in 3:
				var y := s * (0.75 - 0.62 * i)
				draw_polyline(PackedVector2Array([at + Vector2(-s * 0.8, y), at + Vector2(0, y - s * 0.7), at + Vector2(s * 0.8, y)]),
					Color(tint, tint.a * (0.4 + 0.3 * i)), s * 0.24, true)
		&"flares":
			for i: int in 8:
				var ray := Vector2.from_angle(TAU * i / 8.0)
				draw_line(at + ray * s * 0.42, at + ray * s * (1.0 if i % 2 == 0 else 0.72), Color(tint, tint.a), s * 0.17, true)
			draw_circle(at, s * 0.26, tint)
		&"dodge":
			draw_arc(at, s * 0.78, -PI * 0.95, PI * 0.45, 24, tint, s * 0.2, true)
			var tip := at + Vector2.from_angle(PI * 0.45) * s * 0.78
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.55, 0), tip + Vector2(s * 0.2, -s * 0.45), tip + Vector2(s * 0.15, s * 0.45)]), tint)
			draw_circle(at, s * 0.2, tint)
