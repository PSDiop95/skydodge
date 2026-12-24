extends Node
## Gestionnaire audio : trois bus indépendants (Musique / Effets / Ambiance), coupure
## par bus, réglages persistés, boucles (moteur, ambiance, musiques) et effets ponctuels
## avec anti-saturation (intervalle minimal par effet + polyphonie bornée).
## Les alertes de danger sont prioritaires : jamais refusées, et elles baissent brièvement
## les autres effets. Tous les sons sont synthétisés en interne (art_work/audio_synth.py).

const SETTINGS_PATH: String = "user://audio_settings.cfg"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUSES: Array[StringName] = [BUS_MUSIC, BUS_SFX, BUS_AMBIENCE]
const SFX_POLYPHONY: int = 8
const DUCK_DB: float = -6.0
const DUCK_TIME: float = 0.7

## clé -> {path, bus, interval (s), priority}
const SFX: Dictionary = {
	&"boost": {"path": "res://assets/audio/sfx/boost.wav", "interval": 0.2},
	&"flare": {"path": "res://assets/audio/sfx/flare.wav", "interval": 0.08},
	&"dodge": {"path": "res://assets/audio/sfx/dodge.wav", "interval": 0.2},
	&"refused": {"path": "res://assets/audio/sfx/refused.wav", "interval": 0.25},
	&"missile_alert": {"path": "res://assets/audio/sfx/missile_alert.wav", "interval": 0.9, "priority": true},
	&"explosion": {"path": "res://assets/audio/sfx/explosion.wav", "interval": 0.08},
	&"impact": {"path": "res://assets/audio/sfx/impact.wav", "interval": 0.1},
	&"destroyed": {"path": "res://assets/audio/sfx/destroyed.wav", "interval": 1.0, "priority": true},
	&"collect": {"path": "res://assets/audio/sfx/collect.wav", "interval": 0.05},
	&"reward": {"path": "res://assets/audio/sfx/reward.wav", "interval": 0.3},
	&"ui_click": {"path": "res://assets/audio/sfx/ui_click.wav", "interval": 0.04},
	&"ui_back": {"path": "res://assets/audio/sfx/ui_back.wav", "interval": 0.04},
	&"radio": {"path": "res://assets/audio/sfx/radio.wav", "interval": 0.4},
	&"signal": {"path": "res://assets/audio/sfx/signal.wav", "interval": 0.05},
	&"shutter": {"path": "res://assets/audio/sfx/shutter.wav", "interval": 0.2},
	&"near_miss": {"path": "res://assets/audio/sfx/near_miss.wav", "interval": 0.1},
	&"exposed": {"path": "res://assets/audio/sfx/exposed.wav", "interval": 1.2, "priority": true},
	&"detected": {"path": "res://assets/audio/sfx/detected.wav", "interval": 2.0, "priority": true},
	&"lock": {"path": "res://assets/audio/sfx/lock.wav", "interval": 0.3},
	&"medal": {"path": "res://assets/audio/sfx/medal.wav", "interval": 0.1},
	&"thunder": {"path": "res://assets/audio/sfx/thunder.wav", "interval": 2.0},
	&"sonic": {"path": "res://assets/audio/sfx/sonic.wav", "interval": 0.4},
}
const MUSIC: Dictionary = {
	&"menu": "res://assets/audio/music/menu_v2.wav",
	&"gameplay": "res://assets/audio/music/gameplay_loop.wav",
	&"stealth": "res://assets/audio/music/stealth_loop.wav",
	&"danger": "res://assets/audio/music/danger_loop.wav",
}
## Musiques composées sur la même grille : elles s'enchaînent sans rupture de tempo.
const SYNCED: Array[StringName] = [&"stealth", &"danger"]
const ENGINE_PATH: String = "res://assets/audio/sfx/engine_loop.wav"
const AMBIENCE_PATH: String = "res://assets/audio/ambience/ocean_wind_loop.wav"
const ENGINE_BASE_DB: float = -12.0

var _volume: Dictionary = {BUS_MUSIC: 0.6, BUS_SFX: 0.9, BUS_AMBIENCE: 0.6}
var _muted: Dictionary = {BUS_MUSIC: false, BUS_SFX: false, BUS_AMBIENCE: false}
var _streams: Dictionary = {}
var _last_play: Dictionary = {}  # clé -> instant (ms)
var _sfx_players: Array[AudioStreamPlayer] = []
var _engine: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_key: StringName = &""
var _engine_boost: float = 0.0
var _engine_goal: float = 0.0
var _engine_on: bool = false
var _duck_db := 0.0
var _music_fade: Tween
## Compteur de lectures acceptées / refusées (tests et diagnostic).
var played_count: int = 0
var dropped_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in SFX_POLYPHONY:
		_sfx_players.append(_make_player(BUS_SFX))
	_engine = _make_player(BUS_SFX)
	_engine.stream = _loop(ENGINE_PATH)
	_engine.volume_db = ENGINE_BASE_DB
	_ambience = _make_player(BUS_AMBIENCE)
	_ambience.stream = _loop(AMBIENCE_PATH)
	_music_a = _make_player(BUS_MUSIC)
	_music_b = _make_player(BUS_MUSIC)
	load_settings()
	# Clic d'interface sur tout bouton standard, sans câblage dans chaque écran.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_on_ui_pressed):
		node.pressed.connect(_on_ui_pressed)


func _on_ui_pressed() -> void:
	play_sfx(&"ui_click")


