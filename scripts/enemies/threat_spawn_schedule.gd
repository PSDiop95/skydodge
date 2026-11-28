class_name ThreatSpawnSchedule
extends Resource
## Rythme d'apparition et placement des menaces. Phase 3 : rythme FIXE de test
## (la difficulté progressive appartient à la Phase 5). Décalages exprimés dans le
## repère du CAP du joueur : X droite, Y haut, Z négatif = devant.

## Intervalles (s) entre deux apparitions, par type. 0 = type désactivé.
@export var air_to_air_interval: float = 6.0
@export var surface_to_air_interval: float = 9.0
@export var kamikaze_interval: float = 5.0
## Délai avant la première apparition (s).
@export var initial_delay: float = 3.0
## Nombre maximal de menaces actives simultanément (tous types).
@export_range(1, 32, 1) var max_active: int = 6

## Missile air-air : apparaît devant, sur un flanc (X signé aléatoirement).
@export var air_to_air_offset: Vector3 = Vector3(28.0, 4.0, -170.0)
## Missile sol-air : lanceur au sol devant, X aléatoire dans ±spread.
@export var surface_to_air_distance: float = 230.0
@export var surface_to_air_spread: float = 10.0
## Drone : apparaît loin devant, X/Y aléatoires dans ±spread autour du joueur.
@export var kamikaze_distance: float = 200.0
@export var kamikaze_spread: Vector2 = Vector2(10.0, 5.0)
