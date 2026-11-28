class_name AircraftFlightProfile
extends Resource
## Réglages de pilotage arcade en vol libre 3D. Aucune physique réaliste :
## le joystick commande des vitesses de rotation (cap, assiette), l'avion avance
## toujours selon son axe avant local à sa vitesse de croisière.

## Vitesse de croisière minimale (m/s), selon l'axe avant local. Pas de freinage.
@export_range(5.0, 200.0, 0.5) var forward_speed: float = 40.0
## Vitesse de virage (lacet) à plein joystick (°/s).
@export_range(5.0, 360.0, 1.0) var turn_rate_degrees: float = 70.0
## Vitesse de montée/descente (tangage) à plein joystick (°/s).
@export_range(5.0, 360.0, 1.0) var pitch_rate_degrees: float = 55.0
## Angle de montée/descente maximal (°). Borné sous 90° : pas de boucle (arcade).
@export_range(10.0, 85.0, 1.0) var max_climb_degrees: float = 70.0
## Réactivité des vitesses de rotation (1/s). Plus haut = plus nerveux.
@export_range(0.5, 30.0, 0.1) var rate_responsiveness: float = 6.0
## Roulis réel maximal en virage (°).
@export_range(0.0, 85.0, 1.0) var max_bank_degrees: float = 60.0
## Réactivité du roulis (1/s).
@export_range(0.5, 30.0, 0.1) var bank_responsiveness: float = 5.0
## Retour à l'horizontale (°/s) de l'assiette quand l'axe vertical du joystick est
## au neutre. Ne s'applique jamais pendant une commande volontaire.
@export_range(0.0, 180.0, 1.0) var level_rate_degrees: float = 35.0
## En dessous de cette amplitude, un axe du joystick est considéré au neutre.
@export_range(0.0, 0.5, 0.01) var input_deadzone: float = 0.08
