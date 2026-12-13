class_name MissionCatalog
extends Resource
## Liste ordonnée des missions disponibles.

@export var missions: Array[MissionDefinition] = []


func find(mission_id: StringName) -> MissionDefinition:
	for m: MissionDefinition in missions:
		if m.id == mission_id:
			return m
	return null
