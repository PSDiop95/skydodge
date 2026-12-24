extends Node
## État global de la partie. Seule source de vérité sur l'écran/phase courant.
## Les systèmes écoutent `state_changed` plutôt que d'interroger d'autres nœuds.

enum State { BOOT, MAIN_MENU, HANGAR, PLAYING, PAUSED, RESULTS }

signal state_changed(previous: State, current: State)

## Transitions autorisées. Toute autre transition est refusée et signalée.
const _TRANSITIONS: Dictionary = {
	State.BOOT: [State.MAIN_MENU],
	State.MAIN_MENU: [State.HANGAR, State.PLAYING],
	State.HANGAR: [State.MAIN_MENU, State.PLAYING],
	State.PLAYING: [State.PAUSED, State.RESULTS],
	State.PAUSED: [State.PLAYING, State.MAIN_MENU, State.HANGAR],
	State.RESULTS: [State.MAIN_MENU, State.HANGAR, State.PLAYING],
}

var current_state: State = State.BOOT


func _ready() -> void:
	# Le GameManager doit continuer à traiter les notifications quand l'arbre est en pause.
	process_mode = Node.PROCESS_MODE_ALWAYS


func can_change_to(target: State) -> bool:
	return target in _TRANSITIONS.get(current_state, [])


## Retourne `true` si la transition a eu lieu.
func change_state(target: State) -> bool:
	if not can_change_to(target):
		push_warning("GameManager: transition refusée %s -> %s" % [
			State.keys()[current_state], State.keys()[target]])
		return false
	var previous: State = current_state
	current_state = target
	get_tree().paused = target == State.PAUSED
	state_changed.emit(previous, target)
	return true


func state_name() -> String:
	return State.keys()[current_state]


func _notification(what: int) -> void:
	# Interruption mobile (appel, retour à l'accueil) : la partie passe en pause.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if current_state == State.PLAYING:
			change_state(State.PAUSED)
