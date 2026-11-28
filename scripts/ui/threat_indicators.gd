class_name ThreatIndicators
extends Control
## Indicateurs de menaces HORS ÉCRAN (vol libre 3D) : une icône par menace active non
## visible, posée sur un contour intérieur de l'écran dans la direction de la menace.
## - Catégorie distinguée par la FORME (air-air : flèche, sol-air : losange, drone :
##   carré) et par la couleur du marqueur 3D de la menace.
## - Masquée dès que la menace est dans le champ de la caméra.
## - Aucun chevauchement : le contour est découpé en emplacements espacés d'au moins une
##   icône ; les emplacements qui touchent un obstacle (boutons, pause, jauges, joystick)
##   sont exclus ; chaque menace (la plus proche d'abord) prend l'emplacement libre le
##   plus proche de sa direction.
## Un seul nœud, dessin immédiat. Les emplacements ne sont recalculés que si des menaces
## sont hors écran ET que la taille ou un obstacle a changé (seul le joystick bouge).

enum Kind { AIR_TO_AIR, SURFACE_TO_AIR, KAMIKAZE }

## Retrait du contour par rapport au bord de l'écran (px, référence 1920×1080).
@export var inset: float = 64.0
@export var icon_size: float = 60.0
## Espace minimal entre deux icônes (px).
@export var gap: float = 8.0
## Marge autour des obstacles du HUD (px).
@export var obstacle_padding: float = 12.0
## Marge (px) : une menace projetée à moins de cette distance du bord est jugée visible.
@export var on_screen_margin: float = 0.0

var camera: Camera3D
var source: ThreatManager
## Éléments du HUD à ne jamais recouvrir.
var obstacles: Array[Control] = []
## Joystick flottant : sa zone dessinée courante est un obstacle.
var joystick: TouchJoystick

## Résultat courant (lu par `_draw` et par les tests).
var count: int = 0
var positions: PackedVector2Array = PackedVector2Array()
var angles: PackedFloat32Array = PackedFloat32Array()
var kinds: PackedInt32Array = PackedInt32Array()
var colors: PackedColorArray = PackedColorArray()
var threats: Array[Threat] = []

var _slots: PackedVector2Array = PackedVector2Array()
var _slot_params: PackedFloat32Array = PackedFloat32Array()
var _slot_used: PackedByteArray = PackedByteArray()
var _blocked: Array[Rect2] = []
var _order: Array[Threat] = []
var _dirs: PackedVector2Array = PackedVector2Array()
var _sort_origin: Vector3 = Vector3.ZERO
## Clé du cache des emplacements.
var _slots_size: Vector2 = Vector2(-1, -1)
var _slots_blocked: Array[Rect2] = []
var _closer: Callable = func(a: Threat, b: Threat) -> bool:
	return a.global_position.distance_squared_to(_sort_origin) < b.global_position.distance_squared_to(_sort_origin)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Après l'avion, les menaces et la caméra (priorité 100) : aucun retard d'une frame.
	process_priority = 200


func _process(_delta: float) -> void:
	update_indicators()


## Recalcule les indicateurs (appelée chaque frame ; publique pour les tests).
func update_indicators() -> void:
	var previous: int = count
	count = 0
	if camera == null or source == null:
		if previous != 0:
			queue_redraw()
		return
	_collect_offscreen()
	if _order.is_empty():
		if previous != 0:
			queue_redraw()
		return
	_build_slots()
	for i: int in _order.size():
		var t: Threat = _order[i]
		var dir: Vector2 = _dirs[i]
		var slot: int = _nearest_free_slot(_perimeter_param(_edge_point(dir)))
		if slot < 0:
			break  # contour saturé : les menaces les plus lointaines ne sont pas signalées
		_slot_used[slot] = 1
		_push(t, _slots[slot], dir.angle())
	if count != 0 or previous != 0:
		queue_redraw()


