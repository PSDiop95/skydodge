extends SceneTree
## Tests headless du pilotage en vol libre 3D (cap, assiette, roulis, zone de vol, eau,
## caméra libre, commandes tactiles). Remplacent les tests du couloir de la Phase 2.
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
	_test_zone_resource()
	await _test_aircraft()
	await _test_zone_limits()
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
	root.add_child(a)
	# APRÈS add_child : avant, _ready réactive _process. Simulation pilotée par step() uniquement.
	a.set_process(false)
	(a.get_node("Flares") as Node).set_process(false)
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


func _test_zone_resource() -> void:
	var z: FlightZone = load("res://resources/gameplay/flight_zone_default.tres")
	_expect(z != null and z.radius == 1500.0 and z.ceiling > z.min_altitude(), "zone de vol : rayon 1500 m, plafond > eau")
	_expect(z.steer_weight(Vector3(0, 50, 0)) == 0.0 and z.steer_weight(Vector3(1500, 50, 0)) == 1.0,
		"virage de retour : nul au centre, plein au rayon")
	_expect(z.steer_input(Vector3(0, 50, -1400), 0.0) != 0.0 and absf(z.steer_input(Vector3(0, 50, -1400), PI)) < 0.01,
		"virage de retour : vers le centre, nul si déjà orienté vers le centre")


func _heading_delta(a: PlayerAircraft, input: Vector2, seconds: float) -> float:
	var total: float = 0.0
	a.input_vector = input
	for i: int in int(round(seconds / DT)):
		var h0: float = a.heading
		a.step(DT)
		total += wrapf(a.heading - h0, -PI, PI)
	return total


func _test_aircraft() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	var p: AircraftFlightProfile = a.profile
	var start := Vector3(0, 100, 0)

	# Croisière : vitesse constante selon l'axe avant local.
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2.ZERO, 2.0)
	var d: Vector3 = a.position - start
	_expect(is_equal_approx(d.length(), p.forward_speed * int(2.0 / DT) * DT) and d.normalized().is_equal_approx(Vector3.FORWARD),
		"croisière sans entrée : 40 m/s tout droit (%.2f m)" % d.length())
	_expect(is_equal_approx(a.heading, 0.0) and is_equal_approx(a.pitch, 0.0), "aucune dérive de cap ni d'assiette")

	# La vitesse suit TOUJOURS l'axe avant local, à vitesse de croisière, pendant toute manœuvre.
	var aligned: bool = true
	var constant: bool = true
	for input: Vector2 in [Vector2(1, 0), Vector2(-1, 0.6), Vector2(0.4, -1), Vector2(1, 1)]:
		a.input_vector = input
		for i: int in 40:
			var before: Vector3 = a.position
			a.step(DT)
			aligned = aligned and a.velocity.normalized().dot(-a.global_basis.z) > 0.9999
			constant = constant and absf((a.position - before).length() - p.forward_speed * DT) < 0.001
	_expect(aligned, "vitesse alignée sur l'axe avant local (avec roulis)")
	_expect(constant, "vitesse de croisière conservée pendant les manœuvres")

	# Virages gauche/droite et changement de cap complet à 360°.
	a.reset_orientation(start, 0.0)
	_expect(_heading_delta(a, Vector2(1, 0), 1.0) < -deg_to_rad(40.0), "joystick à droite : virage à droite (cap décroissant)")
	a.reset_orientation(start, 0.0)
	_expect(_heading_delta(a, Vector2(-1, 0), 1.0) > deg_to_rad(40.0), "joystick à gauche : virage à gauche")
	a.reset_orientation(start, 0.0)
	var full: float = _heading_delta(a, Vector2(1, 0), 6.0)
	_expect(full < -TAU, "virage complet à 360° en moins de 6 s (%.0f°)" % rad_to_deg(full))
	# Demi-tour : la trajectoire s'inverse réellement.
	a.reset_orientation(start, 0.0)
	var f0: Vector3 = a.forward()
	var turned: float = 0.0
	a.input_vector = Vector2(-1, 0)
	while turned < PI and turned < 10.0:
		var h0: float = a.heading
		a.step(DT)
		turned += wrapf(a.heading - h0, -PI, PI)
	a.input_vector = Vector2.ZERO
	for i: int in 60:
		a.step(DT)
	_expect(a.velocity.normalized().dot(f0) < -0.9, "demi-tour : l'avion vole dans la direction opposée")

	# Montée / descente et assiette bornée.
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2(0, 1), 1.0)
	_expect(a.pitch > deg_to_rad(20.0) and a.position.y > start.y + 5.0, "joystick haut : montée (%.1f°)" % rad_to_deg(a.pitch))
	_simulate(a, Vector2(0, 1), 4.0)
	_expect(a.pitch <= deg_to_rad(p.max_climb_degrees) + 0.0001, "assiette de montée bornée à %d°" % p.max_climb_degrees)
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2(0, -1), 1.0)
	_expect(a.pitch < -deg_to_rad(20.0) and a.position.y < start.y - 5.0, "joystick bas : descente")

	# Roulis réel en virage.
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2(1, 0), 1.0)
	_expect(a.bank < -deg_to_rad(30.0) and a.global_basis.x.y < -0.4,
		"virage à droite : roulis réel aile droite basse (%.0f°)" % rad_to_deg(a.bank))
	_expect(absf(a.bank) <= deg_to_rad(p.max_bank_degrees) + 0.0001, "roulis ≤ max")
	_simulate(a, Vector2(-1, 0), 1.5)
	_expect(a.bank > deg_to_rad(30.0), "virage à gauche : roulis inverse")

	# Retour progressif à l'horizontale au relâchement.
	_simulate(a, Vector2(-1, 1), 1.0)
	_simulate(a, Vector2.ZERO, 3.0)
	_expect(absf(a.bank) < deg_to_rad(1.0) and absf(a.pitch) < deg_to_rad(1.0),
		"joystick relâché : retour à l'horizontale (roulis %.2f°, assiette %.2f°)" % [rad_to_deg(a.bank), rad_to_deg(a.pitch)])
	# ... qui n'empêche jamais une commande volontaire, même faible.
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2(0, 0.12), 3.0)
	_expect(a.pitch > deg_to_rad(15.0), "faible commande de montée tenue : l'assiette monte (%.1f°)" % rad_to_deg(a.pitch))
	var last_pitch: float = a.pitch
	_simulate(a, Vector2(0, 0.12), 1.0)
	_expect(a.pitch >= last_pitch - 0.0001, "aucun retour à plat pendant la commande")

	# Option de commandes inversées.
	a.reset_orientation(start, 0.0)
	a.invert_vertical = true
	_simulate(a, Vector2(0, 1), 1.0)
	_expect(a.pitch < -deg_to_rad(20.0), "commandes inversées : haut = descendre")
	a.invert_vertical = false

	# Entrée hors norme bornée.
	a.reset_orientation(start, 0.0)
	_simulate(a, Vector2(5, 0), 2.0)
	_expect(absf(a.yaw_rate) <= deg_to_rad(p.turn_rate_degrees) + 0.0001, "vitesse de virage plafonnée")
	_expect(a.get_node("Visual").rotation.is_zero_approx(), "modèle sans rotation propre hors esquive")
	a.queue_free()
	await process_frame


