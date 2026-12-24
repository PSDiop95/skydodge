class_name SurvivalHud
extends Control
## HUD du mode Survie : score, chronomètre, distance et niveau de difficulté.
## Lecture seule (SurvivalSession, ThreatDirector). Les textes ne sont réécrits que
## lorsque la valeur affichée change (aucune allocation de String par frame sinon).

@onready var _score_label: Label = %ScoreLabel
@onready var _time_label: Label = %TimeLabel
@onready var _info_label: Label = %InfoLabel
@onready var _mission_label: Label = %MissionLabel

var _session: SurvivalSession
var _shown_score: int = -1
var _shown_seconds: int = -1
var _shown_info: int = -1
var _shown_mission: int = -1
var _shown_run_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func bind(session: SurvivalSession) -> void:
	_session = session
	set_process(true)
	refresh()


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	if _session == null:
		return
	var tracker: ScoreTracker = _session.tracker
	var s: int = tracker.score()
	if s != _shown_score:
		_shown_score = s
		_score_label.text = format_score(s)
	var clock := tracker.time
	var mission := _session.mission
	if mission and mission.is_operation() and mission.time_limit > 0:
		clock = ceilf(maxf(0, mission.time_limit - clock))
		_time_label.modulate = Color("#ffb357") if clock <= 20 else Color.WHITE
	var secs: int = floori(clock)
	if secs != _shown_seconds:
		_shown_seconds = secs
		_time_label.text = format_time(clock)
	# Distance arrondie à 10 m et niveau, regroupés dans une clé entière.
	var info: int = floori(tracker.distance / 10.0) * 100 + _session.director.level()
	if info != _shown_info:
		_shown_info = info
		_info_label.text = "%s   NIV %d" % [format_distance(tracker.distance), _session.director.level()]
	_refresh_mission()


## Ligne de mission (objectif et progression), seulement pendant une mission.
func _refresh_mission() -> void:
	var mt: MissionTracker = _session.mission_tracker
	_mission_label.visible = mt != null and not mt.mission.is_operation()
	if not _mission_label.visible:
		_shown_mission = -1
		return
	var value: int = floori(mt.current_value())
	if value != _shown_mission or _session.run_id != _shown_run_id:
		_shown_mission = value
		_shown_run_id = _session.run_id
		_mission_label.text = "%s   %s" % [mt.mission.display_name, mt.mission.progress_text(mt.current_value())]


## 12345 -> "12 345" (espace entre les milliers).
static func format_score(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	var n: int = digits.length()
	for i: int in n:
		if i > 0 and (n - i) % 3 == 0:
			out += " "
		out += digits[i]
	return ("-" if value < 0 else "") + out


## Secondes -> "mm:ss".
static func format_time(seconds: float) -> String:
	var total: int = floori(maxf(seconds, 0.0))
	return "%02d:%02d" % [total / 60, total % 60]


## Mètres -> "850 m" ou "1,25 km".
static func format_distance(meters: float) -> String:
	if meters < 1000.0:
		return "%d m" % floori(meters)
	return ("%.2f km" % (meters / 1000.0)).replace(".", ",")
