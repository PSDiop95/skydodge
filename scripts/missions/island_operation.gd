class_name IslandOperation
extends CanvasLayer
## Opération d'espionnage : approche, action (photo, frappe, écoute, filature), extraction.
## La session reste seule responsable du résultat et des primes. L'affichage est dans
## OperationHud ; le dispositif ennemi dans StealthGrid.

signal infrared_changed(active: bool)
signal detected
signal achieved
## Message de Vega à diffuser.
signal radioed(text: String)

const GOLD := UiKit.GOLD
const CYAN := UiKit.MINT
const Watch := preload("res://scripts/missions/radar_watch.gd")
const Film := preload("res://scripts/missions/recon_photo.gd")
## Temps cumulé hors de la zone de filature toléré pour la médaille (s).
const TRACE_GRACE := 5.0
const ESCORT_SIGHT_SECONDS := 1.6

var session: SurvivalSession
var pilot: PlayerAircraft
var camera: ChaseCamera
var explosions: ExplosionPool
var scenery: OceanScenery
var grid := StealthGrid.new()
var trail: SignalTrail
var courier: Courier
var station := Node3D.new()
var action := Button.new()
var ir_button := Button.new()
var zoom_button := Button.new()
var overlay: OperationHud
var watch := Watch.new()
var film := Film.new()
var target: Vector3
var focus := 0.0
var photo: bool
var infrared := false
var obscured := false
var intel := false
var approach_clear := false
var confirmation := 0.0
## Le radar principal fonctionne encore.
var radar_on := true
## Réglages de l'avion (améliorations comprises).
var focus_rate := 1.0
var exposure_rate := 1.0
var terrain := TriangleMesh.new()
var terrain_space: Transform3D
var _was_exposed := false
var _said: Dictionary = {}
var _acquired := false
var _lost_seconds := 0.0
var _blasts: Array[Dictionary] = []


func setup(run: SurvivalSession, island: MeshInstance3D, cam: ChaseCamera, pool: ExplosionPool) -> void:
	session = run
	pilot = session.aircraft as PlayerAircraft
	camera = cam
	camera.offset.x = 2.4
	process_priority = camera.process_priority + 1
	explosions = pool
	photo = session.mission.objective == MissionDefinition.Objective.PHOTO
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer = 1
	scenery = island.get_parent() as OceanScenery
	terrain = island.mesh.generate_triangle_mesh()
	terrain_space = island.global_transform.affine_inverse()
	island.add_child(station)
	var coast := island.global_position
	coast.y = 0
	station.global_position = coast - coast.normalized() * 158.0
	_build_station()
	scenery.register_station(station)
	target = station.global_position + Vector3.UP * 46.0
	_build_theatre()
	_build_controls()
	session.medal_provider = medals


# --- Construction -------------------------------------------------------------

func _build_station() -> void:
	# Socle permanent, superstructure amovible.
	var base := MeshInstance3D.new()
	var deck := CylinderMesh.new()
	deck.radial_segments = 12
	deck.height = 13
	deck.top_radius = 27
	deck.bottom_radius = 32
	base.mesh = deck
	station.get_parent().add_child(base)
	base.global_position = station.global_position + Vector3.UP * 5
	station.add_child(preload("res://assets/recon/observatory.glb").instantiate())
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("#40546a")
	base.material_override = concrete
	var compound := preload("res://assets/recon/outpost.glb").instantiate() as Node3D
	station.get_parent().add_child(compound)
	compound.global_transform = station.global_transform
	scenery.register_annex(compound)


## Dispositif ennemi, signaux et courrier, posés dans le monde du vol.
func _build_theatre() -> void:
	var mission := session.mission
	var world := scenery.get_parent()
	if mission.track_carrier:
		scenery.reset_carrier()
		_track_carrier()
	if mission.objective == MissionDefinition.Objective.TAIL:
		courier = Courier.new()
		world.add_child(courier)
		courier.reset()
		target = courier.position
	world.add_child(grid)
	grid.build(mission, target, scenery)
	if mission.signals > 0:
		trail = SignalTrail.new()
		world.add_child(trail)
		var margin := 330.0 if mission.track_carrier else 280.0
		trail.build(SignalTrail.route(target, mission.signals, margin,
			func(p: Vector3) -> bool: return scenery.hit_test(p, 22.0) != ""))
		trail.collected.connect(_on_signal)


