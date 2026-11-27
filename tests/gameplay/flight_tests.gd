extends SceneTree
## Tests headless Phase 2 (pilotage, limites, inclinaison, caméra, commandes tactiles).
##   Godot --headless --path . --script res://tests/gameplay/flight_tests.gd
## Code de sortie 0 = succès, 1 = au moins un échec.

const AIRCRAFT_SCENE: String = "res://scenes/aircraft/player_aircraft.tscn"
const FLIGHT_SCENE: String = "res://scenes/gameplay/flight_test.tscn"
const DT: float = 1.0 / 60.0

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_input_map()
	_test_bounds_resource()
	await _test_aircraft()
	await _test_camera()
	await _test_joystick()
	await _test_action_button()
	await _test_flight_scene()
	print("FLIGHT: %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("  OK   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _new_aircraft() -> PlayerAircraft:
	var a: PlayerAircraft = (load(AIRCRAFT_SCENE) as PackedScene).instantiate()
	a.set_process(false)  # simulation pilotée par step() uniquement
	root.add_child(a)
	return a


func _simulate(a: PlayerAircraft, input: Vector2, seconds: float) -> void:
	a.input_vector = input
	for i: int in int(seconds / DT):
		a.step(DT)


func _test_input_map() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down",
			&"boost", &"flares", &"dodge", &"pause"]:
		_expect(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(),
			"action %s définie avec touche" % action)


func _test_bounds_resource() -> void:
	var b: FlightBounds = load("res://resources/gameplay/flight_bounds_default.tres")
	_expect(b != null and b.min_x < b.max_x and b.min_y < b.max_y, "limites par défaut cohérentes")
	_expect(b.clamp_position(Vector3(99, -99, 5)) == Vector3(b.max_x, b.min_y, 5), "clamp_position")


func _test_aircraft() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	var p: AircraftFlightProfile = a.profile
	var b: FlightBounds = a.bounds

	# Avancement automatique constant, sans entrée.
	var z0: float = a.position.z
	var xy0 := Vector2(a.position.x, a.position.y)
	_simulate(a, Vector2.ZERO, 2.0)
	_expect(is_equal_approx(a.position.z - z0, -p.forward_speed * int(2.0 / DT) * DT),
		"avancement constant sans entrée (%.2f)" % (a.position.z - z0))
	_expect(Vector2(a.position.x, a.position.y).is_equal_approx(xy0), "aucune dérive X/Y sans entrée")

	# Avancement identique quelle que soit l'entrée.
	var dz_before: float = a.position.z
	_simulate(a, Vector2(1, 1), 1.0)
	_expect(is_equal_approx(a.position.z - dz_before, -p.forward_speed * int(1.0 / DT) * DT),
		"avancement inchangé pendant les manœuvres")

	# Quatre directions + limites jamais dépassées (entrée saturée prolongée).
	var directions: Dictionary = {"droite": Vector2.RIGHT, "gauche": Vector2.LEFT,
		"haut": Vector2(0, 1), "bas": Vector2(0, -1)}
	for name: String in directions:
		var dir: Vector2 = directions[name]
		var start := Vector2(a.position.x, a.position.y)
		var inside: bool = true
		a.input_vector = dir
		for i: int in int(0.3 / DT):
			a.step(DT)
		var moved := Vector2(a.position.x, a.position.y) - start
		_expect(moved.dot(dir) > 0.5, "déplacement vers la %s (%.2f)" % [name, moved.dot(dir)] if name != "haut" and name != "bas" else "déplacement vers le %s (%.2f)" % [name, moved.dot(dir)])
		for i: int in int(5.0 / DT):
			a.step(DT)
			inside = inside and b.contains(a.position)
		_expect(inside, "limites respectées en poussant vers %s pendant 5 s" % name)
	_simulate(a, Vector2(1, 1), 3.0)
	_expect(is_equal_approx(a.position.x, b.max_x) and is_equal_approx(a.position.y, b.max_y),
		"plaqué exactement sur le coin haut-droit")

	# Entrée hors norme (diagonale > 1) bornée.
	a.position = Vector3(0, b.center().y, a.position.z)
	a.velocity = Vector3.ZERO
	_simulate(a, Vector2(5, 0), 2.0)
	_expect(a.velocity.x <= p.lateral_speed + 0.001, "vitesse latérale plafonnée")

	# Inclinaison : virage à droite = aile droite basse (roulis négatif).
	a.position = Vector3(0, b.center().y, a.position.z)
	a.velocity = Vector3.ZERO
	a.bank = 0.0
	_simulate(a, Vector2.RIGHT, 0.5)
	_expect(a.bank < -deg_to_rad(20.0), "roulis négatif en virage à droite (%.1f°)" % rad_to_deg(a.bank))
	_expect(absf(a.bank) <= deg_to_rad(p.max_bank_degrees) + 0.001, "roulis ≤ max")
	var visual: Node3D = a.get_node("Visual")
	_expect(is_equal_approx(visual.rotation.z, a.bank), "le modèle reçoit le roulis")
	a.position.x = 0.0
	_simulate(a, Vector2.LEFT, 0.6)
	_expect(a.bank > deg_to_rad(20.0), "roulis positif en virage à gauche")
	_simulate(a, Vector2(0, 1), 0.6)
	_expect(a.pitch > deg_to_rad(5.0), "cabré en montée")
	_simulate(a, Vector2.ZERO, 1.5)
	_expect(absf(a.bank) < deg_to_rad(1.0) and absf(a.pitch) < deg_to_rad(1.0),
		"retour à plat sans entrée")
	# Contre une limite, l'avion revient à plat (pas d'inclinaison figée).
	_simulate(a, Vector2.RIGHT, 4.0)
	_expect(absf(a.bank) < deg_to_rad(1.0), "à plat quand bloqué contre la limite")
	a.queue_free()
	await process_frame


