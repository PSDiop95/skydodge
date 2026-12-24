class_name MissionCatalog
extends Resource
## Liste ordonnée des missions disponibles.

@export var missions: Array[MissionDefinition] = []


## Chapitres de la campagne, dans l'ordre.
func campaign() -> Array[MissionDefinition]:
	var out: Array[MissionDefinition] = missions.filter(
		func(m: MissionDefinition) -> bool: return m.chapter > 0)
	out.sort_custom(func(a: MissionDefinition, b: MissionDefinition) -> bool: return a.chapter < b.chapter)
	return out


func find(mission_id: StringName) -> MissionDefinition:
	for m: MissionDefinition in missions:
		if m.id == mission_id:
			return m
	return null
