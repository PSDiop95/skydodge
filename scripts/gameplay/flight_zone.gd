class_name FlightZone
extends Resource
## Zone de vol libre (données + calculs purs, sans état).
## - Rayon horizontal maximal autour de l'origine : à l'approche, un virage progressif
##   ramène l'avion vers l'intérieur (ni mur, ni téléport).
## - Plafond : poussée progressive vers le bas à l'approche, plafond infranchissable.
## - Eau (limite basse) : l'avion ne la traverse pas ; chaque contact inflige des dégâts.
##   Aucune remontée assistée.

@export_range(100.0, 10000.0, 10.0) var radius: float = 1500.0
## Largeur de la bande, avant le rayon, où le virage de retour monte de 0 à 100 %.
@export_range(10.0, 2000.0, 10.0) var steer_margin: float = 350.0
## Écart de cap (°) pour lequel le virage de retour atteint le plein joystick.
@export_range(1.0, 180.0, 1.0) var steer_full_angle_degrees: float = 30.0
@export_range(10.0, 5000.0, 5.0) var ceiling: float = 400.0
## Bande sous le plafond où la poussée vers le bas monte de 0 à 100 %.
@export_range(1.0, 500.0, 1.0) var ceiling_margin: float = 60.0
@export var water_level: float = 0.0
## Hauteur minimale du centre de l'avion au-dessus de l'eau (demi-épaisseur de la hurtbox).
@export_range(0.0, 5.0, 0.05) var contact_height: float = 0.3
## Dégâts par contact avec l'eau. ≥ résistance max = l'avion s'abîme en mer (fin de partie).
@export_range(0.0, 1000.0, 1.0) var water_damage: float = 20.0
## Intervalle entre deux dégâts tant que le contact dure (s).
@export_range(0.05, 10.0, 0.05) var water_damage_interval: float = 1.0


func min_altitude() -> float:
	return water_level + contact_height


func horizontal_distance(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


## Poids (0..1) du virage de retour à la position `p`.
func steer_weight(p: Vector3) -> float:
	var start: float = radius - steer_margin
	return smoothstep(0.0, 1.0, clampf((horizontal_distance(p) - start) / steer_margin, 0.0, 1.0))


## Entrée de virage (-1..1, + = droite) qui oriente le cap `heading` vers le centre.
func steer_input(p: Vector3, heading: float) -> float:
	var to_center := Vector2(-p.x, -p.z)
	if to_center.length_squared() < 0.0001:
		return 0.0
	# Cap θ : avant = (-sin θ, 0, -cos θ) -> θ = atan2(-dx, -dz).
	var desired: float = atan2(-to_center.x, -to_center.y)
	var diff: float = wrapf(desired - heading, -PI, PI)
	# Cap qui doit augmenter = virage à gauche = entrée négative.
	return clampf(-diff / deg_to_rad(steer_full_angle_degrees), -1.0, 1.0)


## Poids (0..1) de la poussée vers le bas sous le plafond.
func ceiling_weight(p: Vector3) -> float:
	return clampf((p.y - (ceiling - ceiling_margin)) / ceiling_margin, 0.0, 1.0)


func contains(p: Vector3, radius_tolerance: float = 0.0) -> bool:
	return horizontal_distance(p) <= radius + radius_tolerance \
		and p.y >= min_altitude() - 0.0001 and p.y <= ceiling + 0.0001