func _build_controls() -> void:
	overlay = OperationHud.new()
	add_child(overlay)
	overlay.bind(self)
	_place_bottom(action, -205, 205)
	UiKit.dress(action, "primary", 29)
	action.pressed.connect(execute)
	camera.optical_target = target
	_place_bottom(zoom_button, -405, -222)
	UiKit.dress(zoom_button, "secondary", 28)
	zoom_button.pressed.connect(cycle_zoom)
	add_child(ir_button)
	ir_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ir_button.visible = session.mission.night
	ir_button.position = Vector2(40, 338)
	ir_button.size = Vector2(272, 92)
	UiKit.dress(ir_button, "secondary", 29)
	ir_button.pressed.connect(toggle_ir)


func _place_bottom(button: Button, left: float, right: float) -> void:
	add_child(button)
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.anchor_left = 0.55
	button.anchor_right = 0.55
	button.anchor_top = 1
	button.anchor_bottom = 1
	button.offset_left = left
	button.offset_right = right
	button.offset_top = -190
	button.offset_bottom = -82


# --- Cycle de la partie -------------------------------------------------------

func begin() -> void:
	_set_ir(false)
	watch = Watch.new()
	watch.sensitivity = exposure_rate
	film = Film.new()
	approach_clear = false
	_said.clear()
	_blasts.clear()
	_was_exposed = false
	_acquired = false
	_lost_seconds = 0.0
	confirmation = 0
	focus = 0
	action.visible = not session.mission.is_shadowing()
	action.disabled = true
	radar_on = courier == null
	camera.optical_zoom = 1
	zoom_button.visible = photo
	zoom_button.text = "ZOOM ×1"
	station.visible = radar_on
	session.director.stop()
	show()
	set_process(true)
	if session.mission.track_carrier:
		scenery.reset_carrier()
		_track_carrier()
	if courier:
		courier.reset()
		target = courier.position
		var behind := courier.position - courier.forward * 150.0 + Vector3.UP * 12.0
		pilot.reset_orientation(behind, atan2(-courier.forward.x, -courier.forward.z))
	else:
		pilot.reset_orientation(Vector3(0, 100, 0), atan2(-target.x, -target.z))
	grid.reset(target)
	grid.main.visible = radar_on
	if trail:
		trail.reset()
	camera.snap()
	AudioCue.music(&"stealth")
	_process(0)


func finish(result: Dictionary) -> void:
	camera.optical_zoom = 1
	if photo and result.get("mission_status") == "completed":
		film.archive(session.mission.id)
	hide()
	set_process(false)


## Médailles de la partie réussie (masque MissionDefinition.Medal).
func medals() -> int:
	var won: int = MissionDefinition.Medal.OBJECTIVE
	var ghost: bool = approach_clear if session.mission.objective == MissionDefinition.Objective.STRIKE else not watch.detected
	if ghost:
		won |= MissionDefinition.Medal.GHOST
	if (trail.is_complete() if trail else _lost_seconds <= TRACE_GRACE):
		won |= MissionDefinition.Medal.SIGNALS
	return won


func _track_carrier() -> void:
	target = scenery.carrier.global_position + Vector3.UP * 14
	camera.optical_target = target


# --- Commandes ----------------------------------------------------------------

func toggle_ir() -> void:
	if session.mission.night and session.is_running() and not get_tree().paused:
		_set_ir(not infrared)


func _set_ir(active: bool) -> void:
	infrared = active
	ir_button.text = "IR   •   ACTIF" if active else "ACTIVER IR"
	ir_button.modulate = CYAN if active else GOLD
	infrared_changed.emit(active)
	if session.mission.night and not active and not session.mission.is_shadowing():
		focus = 0
		action.disabled = true


func cycle_zoom() -> void:
	if not photo or not session.is_running() or session.mission_tracker.stage != 0 or get_tree().paused:
		return
	Film.prepare(self, camera)
	camera.optical_zoom = 1 if camera.optical_zoom == 4 else camera.optical_zoom * 2
	zoom_button.text = "ZOOM ×%d" % camera.optical_zoom


func _input(event: InputEvent) -> void:
	# Seul chemin tactile de ces boutons : accepte le deuxième doigt quand le joystick
	# tient le premier, sans double appui dû à la souris émulée.
	if not visible or not (event is InputEventScreenTouch) or not event.pressed:
		return
	for entry: Array in [[ir_button, toggle_ir], [zoom_button, cycle_zoom], [action, execute]]:
		var button: Button = entry[0]
		if button.visible and not button.disabled and button.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			(entry[1] as Callable).call()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_I: toggle_ir()
		KEY_Z: cycle_zoom()
		KEY_SPACE: execute()


# --- Boucle -------------------------------------------------------------------

