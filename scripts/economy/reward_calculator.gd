class_name RewardCalculator
extends RefCounted
## Calculs de récompenses et de niveau pilote. Fonctions pures (aucun état).


## Récompense d'une partie de `seconds` s : {"credits": int, "materials": {id: n}}.
static func run_reward(profile: EconomyProfile, seconds: float) -> Dictionary:
	if seconds < profile.min_run_seconds:
		return {"credits": 0, "materials": {}}
	var tier: int = 0
	for i: int in profile.run_tier_min_seconds.size():
		if seconds >= profile.run_tier_min_seconds[i]:
			tier = i
	var credits: int = profile.run_tier_credits[tier]
	var last: int = profile.run_tier_min_seconds.size() - 1
	if tier == last and profile.long_bonus_credits > 0:
		var extra: float = seconds - profile.run_tier_min_seconds[last]
		credits += floori(extra / profile.long_bonus_step_seconds) * profile.long_bonus_credits
		credits = mini(credits, profile.run_credits_cap)
	var materials: Dictionary = {}
	if profile.run_tier_materials[tier] > 0:
		materials[String(profile.material_id)] = profile.run_tier_materials[tier]
	return {"credits": credits, "materials": materials}


static func mission_reward(profile: EconomyProfile, mission: MissionDefinition) -> Dictionary:
	var hard: bool = mission.difficulty == MissionDefinition.Difficulty.HARD
	var credits: int = profile.mission_credits_hard if hard else profile.mission_credits_normal
	var amount: int = profile.mission_materials_hard if hard else profile.mission_materials_normal
	var materials: Dictionary = {}
	if amount > 0:
		materials[String(profile.material_id)] = amount
	return {"credits": credits, "materials": materials}


## XP cumulée nécessaire pour atteindre `level` (niveau 1 = 0).
static func xp_for_level(profile: EconomyProfile, level: int) -> int:
	return profile.pilot_xp_base * level * (level - 1) / 2


## Part du niveau courant déjà parcourue (0..1).
static func level_progress(profile: EconomyProfile, xp: int) -> float:
	var level: int = pilot_level(profile, xp)
	if level >= profile.pilot_max_level:
		return 1.0
	var floor_xp: int = xp_for_level(profile, level)
	return float(xp - floor_xp) / float(xp_for_level(profile, level + 1) - floor_xp)


static func pilot_level(profile: EconomyProfile, xp: int) -> int:
	var level: int = 1
	while level < profile.pilot_max_level and xp >= xp_for_level(profile, level + 1):
		level += 1
	return level
