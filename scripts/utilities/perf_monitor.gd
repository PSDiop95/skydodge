class_name PerfMonitor
extends Label
## Affiche les FPS et journalise périodiquement une mesure (lisible via `adb logcat`).
## Ligne de log : "PERF t=<s> fps_avg=<n> fps_min=<n> frame_max_ms=<n> draw_calls=<n>".
## Chaque frame plus longue que `spike_threshold_ms` : ligne "SPIKE" avec les compilations
## de pipelines (shaders) survenues depuis la frame précédente, pour en identifier la cause.

@export var log_interval: float = 5.0
@export var spike_threshold_ms: float = 50.0

var _elapsed: float = 0.0
var _total: float = 0.0
var _frames: int = 0
var _worst_frame: float = 0.0
var _last_fps := -1
var _pipelines: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_total += delta
	_elapsed += delta
	_frames += 1
	_worst_frame = maxf(_worst_frame, delta)
	var pipelines: int = _pipeline_compilations()
	if delta * 1000.0 > spike_threshold_ms:
		print("SPIKE t=%.2f frame_ms=%.1f pipelines_compiled=%d process_ms=%.1f physics_ms=%.1f" % [
			_total, delta * 1000.0, pipelines - _pipelines,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	_pipelines = pipelines
	var fps := Engine.get_frames_per_second()
	if visible and fps != _last_fps:
		_last_fps = fps
		text = "%d FPS" % fps
	if _elapsed >= log_interval:
		print("PERF t=%.0f fps_avg=%.1f fps_min=%.1f frame_max_ms=%.1f draw_calls=%d" % [
			_total, _frames / _elapsed, 1.0 / _worst_frame, _worst_frame * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		_elapsed = 0.0
		_frames = 0
		_worst_frame = 0.0


func _pipeline_compilations() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
