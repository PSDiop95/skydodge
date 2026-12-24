class_name LevelFx
extends CanvasLayer
## Mise en scène d'une partie : style, ralentis, secousses, onde de choc, radio, radar
## de bord et plans de cinéma. Écoute les signaux du jeu, ne change aucune règle.

const INTRO_SECONDS := 2.6
const OUTRO_SECONDS := 2.2
const LAST_SECONDS := 25.0

var watcher := StyleWatcher.new()
var warp := TimeWarp.new()
var radio := RadioFeed.new()
var scope := RadarScope.new()
var popup := StylePopup.new()
var card := CinemaCard.new()
var _level: Node3D
var _session: SurvivalSession
var _camera: ChaseCamera
var _ring := ShockRing.new()
var _late := false
var _instruments := true


func setup(level: Node3D, session: SurvivalSession, camera: ChaseCamera, operation: IslandOperation, slow_motion: bool) -> void:
	layer = 2
	_level = level
	_session = session
	_camera = camera
	var aircraft := session.aircraft as PlayerAircraft
	warp.enabled = warp.enabled and slow_motion
	add_child(watcher)
	watcher.bind(session)
	add_child(warp)
	scope.pilot = aircraft
	scope.threats = session.threats
	scope.operation = operation
	popup.meter = watcher.meter
	for node: Control in [scope, radio, popup, card]:
		add_child(node)
	_ring.target = aircraft
	level.add_child(_ring)
	var shadow := WaterShadow.new()
	shadow.target = aircraft
	level.add_child(shadow)
	watcher.styled.connect(_on_styled)
	aircraft.boost.started.connect(_on_boost)
	session.health.damaged.connect(_on_damaged)
	session.health.destroyed.connect(_on_destroyed)
	session.run_started.connect(_on_run_started)
	if operation:
		operation.radioed.connect(radio.say)
		operation.detected.connect(func() -> void: warp.slow(0.45, 0.35))
		operation.achieved.connect(func() -> void: warp.slow(0.3, 0.45))
		if operation.trail:
			operation.trail.collected.connect(func(_i: int, _n: int) -> void: watcher.award(StyleMeter.Kind.SIGNAL))


## Éléments que les indicateurs de menace ne doivent pas recouvrir.
func obstacles() -> Array[Control]:
	return [scope, radio]


## Plan d'ouverture (première partie du niveau seulement) et consignes radio.
func open(mission: MissionDefinition) -> void:
	if DisplayServer.get_name() != "headless":
		_camera.play_intro(INTRO_SECONDS)
		_show_instruments(false)
		if mission == null:
			card.play("SURVIE LIBRE", "TENEZ LE PLUS LONGTEMPS POSSIBLE", INTRO_SECONDS + 0.4)
		elif mission.is_operation():
			var kicker := "CHAPITRE %d" % mission.chapter if mission.chapter > 0 else "CONTRAT DU JOUR"
			card.play(mission.title.to_upper(), "%s   ·   %s" % [kicker, mission.subject.to_upper()], INTRO_SECONDS + 0.4)
		else:
			card.play(mission.display_name.to_upper(), mission.objective_text().to_upper(), INTRO_SECONDS + 0.4)


## Plan final. À attendre avant d'afficher les résultats.
func close(result: Dictionary) -> void:
	radio.clear()
	warp.clear()
	if DisplayServer.get_name() == "headless" or result["outcome"] == "destroyed":
		return
	var won: bool = result["mission_status"] == "completed"
	_camera.play_outro(OUTRO_SECONDS)
	card.play("EXTRACTION RÉUSSIE" if won and _session.mission.is_operation() else ("MISSION RÉUSSIE" if won else "TEMPS ÉCOULÉ"),
		"VEGA VOUS REÇOIT CINQ SUR CINQ" if won else "LA CIBLE EST HORS D'ATTEINTE", OUTRO_SECONDS, UiKit.MINT if won else UiKit.RED)
	await get_tree().create_timer(OUTRO_SECONDS).timeout


func _on_run_started() -> void:
	_late = false
	_show_instruments(true)
	warp.clear()
	radio.clear()
	card.stop()
	if _session.mission:
		for line: String in _session.mission.radio_intro:
			radio.say(line)


## Instruments masqués sous le titre ; les commandes restent actives.
func _show_instruments(on: bool) -> void:
	_instruments = on
	scope.visible = on
	_level.hud.visible = on
	_level.gauge.get_parent().visible = on
	if _level.operation:
		_level.operation.overlay.visible = on


func _process(_delta: float) -> void:
	if not _instruments and not card.visible and _session.is_running():
		_show_instruments(true)
	var mission := _session.mission
	if _late or mission == null or mission.time_limit <= 0.0 or not _session.is_running():
		return
	if mission.time_limit - _session.tracker.time <= LAST_SECONDS:
		_late = true
		radio.interrupt("Plus que %d secondes. Rentrez !" % int(LAST_SECONDS))


func _on_styled(kind: StyleMeter.Kind, points: int, combo: int) -> void:
	popup.show_style(kind, points, combo)
	match kind:
		StyleMeter.Kind.NEAR_MISS:
			AudioCue.play(&"near_miss", 1.0 + 0.06 * (combo - 1))
			warp.slow(0.5, 0.12)
			_camera.shake(0.45)
			Haptics.pulse(25)
		StyleMeter.Kind.DODGE:
			AudioCue.play(&"near_miss", 1.15)
			warp.slow(0.35, 0.22)
			Haptics.pulse(35)


func _on_boost() -> void:
	_ring.burst()
	_camera.shake(0.4)
	AudioCue.play(&"sonic")


func _on_damaged(_amount: float, _left: float, _source: Node) -> void:
	_camera.shake(0.9)
	Haptics.pulse(120)


func _on_destroyed() -> void:
	warp.slow(0.25, 0.9)
	_camera.shake(1.0)
	Haptics.pulse(400)
