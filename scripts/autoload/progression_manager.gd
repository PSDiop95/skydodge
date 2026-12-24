extends Node
## Accès global à la progression (avions, améliorations, missions, récompenses).
## Fine couche au-dessus de ProgressionService (logique pure, testée à part) : charge
## les catalogues, branche la sauvegarde et porte la mission choisie dans le hangar.

const AIRCRAFT_CATALOG: String = "res://resources/aircraft/aircraft_catalog.tres"
const MISSION_CATALOG: String = "res://resources/missions/mission_catalog.tres"
const ECONOMY_PROFILE: String = "res://resources/economy/economy_profile.tres"

var service: ProgressionService
## Mission choisie au hangar pour la prochaine partie ("" = Survie libre).
var return_to_campaign := false
var pending_mission_id: StringName = &""


func _ready() -> void:
	reload()


## Recrée le service depuis la sauvegarde courante de SaveManager.
func reload() -> void:
	service = ProgressionService.new(
		SaveManager.data,
		load(AIRCRAFT_CATALOG) as AircraftCatalog,
		load(MISSION_CATALOG) as MissionCatalog,
		load(ECONOMY_PROFILE) as EconomyProfile,
		SaveManager.save)


func pending_mission() -> MissionDefinition:
	if pending_mission_id == &"":
		return null
	if pending_mission_id == DailyContract.ID:
		return DailyContract.build(DailyContract.today())
	return service.mission_catalog.find(pending_mission_id)
