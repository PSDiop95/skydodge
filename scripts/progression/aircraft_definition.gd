class_name AircraftDefinition
extends Resource
## Données d'un avion du catalogue (aucun code de comportement). Les statistiques
## sont normalisées sur 100 ; la rareté ne détermine pas la puissance.
## V2 : chaque avion porte ses propres profils. Un profil absent reprend celui du F-16.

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

@export_group("V2")
## Médailles nécessaires avant de pouvoir acheter l'avion.
@export_range(0, 100, 1) var unlock_medals: int = 0
@export var specialty: String = ""
@export var model: PackedScene
@export var resistance: ResistanceProfile
@export var flares: FlareProfile
@export var boost: BoostProfile
@export var dodge: DodgeProfile
## Vitesse d'exposition aux radars (0,7 = repéré 30 % moins vite).
@export_range(0.2, 2.0, 0.01) var exposure_factor: float = 1.0
## Durée de cadrage et d'écoute (0,8 = 20 % plus rapide).
@export_range(0.2, 2.0, 0.01) var focus_factor: float = 1.0
@export var engines := PackedVector3Array([Vector3(0, 0, 1.6)])
@export var engine_radius: float = 0.14
@export var wing_tip := Vector3(1.5, 0, 0.5)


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
	return 1.0 + upgrade_effect(&"speed", levels)


## Somme des effets des améliorations de `stat_id` (0,12 = 12 %).
func upgrade_effect(stat_id: StringName, levels: Dictionary) -> float:
	var total: float = 0.0
	for u: UpgradeDefinition in upgrades:
		if u.stat_id == stat_id:
			total += float(_level_of(u, levels)) * u.effect_per_level
	return total


## Profils de survie prêts pour une partie. Toujours des copies : les ressources
## partagées ne sont jamais modifiées. `null` = garder le profil de la scène.
func build_resistance(base: ResistanceProfile, levels: Dictionary) -> ResistanceProfile:
	var p := (resistance if resistance else base).duplicate() as ResistanceProfile
	p.max_resistance *= 1.0 + upgrade_effect(&"resistance", levels)
	return p


func build_flares(base: FlareProfile, levels: Dictionary) -> FlareProfile:
	var p := (flares if flares else base).duplicate() as FlareProfile
	p.recharge_interval *= maxf(1.0 - upgrade_effect(&"flares", levels), 0.2)
	return p


func exposure_rate(levels: Dictionary) -> float:
	return exposure_factor * maxf(1.0 - upgrade_effect(&"stealth", levels), 0.2)


func focus_rate(levels: Dictionary) -> float:
	return focus_factor * maxf(1.0 - upgrade_effect(&"optics", levels), 0.2)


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
