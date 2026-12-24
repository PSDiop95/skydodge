extends SceneTree
## Charge les scripts après les autoloads pour résoudre les noms globaux du jeu.
var failed := 0
var checked := 0


func _initialize() -> void:
	_scan_project.call_deferred()


func _scan_project() -> void:
	_scan("res://scripts")
	_scan("res://tests")
	print("SCRIPTS: %d chargés, %d échecs" % [checked, failed])
	quit(int(failed > 0 or checked == 0))


func _scan(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd"):
			continue
		var path := folder.path_join(file)
		var script := load(path) as GDScript
		checked += 1
		if not script or not script.can_instantiate():
			printerr("Échec ", path)
			failed += 1
	for sub in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(sub))
