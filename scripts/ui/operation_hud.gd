class_name OperationHud
extends Control
## Affichage d'une opération : état de discrétion, viseur, optique, progression de
## l'écoute ou de la filature, confirmation. Lecture seule.

const STATUS_AT := Vector2(272, 126)

var op: IslandOperation


func bind(operation: IslandOperation) -> void:
	op = operation
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if op == null or op.session.mission_tracker == null:
		return
	_draw_status()
	if op.camera.optical_zoom > 1:
		_draw_optics()
	_draw_reticle()
	if op.session.mission.is_shadowing() and op.session.mission_tracker.stage == 0:
		_draw_shadowing()
	if op.confirmation > 0:
		_draw_confirmation()


func _text(at: Vector2, text: String, font_size: int, color: Color, kind: String = "strong",
		width: float = -1.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := UiKit.font(kind)
	draw_string_outline(font, at, text, align, width, font_size, 9, Color(0.01, 0.04, 0.09, 0.8))
	draw_string(font, at, text, align, width, font_size, color)


func _draw_status() -> void:
	var watch := op.watch
	var altitude := op.pilot.global_position.y
	var tint := UiKit.RED if watch.detected else (UiKit.MINT if watch.masked else UiKit.GOLD)
	_text(STATUS_AT + Vector2(0, 34), watch.status(), 36, tint, "title")
	_text(STATUS_AT + Vector2(0, 76), "ALT  %d m" % roundi(altitude), 30, UiKit.TEXT)
	if op.radar_on and not watch.detected:
		var ceiling := op.grid.ceiling_at(op.pilot.global_position)
		var safe := altitude < ceiling
		_text(STATUS_AT + Vector2(0, 112), "PLAFOND SÛR  %d m" % roundi(ceiling), 25, UiKit.MINT if safe else UiKit.GOLD)
	elif not op.radar_on and op.courier == null:
		_text(STATUS_AT + Vector2(0, 112), "RADAR HORS SERVICE", 25, UiKit.MINT)
	if op.trail:
		var y := 152.0
		for i: int in op.trail.points.size():
			var at := STATUS_AT + Vector2(9 + i * 25.0, y)
			var diamond := PackedVector2Array([at + Vector2(0, -10), at + Vector2(8, 0), at + Vector2(0, 10), at + Vector2(-8, 0)])
			draw_colored_polygon(diamond, UiKit.CYAN if i < op.trail.count else Color("#0a2238cc"))
			diamond.append(diamond[0])
			draw_polyline(diamond, Color("#42e5ff99"), 2.0, true)


func _draw_optics() -> void:
	var axis := op.pilot.flight_basis().inverse() * op.pilot.global_position.direction_to(op.target)
	var steering := Vector2(axis.x, -axis.y) / sin(deg_to_rad(op.session.mission.aim_degrees))
	var middle := size * 0.5
	var cue := middle + steering.limit_length(1.55) * 75
	draw_arc(middle, 75, 0, TAU, 48, Color(1, 1, 1, 0.55), 2, true)
	draw_circle(cue, 10, UiKit.INK)
	draw_circle(cue, 7, UiKit.GOLD if steering.length() > 1 else UiKit.MINT)
	var extent := size * Vector2(0.21, 0.27)
	for corner: Vector2 in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
		var point := middle + extent * corner
		draw_line(point, point - Vector2(corner.x * 52, 0), Color.WHITE, 4)
		draw_line(point, point - Vector2(0, corner.y * 52), Color.WHITE, 4)


func _draw_reticle() -> void:
	var returning := op.session.mission_tracker.stage == 1
	var pilot := op.pilot
	var goal := Vector3(0, pilot.global_position.y, 0) if returning else op.target
	var tint := UiKit.MINT if returning or op.focus >= 1 else UiKit.GOLD
	var p := op.camera.unproject_position(goal)
	var in_view := op.camera.is_position_in_frustum(goal)
	if in_view and p.y >= 180 and p.y <= size.y - 210:
		draw_arc(p, 48, 0, TAU, 48, UiKit.INK, 8, true)
		draw_arc(p, 48, 0, TAU, 48, tint, 3, true)
		if not returning and op.focus > 0:
			draw_arc(p, 57, -PI / 2, TAU * op.focus - PI / 2, 48, UiKit.MINT, 7, true)
		_text(p + Vector2(-100, 88), "%d m" % roundi(pilot.global_position.distance_to(goal)), 24, tint, "strong", 200, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var local := pilot.flight_basis().inverse() * (goal - pilot.global_position)
	var side := 1 if local.x >= 0 else -1
	var direction := Vector2(side, 0)
	var above := p.y < 180
	if in_view or (local.z < 0 and absf(local.y) > absf(local.x)):
		direction = Vector2(0, -1 if above else 1)
	p = size * Vector2(0.5 + side * 0.31, 0.45)
	var edge := direction.orthogonal() * 23
	draw_colored_polygon([p - edge, p + direction * 40, p + edge], tint)


func _draw_shadowing() -> void:
	var mission := op.session.mission
	var origin := Vector2(size.x * 0.55 - 250, size.y - 176)
	var distance := op.pilot.global_position.distance_to(op.target)
	var good := false
	var hint := ""
	if op.courier:
		good = op.courier.is_shadowed_by(op.pilot.global_position, mission.tail_min, mission.tail_max)
		if distance < mission.tail_min:
			hint = "TROP PRÈS"
		elif distance > mission.tail_max:
			hint = "RAPPROCHEZ-VOUS"
		else:
			hint = "FILATURE EN COURS" if good else "PASSEZ DERRIÈRE LUI"
	else:
		good = distance <= mission.action_range
		hint = "ÉCOUTE EN COURS" if good else "APPROCHEZ À %d m" % roundi(mission.action_range)
	draw_rect(Rect2(origin, Vector2(500, 94)), Color("#06182bd9"))
	_text(origin + Vector2(22, 40), hint, 29, UiKit.MINT if good else UiKit.GOLD)
	_text(origin + Vector2(300, 40), "%d m" % roundi(distance), 29, UiKit.TEXT, "strong", 178, HORIZONTAL_ALIGNMENT_RIGHT)
	# Spectre audio : les barres se remplissent avec la transmission.
	var bars := 38
	for i: int in bars:
		var level := 0.35 + 0.65 * absf(sin(i * 1.7) * cos(i * 0.6 + (op.session.tracker.time * 6.0 if good else 0.0)))
		var h := 26.0 * level
		var x := origin.x + 22 + i * 12.0
		draw_rect(Rect2(x, origin.y + 82 - h, 8, h), UiKit.MINT if float(i) / bars < op.focus else Color("#2c5674"))


func _draw_confirmation() -> void:
	var origin := Vector2(size.x * 0.5 - 340, size.y * 0.31)
	var fade := clampf(op.confirmation / 0.4, 0, 1)
	draw_rect(Rect2(origin, Vector2(680, 92)), Color(UiKit.INK, 0.86 * fade))
	draw_rect(Rect2(origin, Vector2(8, 92)), Color(UiKit.MINT, fade))
	_text(origin + Vector2(0, 64), op.confirmation_text(), 44, Color(UiKit.MINT, fade), "title", 680, HORIZONTAL_ALIGNMENT_CENTER)
	if op.photo and op.confirmation > 1.8:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, (op.confirmation - 1.8) * 4.5))