func _test_zone_limits() -> void:
	var a: PlayerAircraft = _new_aircraft()
	await process_frame
	var z: FlightZone = a.zone
	var h: AircraftHealth = a.get_node("Health")

	# Rayon : cap vers l'extérieur, joystick au neutre puis contre le retour.
	for adversarial: bool in [false, true]:
		a.reset_orientation(Vector3(0, 100, -(z.radius - 400.0)), 0.0)  # cap 0 = -Z = vers l'extérieur
		var max_d: float = 0.0
		var max_step: float = 0.0
		for i: int in int(40.0 / DT):
			if adversarial:
				a.input_vector = Vector2(-z.steer_input(a.position, a.heading), 0.0)
			var before: Vector3 = a.position
			a.step(DT)
			max_d = maxf(max_d, z.horizontal_distance(a.position))
			max_step = maxf(max_step, (a.position - before).length())
		_expect(max_d <= z.radius, "rayon de 1500 m jamais dépassé%s (max %.0f m)" % [" en luttant contre le retour" if adversarial else "", max_d])
		_expect(max_step <= a.profile.forward_speed * DT + 0.001, "retour progressif : ni téléport ni à-coup")
	a.input_vector = Vector2.ZERO
	_expect(a.forward().dot(-a.position.normalized()) > 0.0, "après le retour, l'avion se dirige vers la zone")

	# Plafond infranchissable, poussée progressive.
	a.reset_orientation(Vector3(0, z.ceiling - 30.0, 0), 0.0)
	var max_y: float = 0.0
	for i: int in int(8.0 / DT):
		a.input_vector = Vector2(0, 1)
		a.step(DT)
		max_y = maxf(max_y, a.position.y)
	_expect(max_y <= z.ceiling + 0.0001, "plafond jamais dépassé (max %.1f m)" % max_y)

	# Eau : jamais traversée, dégâts au contact puis à intervalle, aucune remontée assistée.
	h.reset()
	var contacts: Array[float] = []
	a.water_contact.connect(func(dmg: float) -> void: contacts.append(dmg))
	a.reset_orientation(Vector3(0, 6, 0), 0.0)
	var min_y: float = 999.0
	a.input_vector = Vector2(0, -1)
	var t_contact: float = -1.0
	var t: float = 0.0
	while t < 3.0:
		a.step(DT)
		t += DT
		min_y = minf(min_y, a.position.y)
		if t_contact < 0.0 and not contacts.is_empty():
			t_contact = t
			# Règle validée (2026-12-13) : plonger dans l'eau = l'avion s'abîme, fin de partie.
			_expect(z.water_damage >= h.profile.max_resistance and h.state == AircraftHealth.State.DESTROYED,
				"premier contact avec l'eau : avion détruit (%d de dégâts)" % z.water_damage)
	_expect(min_y >= z.min_altitude() - 0.0001, "l'eau n'est jamais traversée (min %.3f m)" % min_y)
	_expect(contacts.size() >= 2 and contacts.size() <= int((3.0 - t_contact) / z.water_damage_interval) + 1,
		"contact prolongé : dégâts répétés toutes les %.1f s (%d contacts)" % [z.water_damage_interval, contacts.size()])
	a.input_vector = Vector2.ZERO
	var y_surface: float = a.position.y
	for i: int in 60:
		a.step(DT)
	_expect(a.position.y <= y_surface + 0.001, "aucune remontée assistée sans commande")
	a.input_vector = Vector2(0, 1)
	for i: int in 60:
		a.step(DT)
	_expect(a.position.y > y_surface + 1.0 and not a.touching_water, "le joueur remonte en tirant le joystick")
	# Rebonds rapides sur l'eau (pouce qui tremble) : jamais plus d'un dégât par intervalle.
	contacts.clear()
	a.reset_orientation(Vector3(0, 50, 0), 0.0)
	a.input_vector = Vector2(0, -1)
	var touches: int = 0
	for frame_i: int in int(2.0 / DT):
		if frame_i % 4 == 0:
			# Décolle légèrement puis replonge : nouveau contact toutes les 4 frames.
			a.position.y = z.min_altitude() + 0.6
			a.pitch = deg_to_rad(-20.0)
		var was: bool = a.touching_water
		a.step(DT)
		if a.touching_water and not was:
			touches += 1
	var max_hits: int = int(2.0 / z.water_damage_interval) + 1
	_expect(touches >= 20 and contacts.size() >= 1 and contacts.size() <= max_hits,
		"%d rebonds sur l'eau en 2 s : au plus %d dégâts (%d)" % [touches, max_hits, contacts.size()])
	a.input_vector = Vector2.ZERO
	a.queue_free()
	await process_frame


