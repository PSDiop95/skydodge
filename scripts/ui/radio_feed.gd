class_name RadioFeed
extends Control
## Radio de Vega : messages courts, un à la fois, écrits lettre à lettre.
## La file est bornée : un message périmé ne s'affiche jamais longtemps après.

const LETTER := 0.022
const HOLD := 2.6
const MAX_QUEUE := 3
const WIDTH := 560.0

var current := ""
var _queue: Array[String] = []
var _age := 0.0
var _frame := UiKit.box(Color("#071a2ee0"), 20, UiKit.LINE, 2)
var _text := UiKit.label("", 26, UiKit.TEXT)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -WIDTH - 44.0
	offset_right = -44.0
	offset_top = 194.0
	offset_bottom = 330.0
	add_child(_text)
	_text.position = Vector2(112, 44)
	_text.size = Vector2(WIDTH - 132, 84)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	visible = false


func say(text: String) -> void:
	if text == "" or text == current or _queue.has(text):
		return
	if _queue.size() >= MAX_QUEUE:
		_queue.pop_front()
	_queue.append(text)
	if current == "":
		_next()


## Message urgent : remplace ce qui est affiché et vide la file.
func interrupt(text: String) -> void:
	_queue.clear()
	current = ""
	say(text)


func clear() -> void:
	_queue.clear()
	current = ""
	visible = false


func _next() -> void:
	current = _queue.pop_front() if not _queue.is_empty() else ""
	visible = current != ""
	_age = 0.0
	if visible:
		_text.text = current
		_text.visible_characters = 0
		# Le cadre suit la longueur du message (jusqu'à trois lignes).
		var block := UiKit.font().get_multiline_string_size(current, HORIZONTAL_ALIGNMENT_LEFT, _text.size.x, 26)
		offset_bottom = offset_top + 64.0 + maxf(block.y, 76.0)
		AudioCue.play(&"radio")


func _process(delta: float) -> void:
	if current == "":
		return
	_age += delta
	_text.visible_characters = int(_age / LETTER)
	var duration := current.length() * LETTER + HOLD
	modulate.a = clampf(minf(_age / 0.15, (duration - _age) / 0.3), 0.0, 1.0)
	queue_redraw()
	if _age >= duration:
		_next()


func _draw() -> void:
	draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	# Voix : cinq barres animées tant que le texte s'écrit.
	var talking := _text.visible_characters < current.length()
	for i: int in 5:
		var h := 14.0 + (34.0 * absf(sin(_age * 11.0 + i * 1.4)) if talking else 0.0)
		draw_rect(Rect2(28 + i * 13.0, size.y * 0.5 - h * 0.5, 7, h), UiKit.CYAN)
	draw_string(UiKit.font("title"), Vector2(112, 34), "VEGA", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, UiKit.CYAN)
