class_name WindProfile
extends Resource
## Vent de la carte : dérive des fumées et des nuages, sens des vagues, secousses de l'avion.
## Purement visuel : la trajectoire de l'avion et des menaces n'est pas modifiée.

## Direction d'où le vent pousse, en degrés autour de l'axe vertical (0 = vers -Z).
@export_range(0.0, 360.0, 1.0) var direction_degrees: float = 60.0
## Vitesse moyenne (m/s).
@export_range(0.0, 40.0, 0.5) var speed: float = 7.0
## Amplitude des rafales, en fraction de la vitesse moyenne.
@export_range(0.0, 1.0, 0.05) var gust_strength: float = 0.45
## Période moyenne d'une rafale (s).
@export_range(0.5, 30.0, 0.5) var gust_period: float = 5.0
## Secousse maximale de l'avion en rafale (degrés de roulis/tangage visuels).
@export_range(0.0, 10.0, 0.1) var buffet_degrees: float = 1.6


func direction() -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(direction_degrees)) * Vector3.FORWARD


## Facteur de rafale entre 1 - gust_strength et 1 + gust_strength, lisse dans le temps.
func gust(time: float) -> float:
	var w: float = TAU / gust_period
	var n: float = 0.6 * sin(time * w) + 0.4 * sin(time * w * 2.37 + 1.3)
	return 1.0 + gust_strength * n


func velocity(time: float) -> Vector3:
	return direction() * speed * gust(time)
