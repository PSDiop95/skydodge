class_name SaveStore
extends RefCounted
## Lecture/écriture robuste de la sauvegarde locale (JSON versionné).
##
## Écriture atomique : fichier temporaire complet -> relecture de contrôle ->
## ancienne sauvegarde copiée en `.bak` -> remplacement. Une coupure en cours
## d'écriture laisse donc toujours un fichier valide (principal, `.bak` ou `.tmp`).
## Lecture : principal, puis `.bak` ; un fichier illisible est conservé en `.corrupt`
## (jamais écrasé silencieusement) ; sans fichier exploitable : valeurs par défaut.
## Une sauvegarde d'une version PLUS RÉCENTE est copiée en `.newer` avant tout
## écrasement, puis lue avec les seuls champs connus.

enum LoadStatus { NEW, OK, RECOVERED_FROM_BACKUP, RESET_AFTER_CORRUPTION, MIGRATED, FROM_NEWER_VERSION }

var path: String
var default_aircraft: String
var last_status: LoadStatus = LoadStatus.NEW


func _init(save_path: String, default_aircraft_id: String) -> void:
	path = save_path
	default_aircraft = default_aircraft_id


func backup_path() -> String:
	return path + ".bak"


func temp_path() -> String:
	return path + ".tmp"


func load_data() -> PlayerData:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(backup_path()) \
			and not FileAccess.file_exists(temp_path()):
		last_status = LoadStatus.NEW
		return PlayerData.create_default(default_aircraft)
	var raw: Dictionary = _read_json(path)
	if not raw.is_empty():
		return _build(raw, LoadStatus.OK)
	# Principal absent ou illisible : on garde une trace, puis on tente les secours.
	if FileAccess.file_exists(path):
		_copy(path, path + ".corrupt")
	for candidate: String in [backup_path(), temp_path()]:
		raw = _read_json(candidate)
		if not raw.is_empty():
			return _build(raw, LoadStatus.RECOVERED_FROM_BACKUP)
	last_status = LoadStatus.RESET_AFTER_CORRUPTION
	return PlayerData.create_default(default_aircraft)


## Retourne `true` si la sauvegarde est écrite ET relue correctement.
func save(data: PlayerData) -> bool:
	var text: String = JSON.stringify(data.to_dict(), "\t")
	var tmp: FileAccess = FileAccess.open(temp_path(), FileAccess.WRITE)
	if tmp == null:
		push_error("SaveStore: écriture impossible (%s)" % temp_path())
		return false
	tmp.store_string(text)
	tmp.flush()
	tmp.close()
	if _read_json(temp_path()).is_empty():
		push_error("SaveStore: contrôle de relecture échoué")
		return false
	# Un fichier illisible ne remplace jamais la bonne copie de secours.
	if not _read_json(path).is_empty():
		_copy(path, backup_path())
	var err: int = DirAccess.rename_absolute(temp_path(), path)
	if err != OK:
		# Cible existante non remplaçable sur cette plateforme : retrait puis renommage.
		# Le `.bak` vient d'être écrit : aucune fenêtre sans copie valide.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(temp_path(), path)
	if err != OK:
		push_error("SaveStore: remplacement impossible (erreur %d)" % err)
		return false
	return true


func delete_all() -> void:
	for p: String in [path, backup_path(), temp_path(), path + ".corrupt", path + ".newer"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _build(raw: Dictionary, ok_status: LoadStatus) -> PlayerData:
	var version: int = PlayerData.version_of(raw)
	var status: LoadStatus = ok_status
	if version > PlayerData.CURRENT_VERSION:
		if not FileAccess.file_exists(path + ".newer"):
			_copy(path if ok_status == LoadStatus.OK else backup_path(), path + ".newer")
		status = LoadStatus.FROM_NEWER_VERSION
	elif version < PlayerData.CURRENT_VERSION:
		raw = PlayerData.migrate(raw)
		if raw.is_empty():
			last_status = LoadStatus.RESET_AFTER_CORRUPTION
			return PlayerData.create_default(default_aircraft)
		status = LoadStatus.MIGRATED
	last_status = status
	return PlayerData.from_dict(raw, default_aircraft)


## Dictionnaire JSON valide avec une version >= 1, sinon {}.
func _read_json(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var f: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and PlayerData.version_of(parsed) >= 1:
		return parsed
	return {}


func _copy(from_path: String, to_path: String) -> void:
	if FileAccess.file_exists(to_path):
		DirAccess.remove_absolute(to_path)
	DirAccess.copy_absolute(from_path, to_path)
