class_name Courier
extends Node3D
## Avion courrier à filer. Boucle ondulante dans la zone dégagée, à une vitesse
## légèrement inférieure à celle du joueur : on peut toujours le rattraper.

const MODEL := preload("res://assets/fleet/corbeau.glb")
const FLAME := preload("res://scripts/aircraft/engine_effect.gd")
const RADIUS := 375.0
const SPEED_SHARE := 0.93
## Champ de vision : devant lui, et tout autour de très près.
const SIGHT_RANGE := 280.0
const SIGHT_DOT := 0.3

var angle: float = 0.0
var forward := Vector3.FORWARD


func _init() -> void:
	var body := MODEL.instantiate() as Node3D
	body.scale = Vector3.ONE * 2.6
	add_child(body)
	for x: float in [-0.34, 0.34]:
		var flame := FLAME.new()
		flame.position = Vector3(x, 0, 4.3)
		flame.radius = 0.3
		flame.base_length = 2.2
		flame.color = Color(1.0, 0.25, 0.2)
		add_child(flame)


static func path(a: float) -> Vector3:
	var r := RADIUS + 55.0 * sin(a * 3.0)
	return Vector3(cos(a) * r, 92.0 + 34.0 * sin(a * 2.0), sin(a) * r)


func reset() -> void:
	angle = 0.0
	_place()


func step(delta: float, speed: float) -> void:
	angle += speed * SPEED_SHARE * delta / RADIUS
	_place()


func _place() -> void:
	position = path(angle)
	var ahead := path(angle + 0.02)
	forward = (ahead - position).normalized()
	var turn := path(angle + 0.12) - ahead
	var roll := clampf(forward.cross(turn.normalized()).y * 3.0, -0.8, 0.8)
	basis = Basis.looking_at(forward, Vector3.UP) * Basis(Vector3.BACK, roll)


## Position relative du poursuivant : dans son dos et à bonne distance.
func is_shadowed_by(point: Vector3, near: float, far: float) -> bool:
	var offset := point - position
	var distance := offset.length()
	return distance >= near and distance <= far and offset.normalized().dot(forward) < 0.0


func sees(point: Vector3, near: float) -> bool:
	var offset := point - position
	var distance := offset.length()
	return distance < near or (distance < SIGHT_RANGE and offset.normalized().dot(forward) > SIGHT_DOT)
