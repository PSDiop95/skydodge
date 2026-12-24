class_name StyleProfile
extends Resource
## Points de style et combo (données uniquement).

@export_range(0, 500) var near_miss_points: int = 20
@export_range(0, 500) var dodge_points: int = 30
@export_range(0, 500) var decoy_points: int = 25
@export_range(0, 500) var signal_points: int = 15
@export_range(0, 500) var low_pass_points: int = 10
## Distance au centre de l'avion (m) sous laquelle un missile raté compte comme frôlé.
@export_range(3.0, 30.0) var near_miss_radius: float = 11.0
## Rase-mer : altitude maximale (m) et durée tenue pour un gain (s).
@export_range(3.0, 60.0) var low_altitude: float = 15.0
@export_range(0.5, 10.0) var low_seconds: float = 2.0
@export_range(1.0, 20.0) var combo_window: float = 6.0
@export_range(1, 10) var max_combo: int = 5