func _process(delta: float) -> void:
	if not session.is_running():
		return
	confirmation = maxf(0, confirmation - delta)
	overlay.queue_redraw()
	if session.mission.track_carrier:
		_track_carrier()
	if courier:
		courier.step(delta, pilot.profile.forward_speed)
		target = courier.position
	grid.follow(target)
	_step_watch(delta)
	if trail:
		trail.step(delta, pilot.global_position)
	_step_blasts(delta)
	if session.mission_tracker.stage == 1:
		_step_extraction()
	elif session.mission.is_shadowing():
		_step_shadowing(delta)
	else:
		_step_aim(delta)


func _step_watch(delta: float) -> void:
	var pos := pilot.global_position
	var range_m := pos.distance_to(target)
	obscured = false
	if radar_on and range_m <= session.mission.watch_radius:
		obscured = not terrain.intersect_segment(terrain_space * pos, terrain_space * target).is_empty()
	if grid.picket_sees(pos, pilot.is_boosting()):
		watch.step(delta, 0.0, INF, pilot.is_boosting(), false, session.mission)
	else:
		watch.step(delta, range_m if radar_on else INF, pos.y, pilot.is_boosting(), obscured, session.mission)
	var beam := grid.step(delta, pos)
	if beam > 0.0:
		watch.expose(beam)
		_say_once("beam", "Projecteur ! Sortez du faisceau.")
	if courier and session.mission_tracker.stage == 0 and courier.sees(pos, session.mission.tail_min):
		watch.expose(delta / ESCORT_SIGHT_SECONDS)
		_say_once("seen", "Il vous voit ! Repassez dans son dos.")
	var struck := grid.collision(pos)
	if struck:
		struck.destroy()
		explosions.spawn(struck.global_position, 9.0, 0.7)
		AudioCue.play(&"explosion")
		session.health.apply_damage(StealthGrid.CRASH_DAMAGE, struck)
	grid.set_alert(1.0 if watch.detected else watch.exposure)
	_announce_exposure()


func _announce_exposure() -> void:
	var hot := watch.exposure >= 0.45 and not watch.detected
	if hot and not _was_exposed:
		AudioCue.play(&"exposed")
		Haptics.pulse(40)
		if courier == null:
			_say_once("radar", "Radar accroché ! Passez sous %d mètres, sans boost." % int(grid.ceiling_at(pilot.global_position)))
	# Seuil de sortie plus bas : pas d'alarme en rafale autour de la limite.
	_was_exposed = hot or (_was_exposed and watch.exposure > 0.2)
	if watch.detected and not session.director.running:
		session.director.start()
		_raise_alarm()


func _raise_alarm() -> void:
	if _said.has("alarm"):
		return
	_said["alarm"] = true
	AudioCue.play(&"detected")
	AudioCue.music(&"danger", 0.4)
	Haptics.pulse(180)
	radioed.emit("Riposte en approche. Leurres prêts !" if session.mission_tracker.stage == 1 else "Repéré ! Intercepteurs en approche. Continuez ou décrochez.")
	detected.emit()


func _step_extraction() -> void:
	var pos := pilot.global_position
	var distance := Vector2(pos.x, pos.z).length()
	action.disabled = true
	action.visible = true
	action.text = "EXTRACTION   ·   %d m" % roundi(distance)
	if distance <= session.mission.return_radius:
		session.mission_tracker.advance_operation(1)


## Écoute et filature : la progression se fait seule tant que l'on reste en zone.
func _step_shadowing(delta: float) -> void:
	var pos := pilot.global_position
	var mission := session.mission
	var distance := pos.distance_to(target)
	var gain := 0.0
	if courier:
		if courier.is_shadowed_by(pos, mission.tail_min, mission.tail_max):
			gain = 1.0
			_acquired = true
		elif _acquired:
			_lost_seconds += delta
			gain = -0.35
	elif distance <= mission.action_range:
		# Plus près, plus clair : jusqu'à deux fois plus vite.
		gain = lerpf(2.0, 1.0, clampf(distance / mission.action_range, 0.0, 1.0))
	var before := focus
	focus = clampf(focus + gain * delta / (mission.focus_seconds * focus_rate), 0.0, 1.0)
	if before < 0.5 and focus >= 0.5:
		_say_once("half", "On les entend. Encore un peu." if courier == null else "Moitié du plan copiée. Tenez la distance.")
	if focus >= 1.0:
		_achieve()


func _step_aim(delta: float) -> void:
	var range_m := pilot.global_position.distance_to(target)
	var duration := session.mission.focus_seconds * focus_rate * (0.65 if intel else 1.0)
	var aligned := _aligned()
	var before := focus
	focus = minf(1, focus + delta / duration) if aligned else 0.0
	if before < 1 and focus >= 1:
		AudioCue.play(&"lock")
		Haptics.pulse(30)
	action.disabled = focus < 1
	action.text = _aim_text(range_m, aligned)


