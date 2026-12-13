class_name ShaderWarmup
extends Node3D
## Préchauffage des shaders au lancement d'une partie. Sur mobile, Godot compile un
## pipeline la première fois qu'une combinaison matériau/mesh est dessinée : sans
## préchauffage, la première menace et la première explosion figeaient l'image 100–150 ms
## (mesures SM-A235F, lignes SPIKE). Ici, une copie inerte de chaque menace, une traînée
## et une explosion sont dessinées quelques images devant la caméra, puis supprimées.
## Les copies ont le traitement désactivé : aucune logique de jeu, aucune collision.

## Distance devant la caméra où les copies sont dessinées (m), dans le champ mais petite.
const DISTANCE: float = 40.0
## Nombre d'images pendant lesquelles les copies restent visibles.
const FRAMES: int = 3

var _frames_left: int = FRAMES


## Crée le préchauffage sous `parent` ; il se supprime seul après `FRAMES` images.
static func run(parent: Node3D, camera: Camera3D, scenes: Array[PackedScene],
		explosions: ExplosionPool) -> ShaderWarmup:
	var w := ShaderWarmup.new()
	w.name = &"ShaderWarmup"
	parent.add_child(w)
	var origin: Vector3 = camera.global_position - camera.global_basis.z * DISTANCE
	w.global_position = origin
	var offset: float = -3.0
	for packed: PackedScene in scenes:
		if packed == null:
			continue
		var copy: Node3D = packed.instantiate() as Node3D
		copy.process_mode = Node.PROCESS_MODE_DISABLED
		w.add_child(copy)
		copy.global_position = origin + camera.global_basis.x * offset
		offset += 3.0
		copy.visible = true
		_show_trails(copy)
	if explosions != null:
		explosions.spawn(origin, 0.5, 0.35)
	return w


## Nombre de copies de menaces (le missile sol-air ajoute aussi son lanceur à côté).
func copies() -> int:
	var n: int = 0
	for child: Node in get_children():
		n += 1 if child is Threat else 0
	return n


static func _show_trails(node: Node) -> void:
	for child: Node in node.get_children():
		var trail: TrailEffect = child as TrailEffect
		if trail != null and trail.multimesh != null:
			trail.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.2),
				(node as Node3D).global_position))
			trail.multimesh.set_instance_color(0, Color(1, 1, 1, 0.5))
			trail.multimesh.visible_instance_count = 1
		_show_trails(child)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left <= 0:
		queue_free()