func icon_rect(i: int) -> Rect2:
	var h: float = icon_size * 0.5
	return Rect2(positions[i] - Vector2(h, h), Vector2(icon_size, icon_size))


## Contour intérieur sur lequel les icônes sont centrées.
func track_rect() -> Rect2:
	var m: float = inset + icon_size * 0.5
	return Rect2(Vector2(m, m), size - Vector2(m, m) * 2.0)


static func kind_of(t: Threat) -> Kind:
	if t is SurfaceToAirMissile:
		return Kind.SURFACE_TO_AIR
	if t is KamikazeDrone:
		return Kind.KAMIKAZE
	return Kind.AIR_TO_AIR


## Vrai si la menace est dans le champ de la caméra (devant et projetée dans l'écran).
func is_on_screen(pos: Vector3) -> bool:
	if camera.is_position_behind(pos):
		return false
	var p: Vector2 = _to_local_screen(camera.unproject_position(pos))
	return Rect2(Vector2.ZERO, size).grow(-on_screen_margin).has_point(p)


# --- Interne -------------------------------------------------------------------

func _collect_offscreen() -> void:
	_order.clear()
	for t: Threat in source.active_threats():
		if not is_on_screen(t.global_position):
			_order.append(t)
	_sort_origin = camera.global_position
	_order.sort_custom(_closer)
	_dirs.resize(_order.size())
	var inv: Transform3D = camera.global_transform.affine_inverse()
	for i: int in _order.size():
		# Repère caméra : la direction (x, -y) vaut pour une menace devant (même direction
		# que sa projection) comme derrière (« tourner de ce côté »).
		var l: Vector3 = inv * _order[i].global_position
		var d := Vector2(l.x, -l.y)
		_dirs[i] = d.normalized() if d.length_squared() > 0.000001 else Vector2.DOWN


func _push(t: Threat, pos: Vector2, angle: float) -> void:
	if positions.size() <= count:
		positions.resize(count + 1)
		angles.resize(count + 1)
		kinds.resize(count + 1)
		colors.resize(count + 1)
		threats.resize(count + 1)
	positions[count] = pos
	angles[count] = angle
	kinds[count] = kind_of(t)
	colors[count] = t.marker_color
	threats[count] = t
	count += 1


## Emplacements du contour espacés d'au moins une icône + `gap`, hors obstacles.
func _build_slots() -> void:
	_blocked.clear()
	_slot_used.fill(0)
	var origin: Vector2 = get_global_rect().position
	for c: Control in obstacles:
		if is_instance_valid(c) and c.is_visible_in_tree():
			_blocked.append(Rect2(c.get_global_rect().position - origin, c.get_global_rect().size).grow(obstacle_padding))
	if joystick and is_instance_valid(joystick):
		_blocked.append(Rect2(joystick.visual_rect().position - origin, joystick.visual_rect().size).grow(obstacle_padding))
	if size == _slots_size and _blocked == _slots_blocked:
		return
	_slots_size = size
	_slots_blocked = _blocked.duplicate()
	var r: Rect2 = track_rect()
	var perimeter: float = 2.0 * (r.size.x + r.size.y)
	var pitch: float = icon_size + gap
	var n: int = maxi(int(perimeter / pitch), 0)
	_slots.resize(0)
	_slot_params.resize(0)
	var half := Vector2(icon_size, icon_size) * 0.5
	for k: int in n:
		var t: float = (float(k) + 0.5) * perimeter / float(n)
		var p: Vector2 = _perimeter_point(t)
		var rect := Rect2(p - half, half * 2.0)
		var free: bool = true
		for b: Rect2 in _blocked:
			if b.intersects(rect):
				free = false
				break
		# Aux coins, deux emplacements de côtés adjacents peuvent se toucher.
		if free:
			for s: Vector2 in _slots:
				if Rect2(s - half, half * 2.0).grow(gap * 0.5).intersects(rect.grow(gap * 0.5)):
					free = false
					break
		if free:
			_slots.append(p)
			_slot_params.append(t)
	_slot_used.resize(_slots.size())
	_slot_used.fill(0)


