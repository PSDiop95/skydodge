class_name AircraftFlightProfile
extends Resource
## Réglages de pilotage arcade d'un avion. Aucune physique réaliste :
## vitesses cibles + temps de réponse exponentiel.

## Vitesse d'avancement constante (unités/s, axe -Z).
@export_range(5.0, 200.0, 0.5) var forward_speed: float = 40.0
## Vitesse latérale maximale (unités/s).
@export_range(1.0, 60.0, 0.5) var lateral_speed: float = 14.0
## Vitesse verticale maximale (unités/s).
@export_range(1.0, 60.0, 0.5) var vertical_speed: float = 10.0
## Réactivité du déplacement (1/s). Plus haut = plus nerveux.
@export_range(0.5, 30.0, 0.1) var responsiveness: float = 7.0
## Roulis visuel maximal en virage, en degrés.
@export_range(0.0, 80.0, 1.0) var max_bank_degrees: float = 45.0
## Tangage visuel maximal en montée/descente, en degrés.
@export_range(0.0, 45.0, 1.0) var max_pitch_degrees: float = 14.0
## Lacet visuel maximal en virage, en degrés.
@export_range(0.0, 30.0, 1.0) var max_yaw_degrees: float = 6.0
## Réactivité de l'inclinaison visuelle (1/s).
@export_range(0.5, 30.0, 0.1) var tilt_responsiveness: float = 8.0
