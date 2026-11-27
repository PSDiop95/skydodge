class_name BoostProfile
extends Resource
## Réglages du boost (données uniquement). Valeurs initiales validées le 2026-11-27.

## Multiplicateur de la vitesse d'avancement pendant le boost.
@export_range(1.0, 4.0, 0.05) var forward_multiplier: float = 1.6
## Multiplicateur des vitesses latérale et verticale pendant le boost.
@export_range(1.0, 4.0, 0.05) var move_multiplier: float = 1.25
## Énergie maximale de la jauge.
@export_range(1.0, 1000.0, 1.0) var max_energy: float = 100.0
## Consommation pendant le boost (unités/s).
@export_range(0.0, 500.0, 0.5) var drain_rate: float = 35.0
## Régénération hors boost (unités/s).
@export_range(0.0, 500.0, 0.5) var regen_rate: float = 20.0
## Délai après l'arrêt du boost avant le début de la régénération (s).
@export_range(0.0, 10.0, 0.05) var regen_delay: float = 0.5
## Énergie minimale requise pour activer le boost.
@export_range(0.0, 1000.0, 0.5) var min_activation_energy: float = 15.0
