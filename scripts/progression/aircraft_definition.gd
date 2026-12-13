class_name AircraftDefinition
extends Resource
## Données d'un avion du catalogue (aucun code de comportement). Les statistiques
## sont normalisées sur 100 ; la rareté ne détermine pas la puissance.
## Phase 6 : seule la statistique de vitesse modifie le jeu (via l'amélioration Moteur) ;
## les autres sont des données d'affichage jusqu'à leurs composants respectifs.

enum Origin { USA, RUSSIA, EUROPE, ASIA }
enum AircraftClass { LIGHT, INTERCEPTOR, MULTIROLE, HEAVY, STEALTH, ATTACK }
enum Rarity { COMMON, RARE, EPIC, LEGENDARY, MYTHIC }

## Ordre et identifiants des six statistiques.
const STAT_IDS: Array[StringName] = [
	&"speed", &"acceleration", &"maneuverability", &"resistance", &"flares", &"boost",
]
const STAT_LABELS: Dictionary = {
	&"speed": "VITESSE", &"acceleration": "ACCÉLÉRATION", &"maneuverability": "MANIABILITÉ",
	&"resistance": "RÉSISTANCE", &"flares": "LEURRES", &"boost": "BOOST",
}
const ORIGIN_LABELS: Array[String] = ["USA", "RUSSIE", "EUROPE", "ASIE"]
const CLASS_LABELS: Array[String] = ["LÉGER", "INTERCEPTEUR", "POLYVALENT", "LOURD", "FURTIF", "ATTAQUE"]
const RARITY_LABELS: Array[String] = ["COMMUN", "RARE", "ÉPIQUE", "LÉGENDAIRE", "MYTHIQUE"]

@export var id: StringName = &""
@export var display_name: String = ""
@export var origin: Origin = Origin.USA
@export var aircraft_class: AircraftClass = AircraftClass.LIGHT
@export var rarity: Rarity = Rarity.COMMON
## Statistiques de base /100.
@export_range(0, 100, 1) var base_speed: int = 50
@export_range(0, 100, 1) var base_acceleration: int = 50
@export_range(0, 100, 1) var base_maneuverability: int = 50
@export_range(0, 100, 1) var base_resistance: int = 50
@export_range(0, 100, 1) var base_flares: int = 50
@export_range(0, 100, 1) var base_boost: int = 50
## Avion disponible dès la première partie.
@export var unlocked_by_default: bool = false
## Prix de déblocage en crédits (0 = non achetable : déblocage par défaut ou plus tard).
@export_range(0, 1000000, 1) var unlock_cost_credits: int = 0
## Réglages de pilotage de base (sans amélioration).
@export var flight_profile: AircraftFlightProfile
@export var upgrades: Array[UpgradeDefinition] = []


func find_upgrade(upgrade_id: StringName) -> UpgradeDefinition:
	for u: UpgradeDefinition in upgrades:
		if u.id == upgrade_id:
			return u
	return null


func base_stat(stat_id: StringName) -> int:
	match stat_id:
		&"speed": return base_speed
		&"acceleration": return base_acceleration
		&"maneuverability": return base_maneuverability
		&"resistance": return base_resistance
		&"flares": return base_flares
		&"boost": return base_boost
	return 0


## Statistique /100 après améliorations (`levels` : upgrade_id -> niveau).
func stat_value(stat_id: StringName, levels: Dictionary) -> int:
	var value: float = float(base_stat(stat_id))
	for u: UpgradeDefinition in upgrades:
		if u.stat_id == stat_id:
			value += float(_level_of(u, levels)) * u.stat_points_per_level
	return clampi(roundi(value), 0, 100)


## Multiplicateur de vitesse de croisière donné par les améliorations.
func speed_multiplier(levels: Dictionary) -> float:
	var mult: float = 1.0
	for u: UpgradeDefinition in upgrades:
		if u.stat_id == &"speed":
			mult += float(_level_of(u, levels)) * u.effect_per_level
	return mult


## Copie du profil de vol avec les améliorations appliquées (la ressource de base
## partagée n'est jamais modifiée).
func build_flight_profile(levels: Dictionary) -> AircraftFlightProfile:
	var profile: AircraftFlightProfile = flight_profile.duplicate() as AircraftFlightProfile
	profile.forward_speed = flight_profile.forward_speed * speed_multiplier(levels)
	return profile


func is_valid() -> bool:
	if id == &"" or flight_profile == null:
		return false
	for u: UpgradeDefinition in upgrades:
		if not u.is_valid():
			return false
	return true


func _level_of(u: UpgradeDefinition, levels: Dictionary) -> int:
	return clampi(int(levels.get(String(u.id), 0)), 0, u.max_level)
