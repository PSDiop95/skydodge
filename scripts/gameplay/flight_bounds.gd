class_name FlightBounds
extends Resource
## Volume de vol autorisé, transversal à l'axe d'avancement (X latéral, Y altitude).

@export var min_x: float = -12.0
@export var max_x: float = 12.0
@export var min_y: float = 3.0
@export var max_y: float = 18.0


func clamp_position(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, min_x, max_x), clampf(p.y, min_y, max_y), p.z)


func contains(p: Vector3, tolerance: float = 0.0001) -> bool:
	return p.x >= min_x - tolerance and p.x <= max_x + tolerance \
		and p.y >= min_y - tolerance and p.y <= max_y + tolerance


func center() -> Vector2:
	return Vector2((min_x + max_x) * 0.5, (min_y + max_y) * 0.5)
