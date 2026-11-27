class_name ResistanceProfile
extends Resource
## Résistance d'un avion (GDD §3.4 / §5.4). Valeurs PROVISOIRES à équilibrer.

## Points de résistance maximum.
@export_range(1.0, 1000.0, 1.0) var max_resistance: float = 100.0
## Ratio de résistance (0..1) à partir duquel, ou en dessous, l'avion est DAMAGED.
@export_range(0.0, 1.0, 0.01) var damaged_ratio: float = 0.6
