class_name PerfMonitor
extends Label
## Affiche les FPS et journalise périodiquement une mesure (lisible via `adb logcat`).
## Ligne de log : "PERF t=<s> fps_avg=<n> fps_min=<n> frame_max_ms=<n> draw_calls=<n>".

@export var log_interval: float = 5.0

var _elapsed: float = 0.0
var _total: float = 0.0
var _frames: int = 0
var _worst_frame: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_total += delta
	_elapsed += delta
	_frames += 1
	_worst_frame = maxf(_worst_frame, delta)
	text = "%d FPS" % Engine.get_frames_per_second()
	if _elapsed >= log_interval:
		print("PERF t=%.0f fps_avg=%.1f fps_min=%.1f frame_max_ms=%.1f draw_calls=%d" % [
			_total, _frames / _elapsed, 1.0 / _worst_frame, _worst_frame * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
		_elapsed = 0.0
		_frames = 0
		_worst_frame = 0.0
