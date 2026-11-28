class_name ThreatProfile
extends Resource
## Paramètres d'une menace (données uniquement, aucun comportement).
## Valeurs PROVISOIRES à équilibrer. Unités : mètres, secondes, degrés.

## Vitesse au lancement.
@export_range(0.0, 300.0, 0.5) var initial_speed: float = 30.0
## Vitesse maximale.
@export_range(1.0, 300.0, 0.5) var max_speed: float = 60.0
## Accélération (unités/s²).
@export_range(0.0, 300.0, 0.5) var acceleration: float = 30.0
## Vitesse de virage maximale (°/s). Bornée pour rester évitable.
@export_range(0.0, 720.0, 1.0) var turn_rate_degrees: float = 60.0
## Demi-angle du cône de verrouillage (°). Cible hors cône = verrouillage perdu, définitivement.
@export_range(1.0, 180.0, 1.0) var lock_cone_degrees: float = 70.0
## Distance maximale de poursuite (portée). Au-delà, la menace vole droit.
@export_range(1.0, 2000.0, 1.0) var tracking_range: float = 400.0
## Dégâts infligés à l'impact.
@export_range(0.0, 1000.0, 1.0) var damage: float = 30.0
## Durée de vie (s) avant autodestruction.
@export_range(0.1, 60.0, 0.1) var lifetime: float = 8.0
## Rayon de la zone d'impact.
@export_range(0.05, 10.0, 0.05) var hit_radius: float = 0.6
## Délai avant activation de la poursuite (s) : phase de lancement lisible.
@export_range(0.0, 10.0, 0.05) var arming_delay: float = 0.0
## Amplitude latérale d'oscillation (m), 0 = trajectoire pure.
@export_range(0.0, 20.0, 0.1) var wobble_amplitude: float = 0.0
## Fréquence d'oscillation (Hz).
@export_range(0.0, 10.0, 0.05) var wobble_frequency: float = 0.0
## Guidage thermique : la menace peut être détournée par un leurre (Flare).
@export var heat_seeking: bool = false
## Guidage anticipé (0 = poursuite pure, 1 = vise le point d'interception estimé).
## Missiles : 1. En poursuite pure, un missile lancé de face sature son virage dans
## les derniers mètres et rate un avion qui vole droit (diagnostic du 2026-11-27).
@export_range(0.0, 1.5, 0.05) var lead_factor: float = 0.0
