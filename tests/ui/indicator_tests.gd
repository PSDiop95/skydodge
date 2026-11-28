extends SceneTree
## Tests headless des indicateurs de menaces hors écran (ThreatIndicators).
## Lancement : Godot --headless --path . --script res://tests/ui/indicator_tests.gd

const AAM_SCENE := "res://scenes/enemies/air_to_air_missile.tscn"
const SAM_SCENE := "res://scenes/enemies/surface_to_air_missile.tscn"
const DRONE_SCENE := "res://scenes/enemies/kamikaze_drone.tscn"
const SCHEDULE := "res://resources/gameplay/threat_test_schedule.tres"
const FLIGHT_SCENE := "res://scenes/gameplay/flight_test.tscn"

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_standalone()
	await _test_flight_scene()
	print("INDICATORS: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


# --- Banc d'essai -------------------------------------------------------------

var _cam: Camera3D
var _target: Node3D
var _manager: ThreatManager
var _layer: CanvasLayer
var _ind: ThreatIndicators
var _obstacles: Array[Control] = []


func _setup() -> void:
	_cam = Camera3D.new()
	_cam.fov = 70.0
	root.add_child(_cam)
	_cam.current = true
	_cam.global_transform = Transform3D(Basis.from_euler(Vector3(0.0, 0.7, 0.0)), Vector3(10, 50, -20))
	_target = Node3D.new()
	root.add_child(_target)
	_target.global_position = _cam.global_position
	_manager = ThreatManager.new()
	_manager.air_to_air_scene = load(AAM_SCENE)
	_manager.surface_to_air_scene = load(SAM_SCENE)
	_manager.kamikaze_scene = load(DRONE_SCENE)
	_manager.schedule = load(SCHEDULE)
	_manager.auto_spawn = false
	root.add_child(_manager)
	_manager.target = _target
	_layer = CanvasLayer.new()
	root.add_child(_layer)
	_ind = ThreatIndicators.new()
	_layer.add_child(_ind)
	_ind.set_process(false)
	_ind.camera = _cam
	_ind.source = _manager
	_ind.obstacles = _obstacles


func _place_obstacles() -> void:
	# Obstacles fictifs aux emplacements des commandes réelles (référence 1920×1080).
	var vs: Vector2 = _ind.size
	for r: Rect2 in [Rect2(vs.x - 330, vs.y - 330, 260, 260), Rect2(vs.x - 580, vs.y - 250, 200, 200),
			Rect2(vs.x - 300, vs.y - 580, 200, 200), Rect2(vs.x - 190, 40, 130, 130), Rect2(40, 30, 360, 60)]:
		var c := Control.new()
		c.position = r.position
		c.size = r.size
		_layer.add_child(c)
		_obstacles.append(c)
	_ind.obstacles = _obstacles


func _teardown() -> void:
	for n: Node in [_cam, _target, _manager, _layer]:
		n.queue_free()
	_obstacles.clear()


## Point monde dans la direction locale caméra (x droite, y haut, z arrière), à `dist`.
func _cam_point(local_dir: Vector3, dist: float = 150.0) -> Vector3:
	return _cam.global_transform * (local_dir.normalized() * dist)


func _spawn(type: ThreatManager.Type, pos: Vector3) -> Threat:
	var t: Threat = _manager.spawn(type, pos, Vector3.FORWARD)
	t.set_process(false)
	return t


func _on_track(p: Vector2) -> bool:
	var r: Rect2 = _ind.track_rect()
	var on_x: bool = absf(p.x - r.position.x) < 0.5 or absf(p.x - r.end.x) < 0.5
	var on_y: bool = absf(p.y - r.position.y) < 0.5 or absf(p.y - r.end.y) < 0.5
	var inside: bool = r.grow(0.5).has_point(p)
	return inside and (on_x or on_y)


func _overlaps_obstacle(rect: Rect2) -> bool:
	for c: Control in _obstacles:
		if c.get_global_rect().intersects(rect):
			return true
	return false


func _pairwise_disjoint() -> bool:
	for i: int in _ind.count:
		for j: int in range(i + 1, _ind.count):
			if _ind.icon_rect(i).intersects(_ind.icon_rect(j)):
				return false
	return true


# --- Tests --------------------------------------------------------------------

func _test_standalone() -> void:
	_setup()
	await process_frame
	_place_obstacles()
	var screen := Rect2(Vector2.ZERO, _ind.size)
	var center: Vector2 = screen.get_center()
	_expect(_ind.size.x > 100.0 and _ind.size.y > 100.0, "indicateurs plein écran (%s)" % _ind.size)

	# Menace visible : aucun indicateur.
	var t: Threat = _spawn(ThreatManager.Type.AIR_TO_AIR, _cam_point(Vector3(0.05, 0.02, -1)))
	_ind.update_indicators()
	_expect(_ind.is_on_screen(t.global_position) and _ind.count == 0, "menace dans le champ : aucun indicateur")

	# Directions hors écran (devant hors champ, derrière, dessus, dessous).
	var cases: Array = [
		[Vector3(1, 0, -0.2), "à droite", func(p: Vector2) -> bool: return p.x > center.x and absf(p.y - center.y) < screen.size.y * 0.25],
		[Vector3(-1, 0, -0.2), "à gauche", func(p: Vector2) -> bool: return p.x < center.x and absf(p.y - center.y) < screen.size.y * 0.25],
		[Vector3(0, 1, -0.3), "au-dessus", func(p: Vector2) -> bool: return p.y < center.y],
		[Vector3(0, -1, -0.3), "en dessous", func(p: Vector2) -> bool: return p.y > center.y],
		[Vector3(-0.4, 0, 1), "derrière à gauche", func(p: Vector2) -> bool: return p.x < center.x],
		[Vector3(0.4, 0, 1), "derrière à droite", func(p: Vector2) -> bool: return p.x > center.x],
	]
	for c: Array in cases:
		t.global_position = _cam_point(c[0])
		_ind.update_indicators()
		var ok: bool = _ind.count == 1 and (c[2] as Callable).call(_ind.positions[0])
		_expect(ok and _on_track(_ind.positions[0]), "menace %s : indicateur du bon côté, sur le contour" % c[1])
	t.global_position = _cam_point(Vector3(0, 0, 1))
	_ind.update_indicators()
	_expect(_ind.count == 1 and _ind.angles[0] == Vector2.DOWN.angle(), "menace pile derrière : indicateur orienté vers le bas")

	# Retour dans le champ puis désactivation : indicateur retiré.
	t.global_position = _cam_point(Vector3(1, 0, -0.2))
	_ind.update_indicators()
	t.global_position = _cam_point(Vector3(0, 0, -1))
	_ind.update_indicators()
	_expect(_ind.count == 0, "menace revenue dans le champ : indicateur masqué")
	t.global_position = _cam_point(Vector3(0, 0, 1))
	_ind.update_indicators()
	_manager.clear_all()
	_ind.update_indicators()
	_expect(_ind.count == 0, "menace retirée : indicateur supprimé")

	# Catégories : forme (kind) et couleur distinctes.
	var aam: Threat = _spawn(ThreatManager.Type.AIR_TO_AIR, _cam_point(Vector3(1, 0, 0.5)))
	var sam: Threat = _spawn(ThreatManager.Type.SURFACE_TO_AIR, _cam_point(Vector3(-1, 0, 0.5)))
	var drone: Threat = _spawn(ThreatManager.Type.KAMIKAZE, _cam_point(Vector3(0, 1, 0.5)))
	_ind.update_indicators()
	var by_threat: Dictionary = {}
	for i: int in _ind.count:
		by_threat[_ind.threats[i]] = i
	var ok_kinds: bool = _ind.count == 3 and by_threat.has(aam) and by_threat.has(sam) and by_threat.has(drone)
	if ok_kinds:
		ok_kinds = _ind.kinds[by_threat[aam]] == ThreatIndicators.Kind.AIR_TO_AIR \
			and _ind.kinds[by_threat[sam]] == ThreatIndicators.Kind.SURFACE_TO_AIR \
			and _ind.kinds[by_threat[drone]] == ThreatIndicators.Kind.KAMIKAZE
	_expect(ok_kinds, "une forme par catégorie (air-air, sol-air, drone)")
	var cols: Array[Color] = [aam.marker_color, sam.marker_color, drone.marker_color]
	_expect(ok_kinds and _ind.colors[by_threat[aam]] == cols[0] and _ind.colors[by_threat[sam]] == cols[1]
		and _ind.colors[by_threat[drone]] == cols[2] and cols[0] != cols[1] and cols[1] != cols[2] and cols[0] != cols[2],
		"couleur du marqueur 3D de chaque catégorie, toutes distinctes")
	_manager.clear_all()

	# Plusieurs menaces dans la même direction : aucun chevauchement, toutes signalées.
	for i: int in 6:
		var type: ThreatManager.Type = [ThreatManager.Type.AIR_TO_AIR, ThreatManager.Type.KAMIKAZE][i % 2]
		_spawn(type, _cam_point(Vector3(1, 0.05 * i, 0.3), 120.0 + 10.0 * i))
	_ind.update_indicators()
	_expect(_ind.count == _manager.active_count() and _ind.count >= 4 and _pairwise_disjoint(),
		"%d menaces dans la même direction : %d indicateurs sans chevauchement" % [_manager.active_count(), _ind.count])
	var nearest_first: bool = _ind.count >= 2 and _ind.threats[0].global_position.distance_to(_cam.global_position) \
		<= _ind.threats[1].global_position.distance_to(_cam.global_position)
	_expect(nearest_first, "priorité à la menace la plus proche")
	_manager.clear_all()

	# Balayage 3D : aucun indicateur sur un obstacle du HUD, toujours dans l'écran.
	var hits_obstacle: int = 0
	var off_screen: int = 0
	var shown: int = 0
	var t2: Threat = _spawn(ThreatManager.Type.SURFACE_TO_AIR, _cam_point(Vector3(0, 0, 1)))
	for yaw_i: int in 36:
		for pitch_i: int in 7:
			var yaw: float = TAU * yaw_i / 36.0
			var pitch: float = deg_to_rad(-75.0 + 25.0 * pitch_i)
			t2.global_position = _cam_point(Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)))
			_ind.update_indicators()
			for i: int in _ind.count:
				shown += 1
				if _overlaps_obstacle(_ind.icon_rect(i)):
					hits_obstacle += 1
				if not screen.encloses(_ind.icon_rect(i)):
					off_screen += 1
	_expect(shown > 150, "balayage : indicateurs affichés pour les directions hors champ (%d)" % shown)
	_expect(hits_obstacle == 0, "balayage 360° : aucun indicateur sur une commande ou le HUD (%d)" % hits_obstacle)
	_expect(off_screen == 0, "balayage 360° : indicateurs entièrement dans l'écran (%d)" % off_screen)
	_manager.clear_all()

	# Six menaces vers le coin des commandes : poussées hors des commandes, sans chevauchement.
	for i: int in 6:
		_spawn(ThreatManager.Type.values()[i % 3], _cam_point(Vector3(1, -0.6, 0.2 + 0.02 * i), 120.0 + 5.0 * i))
	_ind.update_indicators()
	var clean: bool = _pairwise_disjoint()
	for i: int in _ind.count:
		clean = clean and not _overlaps_obstacle(_ind.icon_rect(i))
	_expect(_ind.count == 6 and clean, "6 menaces vers les commandes : toutes signalées, hors commandes, sans chevauchement")
	_teardown()
	await process_frame


