class_name ScoreProfile
extends Resource
## Règles de score du mode Survie (données uniquement). Valeurs validées le 2026-11-28.

## Points de survie par seconde de vol (score de base = floor(temps × valeur)).
@export_range(0.0, 1000.0, 1.0) var points_per_second: float = 10.0
## Menace qui disparaît sans avoir touché l'avion (verrouillage perdu, leurre,
## durée de vie, éloignement), sans esquive réussie sur elle.
@export_range(0, 10000, 1) var avoided_bonus: int = 25
## Esquive réussie (menace passée dans la fenêtre de protection, signal impact_avoided).
## Attribuée immédiatement ; remplace le bonus d'évitement de cette menace (jamais cumulés).
@export_range(0, 10000, 1) var dodge_bonus: int = 15
