class_name ScoreTracker
extends RefCounted
## Calcul du score d'une partie de Survie. Pur et déterministe : aucune dépendance
## à l'arbre de scène, les menaces sont identifiées par un entier (instance_id).
##
## Attribution UNIQUE par activation de menace :
##   begin_threat(id)     nouvelle activation (pool) : la menace redevient attribuable ;
##   mark_dodged(id)      esquive réussie (impact_avoided) : +dodge_bonus, activation close ;
##   resolve_avoided(id)  disparition sans impact ni esquive : +avoided_bonus, activation close ;
##   mark_impacted(id)    impact : aucun bonus, activation close.
## Une activation close ne rapporte plus rien. Après `freeze()`, plus rien ne change.

var profile: ScoreProfile
var time: float = 0.0
## Longueur réelle du trajet (m). Affichée seulement, jamais comptée dans le score.
var distance: float = 0.0
var bonus_points: int = 0
var avoided_count: int = 0
var dodged_count: int = 0
var frozen: bool = false

## id -> état de l'activation courante.
var _threats: Dictionary = {}

const _OPEN: int = 0
const _CLOSED: int = 1


func _init(score_profile: ScoreProfile) -> void:
	assert(score_profile != null, "ScoreTracker: profil requis")
	profile = score_profile


func reset() -> void:
	time = 0.0
	distance = 0.0
	bonus_points = 0
	avoided_count = 0
	dodged_count = 0
	frozen = false
	_threats.clear()


## Avance le temps de survie et la distance parcourue.
func advance(delta: float, travelled: float = 0.0) -> void:
	if frozen or delta <= 0.0:
		return
	time += delta
	distance += maxf(travelled, 0.0)


func begin_threat(id: int) -> void:
	if frozen:
		return
	_threats[id] = _OPEN


## Retourne les points attribués (0 si déjà attribuée, inconnue ou score figé).
func mark_dodged(id: int) -> int:
	if frozen or _threats.get(id, _CLOSED) != _OPEN:
		return 0
	_threats[id] = _CLOSED
	dodged_count += 1
	bonus_points += profile.dodge_bonus
	return profile.dodge_bonus


func mark_impacted(id: int) -> void:
	if frozen:
		return
	_threats[id] = _CLOSED


## Retourne les points attribués (0 si déjà attribuée, inconnue ou score figé).
func resolve_avoided(id: int) -> int:
	if frozen:
		return 0
	if _threats.get(id, _CLOSED) != _OPEN:
		return 0
	_threats[id] = _CLOSED
	avoided_count += 1
	bonus_points += profile.avoided_bonus
	return profile.avoided_bonus


## Points de style (combo déjà appliqué). Sans effet une fois le score figé.
func add_style(points: int) -> void:
	if not frozen and points > 0:
		bonus_points += points


## Activation retirée sans résolution (nettoyage) : aucun bonus.
func discard_threat(id: int) -> void:
	_threats.erase(id)


func survival_points() -> int:
	# Petite marge : 0,1 s × 10 cumulés en flottants ne doit pas tomber à 0,9999.
	return floori(time * profile.points_per_second + 0.000001)


func score() -> int:
	return survival_points() + bonus_points


## Gel définitif (début de la séquence de destruction).
func freeze() -> void:
	frozen = true
