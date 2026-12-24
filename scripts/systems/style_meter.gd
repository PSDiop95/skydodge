class_name StyleMeter
extends RefCounted
## Combo de pilotage : chaque prise de risque vaut plus que la précédente tant que la
## fenêtre reste ouverte. Pur et déterministe.

enum Kind { NEAR_MISS, DODGE, DECOY, SIGNAL, LOW_PASS }

var profile: StyleProfile
var combo: int = 1
var best_combo: int = 1
var total: int = 0
var left: float = 0.0


func _init(style: StyleProfile) -> void:
	profile = style


func reset() -> void:
	combo = 1
	best_combo = 1
	total = 0
	left = 0.0


func step(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			break_combo()


func break_combo() -> void:
	combo = 1
	left = 0.0


## Enregistre une action. Retourne les points gagnés, multiplicateur compris.
func register(kind: Kind) -> int:
	if left > 0.0:
		combo = mini(combo + 1, profile.max_combo)
	left = profile.combo_window
	best_combo = maxi(best_combo, combo)
	var points: int = _base(kind) * combo
	total += points
	return points


func _base(kind: Kind) -> int:
	match kind:
		Kind.NEAR_MISS: return profile.near_miss_points
		Kind.DODGE: return profile.dodge_points
		Kind.DECOY: return profile.decoy_points
		Kind.SIGNAL: return profile.signal_points
		_: return profile.low_pass_points