func _test_camera() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var cam := ChaseCamera.new()
	root.add_child(cam)
	await process_frame
	cam.set_process(false)
	cam.set_target(a)
	_expect(cam.global_position.is_equal_approx(a.global_position + cam.offset), "caméra en position d'équilibre")
	_expect(cam.offset.y > 0.0 and cam.offset.z > 0.0, "caméra derrière et surélevée")

	# Suivi en virage : distance Z constante, pas de dépassement, pas d'à-coups.
	var max_jerk: float = 0.0
	var prev_step: Vector3 = Vector3.ZERO
	var prev_pos: Vector3 = cam.global_position
	var overshoot: bool = false
	var z_stable: bool = true
	a.input_vector = Vector2(1, 0.5)
	for i: int in int(4.0 / DT):
		a.step(DT)
		cam.follow(DT)
		var step_vec: Vector3 = cam.global_position - prev_pos
		if i > 0:
			max_jerk = maxf(max_jerk, (step_vec - prev_step).length())
		prev_step = step_vec
		prev_pos = cam.global_position
		z_stable = z_stable and is_equal_approx(cam.global_position.z - a.global_position.z, cam.offset.z)
		overshoot = overshoot or cam.global_position.x > a.global_position.x + cam.offset.x + 0.001
	_expect(z_stable, "distance de poursuite constante")
	_expect(not overshoot, "aucun dépassement latéral")
	_expect(max_jerk < 0.05, "mouvement caméra sans à-coup (Δ² max %.4f)" % max_jerk)
	_expect(cam.global_position.x > 0.5, "la caméra suit latéralement")
	var to_plane: Vector3 = (a.global_position - cam.global_position).normalized()
	_expect((-cam.global_basis.z).dot(to_plane) > 0.9, "l'avion reste dans l'axe de visée")
	cam.queue_free()
	a.queue_free()
	await process_frame


## Les événements sont livrés directement aux nœuds de commande testés : en headless,
## `push_input` applique la transformation fenêtre -> viewport et fausse les positions.
var _receivers: Array[Node] = []


