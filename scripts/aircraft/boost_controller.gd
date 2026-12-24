class_name BoostController
extends Node
## Logique du boost (sans visuel ni UI). Piloté par `press()` / `release()`,
## avancé par `step()` appelé par PlayerAircraft avant son déplacement.
## Le boost ne donne aucune protection : il ne touche pas aux dégâts.

signal started
signal stopped
## Activation demandée mais énergie insuffisante.
signal activation_refused

@export var profile: BoostProfile

var energy: float = 0.0
var active: bool = false

var _regen_wait: float = 0.0


func _ready() -> void:
	assert(profile != null, "BoostController: profile requis")
	reset()


func reset() -> void:
	energy = profile.max_energy
	_regen_wait = 0.0
	if active:
		active = false
		stopped.emit()


func can_activate() -> bool:
	return energy >= profile.min_activation_energy


## Demande d'activation (bouton pressé). Retourne true si le boost démarre ou est déjà actif.
func press() -> bool:
	if active:
		return true
	if not can_activate():
		activation_refused.emit()
		return false
	active = true
	started.emit()
	return true


## Fin de la demande (bouton relâché).
func release() -> void:
	if active:
		_stop()


func step(delta: float) -> void:
	if active:
		energy -= profile.drain_rate * delta
		if energy <= 0.0:
			energy = 0.0
			_stop()  # arrêt automatique ; une nouvelle pression sera nécessaire
		return
	if _regen_wait > 0.0:
		_regen_wait -= delta
		if _regen_wait > 0.0:
			return
		delta = -_regen_wait  # reste de la frame consacré à la régénération
		_regen_wait = 0.0
	energy = minf(energy + profile.regen_rate * delta, profile.max_energy)


## Énergie offerte par un signal intercepté.
func refill(amount: float) -> void:
	energy = minf(energy + amount, profile.max_energy)


func ratio() -> float:
	return energy / profile.max_energy


func forward_multiplier() -> float:
	return profile.forward_multiplier if active else 1.0


func move_multiplier() -> float:
	return profile.move_multiplier if active else 1.0


func _stop() -> void:
	active = false
	_regen_wait = profile.regen_delay
	stopped.emit()
