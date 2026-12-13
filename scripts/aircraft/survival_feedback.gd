class_name SurvivalFeedback
extends Node
## Retours PROVISOIRES des systèmes de survie, pilotés uniquement par leurs signaux :
## flamme moteur allongée pendant le boost, sons via AudioManager,
## bip grave sur activation refusée. Le roulis d'esquive est appliqué par PlayerAircraft.

@export var boost_path: NodePath = ^"../Boost"
@export var flares_path: NodePath = ^"../Flares"
@export var dodge_path: NodePath = ^"../Dodge"
@export var engine_path: NodePath = ^"../Visual/EngineEffect"
## Longueur de flamme pendant le boost (× normal).
@export_range(1.0, 5.0, 0.1) var boost_flame_scale: float = 2.3
@export_range(0.5, 30.0, 0.5) var flame_sharpness: float = 10.0

var _boost: BoostController
var _engine: Node3D


func _ready() -> void:
	_boost = get_node_or_null(boost_path) as BoostController
	_engine = get_node_or_null(engine_path) as Node3D
	if _boost:
		_boost.started.connect(_on_boost_started)
		_boost.stopped.connect(AudioCue.engine_boost.bind(false))
		_boost.activation_refused.connect(_play.bind(&"refused"))
	var flares := get_node_or_null(flares_path) as FlareController
	if flares:
		flares.deployed.connect(func(_f: Flare, _n: int) -> void: _play(&"flare"))
		flares.activation_refused.connect(_play.bind(&"refused"))
	var dodge := get_node_or_null(dodge_path) as DodgeController
	if dodge:
		dodge.started.connect(func(_d: Vector2) -> void: _play(&"dodge"))
		dodge.activation_refused.connect(_play.bind(&"refused"))


func _process(delta: float) -> void:
	if _engine == null or _boost == null:
		return
	var goal: float = boost_flame_scale if _boost.active else 1.0
	var k: float = 1.0 - exp(-flame_sharpness * delta)
	_engine.set(&"intensity", lerpf(float(_engine.get(&"intensity")), goal, k))


func _play(key: StringName) -> void:
	AudioCue.play(key)


func _on_boost_started() -> void:
	AudioCue.play(&"boost")
	AudioCue.engine_boost(true)
