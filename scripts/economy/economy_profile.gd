class_name EconomyProfile
extends Resource
## Valeurs économiques centralisées (récompenses, XP pilote). Données uniquement :
## aucune autre classe ne contient de montant en dur. Valeurs initiales du GDD §12,
## à rééquilibrer après simulation.

## Seuils de durée de partie (s), croissants ; le premier est 0. Un palier par entrée.
@export var run_tier_min_seconds: PackedFloat32Array = PackedFloat32Array([0.0, 60.0, 120.0])
## Crédits du palier atteint (partie courte / moyenne / longue).
@export var run_tier_credits: PackedInt32Array = PackedInt32Array([50, 100, 150])
## Matériau de progression gagné par partie, par palier.
@export var run_tier_materials: PackedInt32Array = PackedInt32Array([1, 1, 2])
## Matériau accordé par les parties et les missions.
@export var material_id: StringName = &"turbine"
## Partie longue : crédits supplémentaires par tranche de durée au-delà du dernier seuil.
@export_range(1.0, 600.0, 1.0) var long_bonus_step_seconds: float = 30.0
@export_range(0, 1000, 1) var long_bonus_credits: int = 25
## Plafond de crédits d'une partie (GDD : 150 à 250).
@export_range(0, 10000, 1) var run_credits_cap: int = 250
## En dessous de cette durée, la partie ne rapporte rien (anti-abus).
@export_range(0.0, 120.0, 1.0) var min_run_seconds: float = 10.0

## Récompense d'une mission, versée à la PREMIÈRE réussite seulement.
@export_range(0, 10000, 1) var mission_credits_normal: int = 150
@export_range(0, 10000, 1) var mission_credits_hard: int = 300
@export_range(0, 100, 1) var mission_materials_normal: int = 2
@export_range(0, 100, 1) var mission_materials_hard: int = 4

## Prime par nouvelle médaille, et contrat du jour (base, puis bonus par jour de série).
@export_range(0, 10000, 1) var medal_credits: int = 100
@export_range(0, 10000, 1) var daily_credits: int = 250
@export_range(0, 1000, 1) var daily_streak_credits: int = 50
@export_range(1, 30, 1) var daily_streak_cap: int = 7
@export_range(0, 100, 1) var daily_materials: int = 3

## XP pilote : 1 point de score = `xp_per_score_point` XP.
@export_range(0.0, 10.0, 0.01) var xp_per_score_point: float = 1.0
## XP cumulée pour atteindre le niveau L : `pilot_xp_base * L * (L - 1) / 2`.
@export_range(1, 100000, 1) var pilot_xp_base: int = 500
@export_range(1, 200, 1) var pilot_max_level: int = 50


func is_valid() -> bool:
	var n: int = run_tier_min_seconds.size()
	return n > 0 and run_tier_credits.size() == n and run_tier_materials.size() == n \
		and run_tier_min_seconds[0] == 0.0
