extends Node3D
## Modèle de l'avion, partagé entre le hangar et le vol. Falcon par défaut ;
## `show_model` le remplace par l'avion et la livrée choisis.
const MODEL := preload("res://assets/recon/falcon.glb")

var _body: Node3D


func _ready() -> void:
	if _body == null:
		show_model(MODEL, Livery.DEFAULT)


func show_model(packed: PackedScene, livery: StringName) -> void:
	if _body:
		remove_child(_body)
		_body.queue_free()
	_body = (packed if packed else MODEL).instantiate() as Node3D
	add_child(_body)
	Livery.paint(_body, livery)
