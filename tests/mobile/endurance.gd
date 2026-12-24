extends Node
## Autoload réservé à la copie de test.
const LAPS := 10
var lap := 0
var last := 0
var start := 0
var level: Node
var op: IslandOperation


func _ready() -> void:
	run.call_deferred()


func measure(label: String, seconds: float, wait_focus := false) -> void:
	var frames := PackedInt64Array()
	var elapsed := 0
	var slow := 0
	var stalls := 0
	var draws := 0
	var duration_us := seconds * 1000000
	while elapsed < duration_us or (wait_focus and op.focus < 1.0 and elapsed < duration_us + 750000):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var us := now - last
		last = now
		elapsed += us
		frames.append(us)
		if us > 33333:
			slow += 1
		if us > 50000:
			stalls += 1
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	frames.sort()
	var n := frames.size()
	print("SOAK %d %s %d %d %d %d %d %d %d %d %d %d" % [lap,label,n,elapsed,frames[ceili(n*0.95)-1],frames[ceili(n*0.99)-1],frames[-1],slow,stalls,draws/n,OS.get_static_memory_usage()/1024,(last-start)/1000])


func run() -> void:
	var tree := get_tree()
	start = Time.get_ticks_usec()
	last = start
	await measure("boot",3.0)
	tree.current_scene._on_hangar_pressed()
	await measure("hangar",3.0)
	for i in LAPS:
		lap = i
		var ship := i % 10 < 5
		var id := &"spectre" if ship else &"minuit"
		if i % 5 == 0:
			var hangar := tree.current_scene
			hangar._open_desk(false)
			await measure("brief",4.0)
			hangar._on_play_requested(id)
			await measure("load",2.8)
			if not tree.current_scene or tree.current_scene.name != &"SurvivalLevel":
				await measure("late",2.0)
			level = tree.current_scene
			op = level.operation
		else:
			level.restart_run()
			await measure("retry",1.0)
		var origin := Vector3(0,55,0) + op.pilot.forward() * (op.target.length()-625)
		op.pilot.reset_orientation(origin, op.pilot.heading)
		op.camera.snap()
		await measure("night",4.0)
		op.toggle_ir()
		await measure("switch",0.4)
		if ship:
			op.cycle_zoom()
		await measure("infra",4.8 if ship else 6.6, true)
		if op.focus < 1.0:
			push_error("SOAK verrouillage incomplet %d focus=%f" % [i, op.focus])
			return
		op.execute()
		await measure("photo" if ship else "strike",0.8)
		await measure("return",1.1)
		op.pilot.reset_orientation(Vector3(0,55,0),0)
		await measure("results",0.9)
		print("SOAK_RESULT ",i," ",op.session.result.get("mission_status")," ",op.film.saved)
		if op.session.result.get("mission_status") != "completed" or op.film.saved != ship:
			push_error("SOAK résultat manquant à la mission %d" % i)
			return
		if i % 5 == 4:
			level._on_hangar_requested()
			await measure("back",2.0)
	print("SOAK_DONE ",(Time.get_ticks_usec()-start)/1000000.0)
