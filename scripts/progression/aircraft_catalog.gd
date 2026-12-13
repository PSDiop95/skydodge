class_name AircraftCatalog
extends Resource
## Catalogue des avions. Ajouter un avion = ajouter une AircraftDefinition à la liste.

@export var aircraft: Array[AircraftDefinition] = []
## Avion de départ (débloqué et sélectionné sur une sauvegarde neuve).
@export var default_aircraft_id: StringName = &"f16"


func find(aircraft_id: StringName) -> AircraftDefinition:
	for a: AircraftDefinition in aircraft:
		if a.id == aircraft_id:
			return a
	return null
