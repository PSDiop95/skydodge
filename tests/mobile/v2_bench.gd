extends Node
## Autoload réservé à la copie de test : mesure le hangar, les huit chapitres et la
## survie en vol réel, cap sur la cible (radars, projecteurs, pluie, nuit et riposte).
const FLIGHT := 6.0
var last := 0


func _ready() -> void:
	run.call_deferred()


func measure(label: String, seconds: float, step := Callable()) -> void:
	var frames := PackedInt64Array()
	var total := 0
	var slow := 0
	var stalls := 0
	var draws := 0
	while total < seconds * 1000000:
		await get_tree().process_frame
		if step.is_valid():
			step.call()
		var now := Time.get_ticks_usec()
		var us := now - last
		last = now
		total += us
		frames.append(us)
		slow += int(us > 33333)
		stalls += int(us > 50000)
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	frames.sort()
	var n := frames.size()
	print("V2BENCH %s fps=%.1f p95=%.1f max=%.1f lentes=%d blocages=%d appels=%d mem=%d" % [label, n * 1000000.0 / total,
		frames[int(n * 0.95)] / 1000.0, frames[-1] / 1000.0, slow, stalls, draws / n, OS.get_static_memory_usage() / 1024])


func run() -> void:
	last = Time.get_ticks_usec()
	var tree := get_tree()
	await measure("accueil", 2.0)
	tree.current_scene._on_hangar_pressed()
	await measure("entree_hangar", 2.5)
	await measure("hangar", 3.0)
	for id: StringName in [&"", &"prisme", &"sillage", &"eclipse", &"murmure", &"ombre", &"spectre", &"minuit", &"zenith"]:
		var hangar := tree.current_scene
		hangar._on_play_requested(id)
		var wait := 0.0
		while (not tree.current_scene or tree.current_scene.name != &"SurvivalLevel") and wait < 12.0:
			await measure("attente", 0.5)
			wait += 0.5
		var name := String(id) if id != &"" else "survie"
		await measure(name + "_chargement", 2.6)
		var level := tree.current_scene
		var op: IslandOperation = level.operation
		var pilot: PlayerAircraft = level.aircraft
		if op and op.session.mission.night:
			op.toggle_ir()
		if op == null:
			level.session.director.start()
		elif op.courier == null:
			var flat := Vector3(op.target.x, 0, op.target.z)
			pilot.reset_orientation(flat.normalized() * maxf(flat.length() - 520.0, 0.0) + Vector3.UP * 85.0, pilot.heading)
		await measure(name + "_vol", FLIGHT)
		GameManager.change_state(GameManager.State.PAUSED)
		level._on_quit_requested()
		await measure(name + "_retour", 1.6)
	print("V2BENCH_DONE")
