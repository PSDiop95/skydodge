class_name RadarScope
extends Control
## Radar simplifié, en haut à gauche, orienté selon le cap : menaces, zones de
## détection, signaux et objectif. L'arc extérieur est la jauge d'exposition.
## Un seul nœud, dessin immédiat, 20 images par seconde.

const RADIUS := 104.0
const RANGE := 720.0
const REFRESH := 0.05

var pilot: PlayerAircraft
var threats: ThreatManager
## Opération en cours (null en Survie).
var operation: IslandOperation
var _left := 0.0
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(40, 108)
	size = Vector2(216, 216)


func _process(delta: float) -> void:
	_left -= delta
	_clock += delta
	if _left <= 0.0 and is_visible_in_tree():
		_left = REFRESH
		queue_redraw()


## Point monde -> repère du cadran (haut = devant), en pixels depuis le centre.
func to_scope(point: Vector3) -> Vector2:
	var offset := point - pilot.global_position
	return Vector2(offset.x, offset.z).rotated(pilot.heading) * (RADIUS / RANGE)


func _draw() -> void:
	if pilot == null:
		return
	var c := size * 0.5
	draw_circle(c, RADIUS + 4.0, Color("#06182bd9"))
	for ring: float in [0.33, 0.66]:
		draw_arc(c, RADIUS * ring, 0, TAU, 32, Color("#2c567499"), 1.5, true)
	draw_line(c + Vector2(0, -RADIUS), c + Vector2(0, RADIUS), Color("#2c567466"), 1.5)
	draw_line(c + Vector2(-RADIUS, 0), c + Vector2(RADIUS, 0), Color("#2c567466"), 1.5)
	if operation:
		_draw_operation(c)
	for t: Threat in threats.active_threats():
		var p := to_scope(t.global_position).limit_length(RADIUS - 6.0)
		if fmod(_clock * 3.0, 1.0) < 0.75:
			_triangle(c + p, 9.0, UiKit.RED)
	# Rideau hors cadran : un anneau opaque masque les zones qui débordent.
	draw_arc(c, RADIUS + 5.0, 0, TAU, 64, Color("#12304a"), 9.0, true)
	if operation:
		_draw_exposure(c)
	_triangle(c, 11.0, Color.WHITE)


func _draw_operation(c: Vector2) -> void:
	var grid := operation.grid
	var alert := operation.watch.detected
	if grid.main.visible:
		_zone(c, grid.main, Color("#ff5a52") if alert else Color("#ff9d3c"), 0.13)
	for field: RadarField in grid.pickets:
		_zone(c, field, Color("#ff5a52") if alert else Color("#ff9d3c"), 0.24)
	if operation.trail:
		for i: int in operation.trail.points.size():
			if not operation.trail.taken[i]:
				var s := to_scope(operation.trail.points[i])
				if s.length() < RADIUS:
					draw_circle(c + s, 4.5, UiKit.CYAN)
	for drone: Sentinel in grid.sentinels:
		if drone.alive:
			var d := to_scope(drone.global_position)
			if d.length() < RADIUS:
				draw_circle(c + d, 6.0, Color("#ff7a4d"))
				var look := to_scope(drone.global_position + drone.beam_axis() * Sentinel.RANGE)
				draw_line(c + d, c + look.limit_length(RADIUS), Color("#ffe2ae99"), 3.0)
	var returning := operation.session.mission_tracker.stage == 1
	var goal := to_scope(Vector3.ZERO if returning else operation.target)
	var tint := UiKit.MINT if returning else UiKit.GOLD
	var at := c + goal.limit_length(RADIUS - 8.0)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 0), at + Vector2(0, 9), at + Vector2(-9, 0)]), tint)


## Disque de détection, rogné au cadran.
func _zone(c: Vector2, field: RadarField, color: Color, alpha: float) -> void:
	var center := to_scope(field.global_position)
	var r := field.radius * RADIUS / RANGE
	var points := PackedVector2Array()
	for i: int in 40:
		points.append(c + (center + Vector2.from_angle(TAU * i / 40.0) * r).limit_length(RADIUS))
	if Geometry2D.triangulate_polygon(points).size() > 0:
		draw_colored_polygon(points, Color(color, alpha))
	points.append(points[0])
	draw_polyline(points, Color(color, 0.75), 2.0, true)


func _draw_exposure(c: Vector2) -> void:
	var watch := operation.watch
	var amount := 1.0 if watch.detected else watch.exposure
	if amount <= 0.01:
		return
	var tint := UiKit.GOLD.lerp(UiKit.RED, amount)
	if watch.detected and fmod(_clock * 2.0, 1.0) < 0.4:
		tint = Color.WHITE
	draw_arc(c, RADIUS + 5.0, -PI * 0.5, -PI * 0.5 + TAU * amount, 64, tint, 9.0, true)


func _triangle(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.75, r * 0.75),
		at + Vector2(0, r * 0.35), at + Vector2(-r * 0.75, r * 0.75)]), color)
