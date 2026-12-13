class_name MaterialLabels
extends RefCounted
## Libellés d'affichage des matériaux (singulier, pluriel).

const LABELS: Dictionary = {
	"turbine": ["turbine", "turbines"],
}


static func label(material_id: String, count: int = 1) -> String:
	var pair: Array = LABELS.get(material_id, [material_id, material_id])
	return pair[0] if count == 1 else pair[1]
