class_name UpgradeDefinition
extends Resource
## Amélioration d'un composant (dix niveaux au MVP). Données uniquement.
## Le coût du niveau N+1 est lu à l'index N des tableaux de coûts.

@export var id: StringName = &"engine"
@export var display_name: String = "MOTEUR"
## Statistique modifiée : voir AircraftDefinition.STAT_IDS, plus "stealth" et "optics".
@export var stat_id: StringName = &"speed"
@export var material_id: StringName = &"turbine"
@export_range(1, 20, 1) var max_level: int = 10
## Coût en crédits pour passer du niveau N au niveau N+1 (taille = max_level).
@export var credit_costs: PackedInt32Array = PackedInt32Array()
## Coût en matériau pour passer du niveau N au niveau N+1 (taille = max_level).
@export var material_costs: PackedInt32Array = PackedInt32Array()
## Points de statistique /100 gagnés par niveau (affichage).
@export_range(0.0, 20.0, 0.1) var stat_points_per_level: float = 2.0
## Effet de jeu par niveau, en fraction de la valeur de base (0,03 = 3 %).
@export_range(0.0, 0.5, 0.005) var effect_per_level: float = 0.03
## Effet affiché à l'atelier, par exemple "Vitesse +%d %%".
@export var effect_text: String = "Vitesse +%d %%"


func is_valid() -> bool:
	return id != &"" and max_level > 0 and credit_costs.size() == max_level \
		and material_costs.size() == max_level


## Coût du passage au niveau `level + 1` ; {} si `level` est déjà au maximum.
func cost_for(level: int) -> Dictionary:
	if level < 0 or level >= max_level:
		return {}
	var materials: Dictionary = {}
	if material_costs[level] > 0:
		materials[String(material_id)] = material_costs[level]
	return {"credits": credit_costs[level], "materials": materials}
