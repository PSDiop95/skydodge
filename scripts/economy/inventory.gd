class_name Inventory
extends RefCounted
## Crédits et matériaux du joueur. Toute dépense est vérifiée AVANT d'être appliquée :
## une transaction est entièrement appliquée ou entièrement refusée.

var _data: PlayerData


func _init(player_data: PlayerData) -> void:
	_data = player_data


func credits() -> int:
	return _data.credits


func material(material_id: StringName) -> int:
	return int(_data.materials.get(String(material_id), 0))


## Montants valides : entiers >= 0, matériaux {id: n} avec n >= 0.
static func is_valid_amount(credits_amount: int, materials: Dictionary) -> bool:
	if credits_amount < 0:
		return false
	for key: Variant in materials:
		if not (key is String) or not (materials[key] is int) or materials[key] < 0:
			return false
	return true


func can_afford(credits_amount: int, materials: Dictionary = {}) -> bool:
	if not is_valid_amount(credits_amount, materials):
		return false
	if _data.credits < credits_amount:
		return false
	for key: String in materials:
		if int(_data.materials.get(key, 0)) < materials[key]:
			return false
	return true


## Retourne `false` (sans rien modifier) si montant invalide ou ressources insuffisantes.
func spend(credits_amount: int, materials: Dictionary = {}) -> bool:
	if not can_afford(credits_amount, materials):
		return false
	_data.credits -= credits_amount
	for key: String in materials:
		_data.materials[key] = int(_data.materials.get(key, 0)) - materials[key]
	return true


## Retourne `false` (sans rien modifier) si montant invalide.
func add(credits_amount: int, materials: Dictionary = {}) -> bool:
	if not is_valid_amount(credits_amount, materials):
		return false
	_data.credits += credits_amount
	for key: String in materials:
		_data.materials[key] = int(_data.materials.get(key, 0)) + materials[key]
	return true