func _test_flight_scene() -> void:
	var scene: Node = (load(FLIGHT_SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	for i: int in 5:
		await process_frame
	var controls: Node = scene.get_node("FlightControls")
	var ind: ThreatIndicators = controls.threat_indicators
	var tm: ThreatManager = scene.get_node("ThreatManager")
	var cam: Camera3D = scene.get_node("ChaseCamera")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var gauge: Control = scene.get_node("TestHud/ResistanceGauge")
	tm.auto_spawn = false
	_expect(ind.camera == cam and ind.source == tm and ind.joystick == controls.joystick
		and ind.obstacles.has(gauge) and ind.obstacles.has(controls.boost_button), "scène : indicateurs reliés (caméra, menaces, obstacles)")
	# Menace derrière l'avion -> indicateur affiché par la boucle normale.
	var t: Threat = tm.spawn(ThreatManager.Type.AIR_TO_AIR, a.global_position - a.forward() * 120.0, a.forward())
	await process_frame
	_expect(ind.count == 1 and ind.threats[0] == t, "scène : menace derrière l'avion signalée")
	# Balayage avec les vrais rectangles du HUD (+ joystick).
	t.set_process(false)
	a.set_process(false)
	# Liste établie indépendamment de bind_threats : tout Control visible de la scène
	# hors indicateurs, zone tactile du joystick et voile de pause.
	var hud: Array[Rect2] = [controls.joystick.visual_rect()]
	for n: Node in scene.find_children("*", "Control", true, false):
		var c := n as Control
		if c == ind or c == controls.joystick or not c.is_visible_in_tree():
			continue
		hud.append(c.get_global_rect())
	_expect(hud.size() >= 7, "scène : %d éléments de HUD visibles recensés" % hud.size())
	var bad: int = 0
	var shown: int = 0
	for yaw_i: int in 48:
		for pitch_i: int in 5:
			var yaw: float = TAU * yaw_i / 48.0
			var pitch: float = deg_to_rad(-60.0 + 30.0 * pitch_i)
			var l := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
			t.global_position = cam.global_transform * (l * 140.0)
			ind.update_indicators()
			for i: int in ind.count:
				shown += 1
				for r: Rect2 in hud:
					if r.intersects(ind.icon_rect(i)):
						bad += 1
	_expect(shown > 150 and bad == 0, "scène : aucun indicateur sur le HUD réel ni le joystick (%d affichés, %d chevauchements)" % [shown, bad])
	scene.queue_free()
	await process_frame
