class_name DodgeProfile
extends Resource
## Réglages de l'esquive (données uniquement). Valeurs initiales validées le 2026-11-27.

## Durée de la manœuvre (s).
@export_range(0.05, 3.0, 0.01) var duration: float = 0.45
## Fenêtre d'invulnérabilité centrée dans la manœuvre (s). 0 = aucune protection.
## Toujours bornée par `duration`.
@export_range(0.0, 3.0, 0.01) var invulnerability_duration: float = 0.20
## Temps de recharge après la fin de la manœuvre (s).
@export_range(0.0, 30.0, 0.1) var cooldown: float = 3.0
## Vitesse de poussée maximale (m/s), au milieu de la manœuvre. Jamais multipliée par le boost.
@export_range(0.0, 100.0, 0.5) var thrust_speed: float = 26.0
## Longueur minimale de l'entrée joystick pour qu'elle donne la direction.
@export_range(0.0, 1.0, 0.01) var input_threshold: float = 0.25
## Roulis visuel complet effectué pendant la manœuvre (°).
@export_range(0.0, 720.0, 5.0) var roll_degrees: float = 360.0
