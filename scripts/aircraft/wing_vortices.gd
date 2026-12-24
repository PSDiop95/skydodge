class_name WingVortices
extends Node
## Tourbillons marginaux : deux fins filets de condensation aux saumons d'aile quand
## l'avion vire fort ou accélère (boost). Retour visuel de la manœuvre et du vent relatif.
## Deux rubans continus (RibbonTrail, 2 draw calls), qui s'effacent quand la manœuvre cesse.

## Position des saumons dans le repère du modèle (m).
const TIP_OFFSET: Vector3 = Vector3(1.5, 0.0, 0.5)
## Commande au-delà de laquelle les filets apparaissent (0–1).
const INPUT_THRESHOLD: float = 0.65
## Longueur de la bande (durée de vie, s) en vol normal et sous boost : plus de vitesse,
## filets plus longs.
const LIFETIME_NORMAL: float = 0.5
const LIFETIME_BOOST: float = 0.85

var aircraft: PlayerAircraft
var boost: BoostController
var visual: Node3D
var _trails: Array[RibbonTrail] = []


func _ready() -> void:
	if visual == null:
		return
	for side: float in [-1.0, 1.0]:
		var tip := Node3D.new()
		tip.name = &"WingTip%s" % ("L" if side < 0.0 else "R")
		tip.position = Vector3(TIP_OFFSET.x * side, TIP_OFFSET.y, TIP_OFFSET.z)
		visual.add_child(tip)
		var trail := RibbonTrail.new()
		trail.name = &"Vortex"
		tip.add_child(trail)
		_trails.append(trail)


## Place les filets aux saumons de l'avion choisi.
func set_tip(offset: Vector3) -> void:
	for i: int in _trails.size():
		(_trails[i].get_parent() as Node3D).position = Vector3(offset.x * (-1.0 if i == 0 else 1.0), offset.y, offset.z)


## Vrai si la manœuvre en cours produit des tourbillons.
func should_emit() -> bool:
	if aircraft == null:
		return false
	if boost != null and boost.active:
		return true
	return aircraft.input_vector.length() >= INPUT_THRESHOLD


func is_emitting() -> bool:
	return not _trails.is_empty() and _trails[0].is_depositing()


func _process(_delta: float) -> void:
	update()


func update() -> void:
	var on: bool = should_emit()
	var boosted: bool = boost != null and boost.active
	for t: RibbonTrail in _trails:
		t.lifetime = LIFETIME_BOOST if boosted else LIFETIME_NORMAL
		if on and not t.is_depositing():
			t.start()
		elif not on and t.is_depositing():
			t.stop()
