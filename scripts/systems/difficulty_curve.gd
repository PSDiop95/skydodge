class_name DifficultyCurve
extends Resource
## Difficulté progressive du mode Survie, plafonnée au dernier palier.
## Calculs purs : la courbe ne dépend que du temps de survie.
##
## Progressivité : entre le début d'un palier et le début du suivant, chaque intervalle
## est interpolé linéairement (aucun saut). Un type absent d'un palier (intervalle 0)
## apparaît au début du premier palier qui l'active, avec l'intervalle de ce palier.
## `max_active` est entier : il augmente d'une unité au début de chaque palier.
## Au-delà du dernier palier, tout reste constant (plafond).

## Paliers triés par `start_time` croissant ; le premier commence à 0.
@export var tiers: Array[DifficultyTier] = []
## Délai avant la première apparition d'une partie (s).
@export_range(0.0, 30.0, 0.1) var initial_delay: float = 3.0


## Numéro (1..N) du palier atteint à `t`.
func level_at(t: float) -> int:
	return _tier_index(t) + 1


func max_level() -> int:
	return tiers.size()


func max_active_at(t: float) -> int:
	return tiers[_tier_index(t)].max_active


## Intervalle (s) du type `type` (ThreatManager.Type) à `t`. 0 = type absent.
func interval_at(type: int, t: float) -> float:
	var i: int = _tier_index(t)
	var current: float = _interval(tiers[i], type)
	if current <= 0.0 or i + 1 >= tiers.size():
		return current
	var next_tier: DifficultyTier = tiers[i + 1]
	var nxt: float = _interval(next_tier, type)
	if nxt <= 0.0:
		return current
	var span: float = next_tier.start_time - tiers[i].start_time
	if span <= 0.0:
		return current
	var k: float = clampf((t - tiers[i].start_time) / span, 0.0, 1.0)
	return lerpf(current, nxt, k)


## Vérifie la cohérence des données (tests, chargement).
func is_valid() -> bool:
	if tiers.is_empty() or tiers[0].start_time != 0.0:
		return false
	for i: int in range(1, tiers.size()):
		if tiers[i] == null or tiers[i].start_time <= tiers[i - 1].start_time:
			return false
	return true


func _tier_index(t: float) -> int:
	var idx: int = 0
	for i: int in tiers.size():
		if t >= tiers[i].start_time:
			idx = i
	return idx


static func _interval(tier: DifficultyTier, type: int) -> float:
	match type:
		0:
			return tier.air_to_air_interval
		1:
			return tier.surface_to_air_interval
		_:
			return tier.kamikaze_interval