func _process(delta: float) -> void:
	if not _engine_on:
		return
	_engine_boost = move_toward(_engine_boost, _engine_goal, delta * 3.0)
	_engine.pitch_scale = 1.0 + 0.5 * _engine_boost
	_duck_db = move_toward(_duck_db, 0, absf(DUCK_DB) * delta / DUCK_TIME)
	_engine.volume_db = ENGINE_BASE_DB + 4.0 * _engine_boost + _duck_db


# --- Réglages ----------------------------------------------------------------

func set_volume(bus: StringName, linear: float) -> void:
	_volume[bus] = clampf(linear, 0.0, 1.0)
	_apply_bus(bus)


func volume(bus: StringName) -> float:
	return _volume[bus]


func set_muted(bus: StringName, muted: bool) -> void:
	_muted[bus] = muted
	_apply_bus(bus)


func is_muted(bus: StringName) -> bool:
	return _muted[bus]


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for b: StringName in BUSES:
		cfg.set_value("audio", "%s_volume" % b, _volume[b])
		cfg.set_value("audio", "%s_muted" % b, _muted[b])
	cfg.save(SETTINGS_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		for b: StringName in BUSES:
			_volume[b] = clampf(float(cfg.get_value("audio", "%s_volume" % b, _volume[b])), 0.0, 1.0)
			_muted[b] = bool(cfg.get_value("audio", "%s_muted" % b, false))
	for b: StringName in BUSES:
		_apply_bus(b)


# --- Effets ponctuels --------------------------------------------------------

## Joue l'effet `key`. Retourne false s'il est refusé (anti-saturation ou clé inconnue).
func play_sfx(key: StringName, pitch: float = 1.0) -> bool:
	if not SFX.has(key):
		push_warning("AudioManager: effet inconnu %s" % key)
		return false
	var def: Dictionary = SFX[key]
	var now: int = Time.get_ticks_msec()
	var interval_ms: int = int(float(def["interval"]) * 1000.0)
	if now - int(_last_play.get(key, -100000)) < interval_ms:
		dropped_count += 1
		return false
	var priority: bool = bool(def.get("priority", false))
	var player: AudioStreamPlayer = _free_sfx_player()
	if player == null:
		if not priority:
			dropped_count += 1
			return false
		player = _sfx_players[0]  # alerte : prend la place du plus ancien
	_last_play[key] = now
	player.stream = _stream(def["path"])
	player.volume_db = 0.0
	player.pitch_scale = pitch
	player.play()
	played_count += 1
	if priority:
		_duck_others()
	return true


func _free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_players:
		if not p.playing:
			return p
	return null


func active_sfx_count() -> int:
	var n: int = 0
	for p in _sfx_players:
		if p.playing:
			n += 1
	return n


## Baisse brièvement le bus d'effets pour qu'une alerte reste audible, via le moteur.
func _duck_others() -> void:
	_duck_db = DUCK_DB


# --- Boucles -----------------------------------------------------------------

## Démarre/arrête le moteur et l'ambiance pendant une partie.
func set_gameplay_active(active: bool) -> void:
	_engine_on = active
	if active:
		_engine_boost = 0.0
		_engine_goal = 0.0
		_engine.pitch_scale = 1.0
		_engine.volume_db = ENGINE_BASE_DB
		if not _engine.playing:
			_engine.play()
		if not _ambience.playing:
			_ambience.play()
	else:
		_engine.stop()
		_ambience.stop()


func is_engine_playing() -> bool:
	return _engine.playing


func is_ambience_playing() -> bool:
	return _ambience.playing


func set_engine_boost(boosting: bool) -> void:
	_engine_goal = 1.0 if boosting else 0.0


func engine_pitch() -> float:
	return _engine.pitch_scale


## Musique `key` (&"menu", &"gameplay") avec fondu enchaîné ; &"" = silence.
func play_music(key: StringName, fade: float = 1.0) -> void:
	if key == _music_key:
		return
	if _music_fade:
		_music_fade.kill()
	_music_fade = create_tween().set_parallel()
	_music_fade.tween_interval(fade)
	var synced: bool = SYNCED.has(key) and SYNCED.has(_music_key)
	_music_key = key
	var old: AudioStreamPlayer = _music_a if _music_a.playing else _music_b
	var fresh: AudioStreamPlayer = _music_b if old == _music_a else _music_a
	if old.playing:
		fresh.stop()
		_music_fade.tween_property(old, "volume_db", -60.0, fade)
		_music_fade.tween_callback(old.stop).set_delay(fade)
	if key != &"" and MUSIC.has(key):
		fresh.stream = _loop(MUSIC[key])
		fresh.volume_db = -60.0
		fresh.play(old.get_playback_position() if synced and old.playing else 0.0)
		_music_fade.tween_property(fresh, "volume_db", 0.0, fade)


func current_music() -> StringName:
	return _music_key


# --- Interne -----------------------------------------------------------------

func _ensure_buses() -> void:
	for b: StringName in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var idx: int = AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, &"Master")
	# Un limiteur sur Master évite la saturation lorsque beaucoup d'effets se cumulent.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)


func _apply_bus(bus: StringName) -> void:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(_volume[bus], 0.0001)))
	AudioServer.set_bus_mute(idx, _muted[bus] or _volume[bus] <= 0.0)


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path)
	return _streams[path]


## Flux WAV en boucle continue (bornes de boucle posées sur l'échantillon final).
func _loop(path: String) -> AudioStream:
	var s: AudioStream = _stream(path)
	var wav := s as AudioStreamWAV
	if wav and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
	return s