func _nearest_free_slot(param: float) -> int:
	var r: Rect2 = track_rect()
	var perimeter: float = 2.0 * (r.size.x + r.size.y)
	var best: int = -1
	var best_d: float = INF
	for k: int in _slots.size():
		if _slot_used[k] != 0:
			continue
		var d: float = absf(_slot_params[k] - param)
		d = minf(d, perimeter - d)
		if d < best_d:
			best_d = d
			best = k
	return best


## Intersection du rayon centre -> `dir` avec le contour.
func _edge_point(dir: Vector2) -> Vector2:
	var r: Rect2 = track_rect()
	var c: Vector2 = r.get_center()
	var h: Vector2 = r.size * 0.5
	var sx: float = h.x / absf(dir.x) if absf(dir.x) > 0.000001 else INF
	var sy: float = h.y / absf(dir.y) if absf(dir.y) > 0.000001 else INF
	return c + dir * minf(sx, sy)


## Point du contour à l'abscisse curviligne `t` (sens horaire depuis le coin haut-gauche).
func _perimeter_point(t: float) -> Vector2:
	var r: Rect2 = track_rect()
	var w: float = r.size.x
	var h: float = r.size.y
	t = fposmod(t, 2.0 * (w + h))
	if t < w:
		return r.position + Vector2(t, 0.0)
	if t < w + h:
		return r.position + Vector2(w, t - w)
	if t < 2.0 * w + h:
		return r.position + Vector2(w - (t - w - h), h)
	return r.position + Vector2(0.0, h - (t - 2.0 * w - h))


func _perimeter_param(p: Vector2) -> float:
	var r: Rect2 = track_rect()
	var w: float = r.size.x
	var h: float = r.size.y
	var q: Vector2 = (p - r.position).clamp(Vector2.ZERO, r.size)
	var dl: float = q.x
	var dr: float = w - q.x
	var dt: float = q.y
	var db: float = h - q.y
	var m: float = minf(minf(dl, dr), minf(dt, db))
	if m == dt:
		return q.x
	if m == dr:
		return w + q.y
	if m == db:
		return w + h + (w - q.x)
	return 2.0 * w + h + (h - q.y)


func _to_local_screen(viewport_point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_point


func _draw() -> void:
	var s: float = icon_size * 0.5
	for i: int in count:
		var c: Vector2 = positions[i]
		var col: Color = colors[i]
		var a: float = angles[i]
		draw_circle(c, s, Color(0.05, 0.05, 0.08, 0.6))
		draw_arc(c, s, 0.0, TAU, 32, col, 3.0, true)
		var g: float = s * 0.5
		match kinds[i]:
			Kind.AIR_TO_AIR:
				# Flèche pleine orientée vers la menace.
				var f := Vector2.from_angle(a)
				var n := f.orthogonal()
				draw_colored_polygon(PackedVector2Array([c + f * g * 1.2, c - f * g * 0.8 + n * g * 0.8,
					c - f * g * 0.4, c - f * g * 0.8 - n * g * 0.8]), col)
			Kind.SURFACE_TO_AIR:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -g), c + Vector2(g, 0),
					c + Vector2(0, g), c + Vector2(-g, 0)]), col)
			Kind.KAMIKAZE:
				draw_rect(Rect2(c - Vector2(g, g) * 0.8, Vector2(g, g) * 1.6), col)
		if kinds[i] != Kind.AIR_TO_AIR:
			# Chevron de direction entre le symbole et l'anneau (reste dans l'icône).
			var f2 := Vector2.from_angle(a)
			var n2 := f2.orthogonal()
			var tip: Vector2 = c + f2 * s * 0.95
			draw_colored_polygon(PackedVector2Array([tip, tip - f2 * s * 0.32 + n2 * s * 0.26,
				tip - f2 * s * 0.32 - n2 * s * 0.26]), col)
