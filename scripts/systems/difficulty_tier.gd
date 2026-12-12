class_name DifficultyTier
extends Resource
## Un palier de difficulté du mode Survie (données uniquement).
## Intervalles en secondes entre deux apparitions d'un même type ; 0 = type absent.

## Instant (s de survie) où le palier est atteint.
@export_range(0.0, 3600.0, 0.5) var start_time: float = 0.0
@export_range(0.0, 60.0, 0.1) var air_to_air_interval: float = 8.0
@export_range(0.0, 60.0, 0.1) var surface_to_air_interval: float = 0.0
@export_range(0.0, 60.0, 0.1) var kamikaze_interval: float = 7.0
## Menaces actives simultanément (tous types), au plus.
@export_range(1, 32, 1) var max_active: int = 2
