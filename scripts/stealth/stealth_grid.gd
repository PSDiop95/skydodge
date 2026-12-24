class_name StealthGrid
extends Node3D
## Dispositif ennemi d'une opération : zone principale, bouées radar et sentinelles.
## Calcule qui voit l'avion ; RadarWatch en fait une jauge.

const PICKET_MODEL := preload("res://assets/fleet/radar_buoy.glb")
## Remplissage de la jauge par un projecteur (par seconde).
const BEAM_EXPOSURE := 0.4
const PICKET_ALONG: Array[float] = [330.0, 540.0, 720.0]
const PICKET_SIDE := 95.0
const CRASH_DAMAGE := 45.0

var main: RadarField
var pickets: Array[RadarField] = []
var sentinels: Array[Sentinel] = []
var beam_on := false
var _mission: MissionDefinition


func build(mission: MissionDefinition, target: Vector3, scenery: OceanScenery) -> void:
	_mission = mission
	main = RadarField.new(mission.watch_radius, mission.cover_altitude)
	add_child(main)
	var flat := Vector3(target.x, 0, target.z)
	var axis := flat.normalized()
	var side := Vector3(-axis.z, 0, axis.x)
	for i: int in mission.pickets:
		var along := minf(PICKET_ALONG[i], flat.length() - 260.0 + 60.0 * i)
		var at := axis * along + side * PICKET_SIDE * (1.0 if i % 2 == 0 else -1.0)
		var buoy := PICKET_MODEL.instantiate() as Node3D
		add_child(buoy)
		buoy.position = at
		scenery.register_buoy(buoy)
		var field := RadarField.new(mission.picket_radius, mission.picket_altitude)
		add_child(field)
		field.position = at
		pickets.append(field)
	# Le premier drone part de côté : jamais dans l'axe d'arrivée du joueur.
	var arrival := atan2(-axis.z, -axis.x)
	for i: int in mission.sentinels:
		var drone := Sentinel.new(210.0 + 75.0 * i, arrival + PI * 0.5 + TAU * i / mission.sentinels, 1.0 if i % 2 == 0 else -1.0)
		add_child(drone)
		sentinels.append(drone)


func reset(target: Vector3) -> void:
	main.show()
	for field: RadarField in pickets:
		field.set_alert(0.0)
	for drone: Sentinel in sentinels:
		drone.center = target
		drone.reset()
	follow(target)


func follow(target: Vector3) -> void:
	main.position = Vector3(target.x, 0, target.z)
	for drone: Sentinel in sentinels:
		drone.center = target


## Vrai si une bouée voit l'avion (dans son rayon, au-dessus de son plafond ou en boost).
func picket_sees(point: Vector3, boosting: bool) -> bool:
	for field: RadarField in pickets:
		if field.covers(point) and (point.y >= field.ceiling or boosting):
			return true
	return false


## Fait avancer les drones. Retourne l'exposition ajoutée pendant `delta`.
func step(delta: float, point: Vector3) -> float:
	beam_on = false
	for drone: Sentinel in sentinels:
		drone.step(delta)
		if drone.sees(point):
			beam_on = true
	return BEAM_EXPOSURE * delta if beam_on else 0.0


## Drone percuté par l'avion, null sinon.
func collision(point: Vector3) -> Sentinel:
	for drone: Sentinel in sentinels:
		if drone.alive and drone.global_position.distance_to(point) < Sentinel.CRASH_RADIUS:
			return drone
	return null


func set_alert(amount: float) -> void:
	main.set_alert(amount)
	for field: RadarField in pickets:
		field.set_alert(amount)


func ceiling_at(point: Vector3) -> float:
	for field: RadarField in pickets:
		if field.covers(point):
			return field.ceiling
	return main.ceiling