func _test_camera() -> void:
	var a: PlayerAircraft = _new_aircraft()
	var cam := ChaseCamera.new()
	root.add_child(cam)
	await process_frame
	cam.set_process(false)
	a.reset_orientation(Vector3(0, 150, 0), 0.0)
	cam.set_target(a)
	_expect(cam.global_position.is_equal_approx(a.global_position + a.flight_basis() * cam.offset),
		"caméra en position d'équilibre (repère de trajectoire)")
	_expect(cam.offset.y > 0.0 and cam.offset.z > 0.0, "caméra derrière et surélevée")

	# Manœuvres 3D enchaînées : distance constante, avion toujours visé, sans à-coup.
	var dist_ok: bool = true
	var in_view: bool = true
	var max_jerk: float = 0.0
	var max_rot: float = 0.0
	var prev_step := Vector3.ZERO
	var prev_pos: Vector3 = cam.global_position
	var prev_q: Quaternion = cam.global_basis.get_rotation_quaternion()
	var climb_view: float = 0.0
	var n: int = 0
	for input: Vector2 in [Vector2(1, 0), Vector2(1, 0.7), Vector2(-1, -0.6), Vector2(0, 1), Vector2.ZERO]:
		a.input_vector = input
		for i: int in int(2.0 / DT):
			a.step(DT)
			cam.follow(DT)
			var step_vec: Vector3 = cam.global_position - prev_pos
			if n > 0:
				max_jerk = maxf(max_jerk, (step_vec - prev_step).length())
			n += 1
			prev_step = step_vec
			prev_pos = cam.global_position
			var q: Quaternion = cam.global_basis.get_rotation_quaternion()
			max_rot = maxf(max_rot, prev_q.angle_to(q))
			prev_q = q
			dist_ok = dist_ok and absf(cam.global_position.distance_to(a.global_position) - cam.offset.length()) < 0.001
			var to_plane: Vector3 = (a.global_position - cam.global_position).normalized()
			in_view = in_view and (-cam.global_basis.z).dot(to_plane) > 0.9 and cam.is_position_in_frustum(a.global_position)
		if input == Vector2(0, 1):
			climb_view = (-cam.global_basis.z).y
	_expect(dist_ok, "distance de poursuite constante pendant toutes les manœuvres")
	_expect(in_view, "l'avion reste au centre du champ (virages, montées, descentes)")
	_expect(max_jerk < 0.05, "mouvement caméra sans à-coup (Δ² max %.4f m)" % max_jerk)
	_expect(max_rot < deg_to_rad(4.0), "rotation caméra fluide (max %.2f°/frame)" % rad_to_deg(max_rot))
	_expect(climb_view > 0.5, "caméra non bloquée à l'horizontale : vise vers le haut en montée (%.2f)" % climb_view)

	# Changement de cap complet : la caméra se replace derrière l'avion.
	a.reset_orientation(Vector3(0, 150, 0), 0.0)
	cam.snap()
	a.input_vector = Vector2(1, 0)
	for i: int in int(2.6 / DT):
		a.step(DT)
		cam.follow(DT)
	a.input_vector = Vector2.ZERO
	for i: int in int(1.5 / DT):
		a.step(DT)
		cam.follow(DT)
	_expect(a.forward().dot(Vector3.FORWARD) < -0.5, "l'avion a fait demi-tour")
	_expect((-cam.global_basis.z).dot(a.forward()) > 0.95, "après le demi-tour, la caméra est derrière l'avion")

	# Roulis partiel.
	a.input_vector = Vector2(1, 0)
	for i: int in int(1.5 / DT):
		a.step(DT)
		cam.follow(DT)
	# Inclinaison de l'horizon caméra = angle de son axe droit sous le plan horizontal du repère.
	var cam_tilt: float = asin(clampf(cam.global_basis.x.dot(a.flight_basis().y), -1.0, 1.0))
	var plane_tilt: float = asin(clampf(a.global_basis.x.dot(a.flight_basis().y), -1.0, 1.0))
	_expect(plane_tilt < 0.0 and cam_tilt < 0.0 and absf(cam_tilt) < absf(plane_tilt) * 0.5,
		"la caméra reprend une fraction du roulis, même sens (%.1f° pour %.1f°)" % [rad_to_deg(cam_tilt), rad_to_deg(plane_tilt)])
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
	var start: Vector3 = a.position
	for i: int in 10:
		await process_frame
	_expect((a.position - start).dot(a.forward()) > 0.0, "l'avion avance selon son cap dans la scène")
	var cam: Camera3D = scene.get_node("ChaseCamera")
	_expect(cam.current, "caméra de poursuite active")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.PAUSED and paused, "pause via bouton")
	var zp: Vector3 = a.position
	for i: int in 5:
		await process_frame
	_expect(a.position.is_equal_approx(zp), "avion figé en pause")
	scene.call("_toggle_pause")
	_expect(gm.current_state == gm.State.PLAYING and not paused, "reprise")
	# Repères en grille recyclée autour de l'avion, quel que soit le cap.
	# Dans la scène, les bâtons sont masqués (décors = repères) ; la logique de grille
	# reste vérifiée sur une instance autonome qui les affiche.
	var scene_mk: ReferenceMarkers = scene.get("markers")
	_expect(scene_mk != null and not scene_mk.visible and not scene_mk.show_markers, "scène : bâtons de repère masqués")
	var mk := ReferenceMarkers.new()
	scene.add_child(mk)
	mk.set_target(a)
	_expect(mk != null and mk.multimesh.instance_count == mk.grid_size * mk.grid_size,
		"repères : une seule MultiMesh de %d bouées (1 draw call)" % (mk.grid_size * mk.grid_size))
	var around: bool = true
	var on_water: bool = true
	for spot: Vector3 in [Vector3(800, 60, -600), Vector3(-1200, 30, 400), Vector3(37, 200, 1333)]:
		a.reset_orientation(spot, 2.0)
		mk.update_markers()
		for i: int in mk.multimesh.instance_count:
			var m: Vector3 = mk.marker_position(i)
			around = around and absf(m.x - spot.x) <= mk.span() * 0.5 + 0.01 and absf(m.z - spot.z) <= mk.span() * 0.5 + 0.01
			on_water = on_water and is_equal_approx(m.y, mk.marker_size.y * 0.5)
	_expect(around, "repères recentrés autour de l'avion dans toutes les directions")
	_expect(on_water, "repères posés sur l'eau")
	mk.queue_free()
	await process_frame
	var ocean: Node3D = scene.get_node("Ocean")
	_expect(is_equal_approx(ocean.global_position.x, a.global_position.x) and is_equal_approx(ocean.global_position.z, a.global_position.z),
		"l'océan suit l'avion")
	# Réapparition de test : centre de la zone, à plat.
	a.reset_orientation(Vector3(900, 3, 900), 1.0)
	scene.call("respawn_for_test")
	_expect(a.position.is_equal_approx(scene.get("RESPAWN_POSITION")) and a.pitch == 0.0 and a.bank == 0.0,
		"réapparition au centre de la zone, à plat")
	scene.queue_free()
	await process_frame
