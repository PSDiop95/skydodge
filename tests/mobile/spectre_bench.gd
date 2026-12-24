extends Control
## Remplace uniquement le script de démarrage dans la copie Android de mesure.
var scene: Node
var op: IslandOperation
var last := 0
var lap := 0


func _ready() -> void:
	run.call_deferred()


func sample(label: String, seconds: float) -> void:
	var frames := PackedInt64Array()
	var elapsed := 0
	var draws := 0
	while elapsed < seconds * 1000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var us := now - last
		last = now
		elapsed += us
		frames.append(us)
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var count := frames.size()
	frames.sort()
	print("RECON %d %s %d %d %d %d %d %d" % [lap,label,count,elapsed,frames[ceili(count*0.95)-1],frames[-1],draws/count,OS.get_static_memory_usage()/1024])


func run() -> void:
	hide()
	ProgressionManager.pending_mission_id = &"spectre"
	scene = load("res://scenes/gameplay/survival_level.tscn").instantiate()
	get_tree().root.add_child(scene)
	op = scene.operation
	print("RECON_START ",get_viewport().size," ",get_viewport().scaling_3d_scale)
	for i in 5:
		lap = i
		if i > 0:
			scene.restart_run()
		var origin := Vector3(0,55,0) + op.pilot.forward() * (op.target.length()-625)
		op.pilot.reset_orientation(origin, op.pilot.heading)
		op.camera.snap()
		last = Time.get_ticks_usec()
		await sample("warm",1.2)
		await sample("night",2.8)
		op.toggle_ir()
		await sample("switch",0.4)
		op.cycle_zoom()
		await sample("infra",4.6)
		print("RECON_FOCUS ",op.focus)
		op.execute()
		await sample("capture",0.7)
		await sample("return",1.4)
		op.pilot.reset_orientation(Vector3(0,55,0),0)
		await sample("archive",0.9)
		print("RECON_SAVE ",op.film.saved)
	print("RECON_DONE")
