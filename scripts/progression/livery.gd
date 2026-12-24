class_name Livery
extends RefCounted
## Livrées gagnées avec le niveau pilote. Purement décoratives.
## Seuls les matériaux nommés Hull et Accent des modèles sont repeints.

const DEFAULT := &"marine"
const ALL: Array[Dictionary] = [
	{"id": &"marine", "name": "MARINE", "level": 1, "hull": Color("#3f5b7c"), "accent": Color("#ffad34")},
	{"id": &"sable", "name": "SABLE", "level": 2, "hull": Color("#a58a63"), "accent": Color("#3a2c22")},
	{"id": &"arctique", "name": "ARCTIQUE", "level": 4, "hull": Color("#c9d8e4"), "accent": Color("#e6413d")},
	{"id": &"jade", "name": "JADE", "level": 6, "hull": Color("#1f6b5e"), "accent": Color("#d9f26b")},
	{"id": &"nuit", "name": "OMBRE", "level": 9, "hull": Color("#20242e"), "accent": Color("#42e5ff")},
	{"id": &"legende", "name": "LÉGENDE", "level": 14, "hull": Color("#5b1524"), "accent": Color("#ffd98a")},
]
const RANKS: Array[Dictionary] = [
	{"level": 1, "name": "RECRUE"}, {"level": 3, "name": "AGENT"}, {"level": 6, "name": "ÉCLAIREUR"},
	{"level": 10, "name": "SPECTRE"}, {"level": 16, "name": "MAÎTRE-ESPION"}, {"level": 25, "name": "LÉGENDE"},
]
## Matériaux repeints, partagés entre toutes les surfaces du même modèle.
static var _painted: Dictionary = {}


static func find(id: StringName) -> Dictionary:
	for l: Dictionary in ALL:
		if l["id"] == id:
			return l
	return ALL[0]


static func is_unlocked(id: StringName, level: int) -> bool:
	return find(id)["id"] == id and level >= int(find(id)["level"])


static func rank(level: int) -> String:
	var name: String = RANKS[0]["name"]
	for r: Dictionary in RANKS:
		if level >= int(r["level"]):
			name = r["name"]
	return name


## Repeint `root` et ses enfants avec la livrée `id`.
static func paint(root: Node, id: StringName) -> void:
	var livery: Dictionary = find(id)
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i) as BaseMaterial3D
			var role: String = _role(mat)
			if role != "":
				mi.set_surface_override_material(i, _paint(mat, livery, role))


## Le Falcon d'origine nomme ses matériaux d'après leur couleur.
static func _role(mat: BaseMaterial3D) -> String:
	if mat == null:
		return ""
	var name: String = mat.resource_name
	if name.begins_with("Hull") or name == "Ops_354d68":
		return "hull"
	if name.begins_with("Accent") or name == "Ops_ffad34":
		return "accent"
	return ""


static func _paint(mat: BaseMaterial3D, livery: Dictionary, role: String) -> Material:
	var key: String = "%s/%s/%d" % [livery["id"], role, mat.get_instance_id()]
	if not _painted.has(key):
		var copy := mat.duplicate() as BaseMaterial3D
		copy.albedo_color = livery[role]
		_painted[key] = copy
	return _painted[key]