func _deliver(e: InputEvent) -> void:
	for n: Node in _receivers:
		n._input(e)


func _touch(pos: Vector2, pressed: bool, index: int = 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = index
	_deliver(e)


func _drag(pos: Vector2, index: int = 0) -> void:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = index
	_deliver(e)


func _test_joystick() -> void:
	var j: TouchJoystick = TouchJoystick.new()
	j.position = Vector2.ZERO
	j.size = Vector2(800, 800)
	root.add_child(j)
	_receivers = [j]
	await process_frame
	var c := Vector2(300, 400)
	_touch(c, true)
	_expect(j.is_active() and j.output == Vector2.ZERO, "joystick actif au toucher, neutre au centre")
	_drag(c + Vector2(j.radius, 0))
	_expect(j.output.is_equal_approx(Vector2(1, 0)), "glisser à droite -> (1, 0)")
	_drag(c + Vector2(0, -j.radius * 3))
	_expect(j.output.is_equal_approx(Vector2(0, 1)), "glisser vers le haut (borné) -> monter (0, 1)")
	_drag(c + Vector2(j.radius * 0.03, 0))
	_expect(j.output == Vector2.ZERO, "zone morte")
	_drag(c + Vector2(-j.radius * 0.5, 0), 1)
	_expect(j.output == Vector2.ZERO, "un autre doigt n'affecte pas le joystick")
	_touch(c, false, 1)
	_expect(j.is_active(), "relâcher un autre doigt ne relâche pas le joystick")
	_drag(c + Vector2(-j.radius, 0))
	_touch(c, false)
	_expect(not j.is_active() and j.output == Vector2.ZERO, "relâché -> retour à zéro")
	_touch(Vector2(1500, 400), true, 2)
	_expect(not j.is_active(), "toucher hors zone ignoré")
	_touch(Vector2(1500, 400), false, 2)
	_touch(c, true)
	_drag(c + Vector2(j.radius, 0))
	j.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_expect(not j.is_active() and j.output == Vector2.ZERO, "perte de focus -> relâché")
	j.queue_free()
	await process_frame


func _test_action_button() -> void:
	var b: TouchActionButton = TouchActionButton.new()
	b.action = &"boost"
	b.position = Vector2(1000, 500)
	b.size = Vector2(200, 200)
	root.add_child(b)
	_receivers = [b]
	await process_frame
	_touch(Vector2(1100, 600), true, 3)
	_expect(b.is_pressed and Input.is_action_pressed(&"boost"), "bouton pressé -> action boost pressée")
	_touch(Vector2(1100, 600), false, 3)
	_expect(not b.is_pressed and not Input.is_action_pressed(&"boost"), "bouton relâché -> action relâchée")
	_touch(Vector2(100, 100), true, 4)
	_expect(not b.is_pressed, "toucher hors bouton ignoré")
	_touch(Vector2(100, 100), false, 4)
	b.queue_free()
	await process_frame


func _test_flight_scene() -> void:
	var packed: PackedScene = load(FLIGHT_SCENE)
	_expect(packed != null, "flight_test.tscn se charge")
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	for i: int in 30:
		await process_frame
	var gm: Node = root.get_node("GameManager")
	_expect(gm.current_state == gm.State.PLAYING, "scène de vol -> état PLAYING")
	var a: PlayerAircraft = scene.get_node("PlayerAircraft")
	var z: float = a.position.z
	for i: int in 10:
		await process_frame
	_expect(a.position.z < z, "l'avion avance dans la scène")
	var cam: Camera3D = scene.get_node("ChaseCamera")
	_expect(cam.current, "caméra de poursuite active")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.PAUSED and paused, "pause via bouton")
	var zp: float = a.position.z
	for i: int in 5:
		await process_frame
	_expect(is_equal_approx(a.position.z, zp), "avion figé en pause")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.PLAYING and not paused, "reprise")
	scene.queue_free()
	await process_frame