func _aim_text(range_m: float, aligned: bool) -> String:
	var mission := session.mission
	if mission.night and not infrared:
		return "ACTIVEZ L’IR   ·   %d m" % roundi(range_m)
	if obscured:
		return "RELIEF • CONTOURNEZ"
	if photo and mission.track_carrier and camera.optical_zoom == 1:
		return "ZOOMEZ   ·   %d m" % roundi(range_m)
	if range_m <= mission.action_range and not aligned:
		var bearing := pilot.flight_basis().inverse() * (target - pilot.global_position)
		if bearing.z > 0:
			return "DEMI-TOUR"
		if absf(bearing.x) > absf(bearing.y):
			return "VIREZ À DROITE" if bearing.x > 0 else "VIREZ À GAUCHE"
		return "MONTEZ" if bearing.y > 0 else "DESCENDEZ"
	if focus >= 1:
		return "PHOTOGRAPHIER" if photo else "FRAPPER"
	if focus > 0:
		return "CADRAGE   %d %%" % int(focus * 100)
	return "%s   ·   %d m" % ["NAVIRE" if mission.track_carrier else "RADAR", roundi(range_m)]


func _aligned() -> bool:
	var mission := session.mission
	if mission.night and not infrared:
		return false
	if photo and mission.track_carrier and camera.optical_zoom == 1:
		return false
	var offset := target - pilot.global_position
	return not obscured and offset.length() <= mission.action_range and pilot.forward().dot(offset.normalized()) >= cos(deg_to_rad(mission.aim_degrees)) and camera.is_position_in_frustum(target)


# --- Action -------------------------------------------------------------------

func execute() -> void:
	if session.mission.is_shadowing() or get_tree().paused or not session.is_running() \
			or session.mission_tracker.stage != 0 or focus < 1 or not _aligned():
		return
	approach_clear = not watch.detected
	if photo:
		film.expose(self, camera, pilot, target, camera.optical_zoom)
		AudioCue.play(&"shutter")
		Haptics.pulse(25)
	else:
		_strike()
	_achieve()


func _strike() -> void:
	explosions.spawn(target, 40, 1.3)
	AudioCue.play(&"explosion")
	camera.shake(1.0)
	Haptics.pulse(260)
	radar_on = false
	grid.main.hide()
	if session.mission.track_carrier:
		# Le navire brûle : explosions secondaires le long du pont.
		var along := scenery.carrier.global_basis.z.normalized()
		for i: int in 5:
			_blasts.append({"left": 0.35 + 0.42 * i, "offset": along * (i * 26.0 - 52.0), "size": 24.0 + 6.0 * (i % 3)})
	else:
		station.hide()
		for i: int in 3:
			_blasts.append({"left": 0.3 + 0.35 * i, "offset": Vector3(i * 14.0 - 14.0, -16.0, 8.0 - 9.0 * i), "size": 20.0})


func _step_blasts(delta: float) -> void:
	for blast: Dictionary in _blasts.duplicate():
		blast["left"] -= delta
		if blast["left"] <= 0.0:
			_blasts.erase(blast)
			explosions.spawn(target + blast["offset"], blast["size"], 1.1)
			AudioCue.play(&"explosion")


func _achieve() -> void:
	if session.mission.is_shadowing():
		approach_clear = not watch.detected
		AudioCue.play(&"lock")
	camera.optical_zoom = 1
	zoom_button.hide()
	confirmation = 2.0
	session.mission_tracker.advance_operation(0)
	radioed.emit(session.mission.radio_done)
	achieved.emit()
	if not photo and not session.mission.is_shadowing() and not session.director.running:
		session.director.start()
		_raise_alarm()
	_process(0)


func confirmation_text() -> String:
	match session.mission.objective:
		MissionDefinition.Objective.PHOTO: return "CLICHÉ ACQUIS"
		MissionDefinition.Objective.LISTEN: return "TRANSMISSION CAPTÉE"
		MissionDefinition.Objective.TAIL: return "CODES COPIÉS"
	return "NAVIRE TOUCHÉ" if session.mission.track_carrier else "RADAR DÉTRUIT"


func _on_signal(_index: int, total: int) -> void:
	# Une gamme qui monte : chaque signal donne envie du suivant.
	AudioCue.play(&"signal", pow(2.0, [0, 2, 4, 7, 9, 12, 14, 16, 19][mini(trail.count - 1, 8)] / 12.0))
	Haptics.pulse(15)
	if pilot.boost:
		pilot.boost.refill(12.0)
	if trail.count == total:
		_say_once("signals", "Tous les signaux captés. Superbe.")


func _say_once(key: String, text: String) -> void:
	if not _said.has(key):
		_said[key] = true
		radioed.emit(text)
