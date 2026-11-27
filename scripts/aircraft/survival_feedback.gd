class_name SurvivalFeedback
extends Node
## Retours PROVISOIRES des systèmes de survie, pilotés uniquement par leurs signaux :
## flamme moteur allongée pendant le boost, sons générés (aucun fichier audio),
## bip grave sur activation refusée. Le roulis d'esquive est appliqué par PlayerAircraft.
## Les sons sont synthétisés une fois au démarrage (aucune allocation en jeu).

const MIX_RATE: int = 22050

@export var boost_path: NodePath = ^"../Boost"
@export var flares_path: NodePath = ^"../Flares"
@export var dodge_path: NodePath = ^"../Dodge"
@export var engine_path: NodePath = ^"../Visual/EngineEffect"
## Longueur de flamme pendant le boost (× normal).
@export_range(1.0, 5.0, 0.1) var boost_flame_scale: float = 2.3
@export_range(0.5, 30.0, 0.5) var flame_sharpness: float = 10.0
@export_range(-40.0, 6.0, 0.5) var volume_db: float = -8.0

var _boost: BoostController
var _engine: Node3D
var _players: Dictionary = {}  # StringName -> AudioStreamPlayer


func _ready() -> void:
	_boost = get_node_or_null(boost_path) as BoostController
	_engine = get_node_or_null(engine_path) as Node3D
	_add_player(&"boost", _make_noise(0.40, 0.9, true))
	_add_player(&"flare", _make_noise(0.14, 0.6, false))
	_add_player(&"dodge", _make_noise(0.28, 0.5, true))
	_add_player(&"refused", _make_tone(0.10, 180.0))
	if _boost:
		_boost.started.connect(_play.bind(&"boost"))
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
	var p: AudioStreamPlayer = _players[key]
	p.play()


func _add_player(key: StringName, stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.name = &"Sfx_%s" % key
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	_players[key] = p


## Bruit filtré avec enveloppe (souffle). `rising` = attaque progressive.
static func _make_noise(duration: float, smoothing: float, rising: bool) -> AudioStreamWAV:
	var n: int = int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v: float = 0.0
	for i: int in n:
		var t: float = float(i) / float(n)
		var env: float = sin(PI * t) if rising else (1.0 - t) * (1.0 - t)
		v = lerpf(rng.randf_range(-1.0, 1.0), v, smoothing)
		data.encode_s16(i * 2, int(clampf(v * env * 0.8, -1.0, 1.0) * 32767.0))
	return _wav(data)


static func _make_tone(duration: float, freq: float) -> AudioStreamWAV:
	var n: int = int(duration * MIX_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i: int in n:
		var t: float = float(i) / float(MIX_RATE)
		var env: float = 1.0 - float(i) / float(n)
		data.encode_s16(i * 2, int(sin(TAU * freq * t) * env * 0.5 * 32767.0))
	return _wav(data)


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	return w
