extends Node
## Propriétaire de la sauvegarde locale : charge au démarrage, expose les données,
## sauvegarde à la demande et quand l'application est interrompue ou fermée.
## En mode headless (tests, outils) un fichier distinct est utilisé : une exécution
## automatisée n'écrase jamais la progression réelle du joueur.

const SAVE_PATH: String = "user://skydodge_save.json"
const HEADLESS_SAVE_PATH: String = "user://skydodge_save_headless.json"
const DEFAULT_AIRCRAFT: String = "f16"

signal saved(success: bool)

var store: SaveStore
var data: PlayerData
var last_save_ok: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var path: String = HEADLESS_SAVE_PATH if DisplayServer.get_name() == "headless" else SAVE_PATH
	configure(path)


## (Re)charge depuis `path`. Utilisé au démarrage et par les tests.
func configure(path: String) -> void:
	store = SaveStore.new(path, DEFAULT_AIRCRAFT)
	data = store.load_data()
	if store.last_status == SaveStore.LoadStatus.RESET_AFTER_CORRUPTION:
		push_warning("SaveManager: sauvegarde illisible, valeurs par défaut (copie en .corrupt)")


func save() -> bool:
	last_save_ok = store.save(data)
	saved.emit(last_save_ok)
	return last_save_ok


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if store != null:
			save()
