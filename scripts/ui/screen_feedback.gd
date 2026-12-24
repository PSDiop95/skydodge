class_name ScreenFeedback
extends CanvasLayer
## Retours visuels de la partie, pilotés par signaux (aucune mécanique ajoutée) :
## - liseré rouge à l'impact, puis pulsation lente tant que l'avion est endommagé ;
## - traits de vitesse sur les bords pendant le boost ;
## - bandeau « ALERTE MISSILE / DRONE » à l'apparition d'une menace ;
## - bandeau « NIVEAU n » à chaque palier de difficulté ;
## - fondu d'entrée au début d'une partie.
## Le centre de l'écran reste libre. Le calque plein écran est caché quand rien ne s'affiche.

const SHADER_PATH: String = "res://assets/ui/canvas_ui_screen_feedback.gdshader"
const DAMAGE_SHADER_PATH: String = "res://assets/ui/canvas_ui_screen_damage.gdshader"
const FLASH_TIME: float = 0.6
const ALERT_TIME: float = 1.6
const LEVEL_TIME: float = 1.6
const FADE_TIME: float = 0.6
const DANGER_HZ: float = 1.4
const SPEED_SHARPNESS: float = 6.0

var damage_flash: float = 0.0
var danger_active: bool = false
var speed_amount: float = 0.0
var alert_left: float = 0.0
var level_left: float = 0.0
var fade_left: float = 0.0

var alert_label: Label
var level_label: Label
var _rect: ColorRect
## Liseré de dégâts seul, shader minimal (enfant 0) ; `_rect` = traits de vitesse (enfant 1).
var _damage_rect: ColorRect
var _damage_material: ShaderMaterial
var _fade: ColorRect
var _material: ShaderMaterial
var _boost: BoostController
var _director: ThreatDirector
var _shown_level: int = 1
var _clock: float = 0.0
## Images restantes où le calque est dessiné à vide : compile son shader pendant le fondu
## d'entrée plutôt qu'au premier impact (pic de 61–65 ms mesuré sur SM-A235F).
var _warm_frames: int = 0
var _primed := false


func _init() -> void:
	layer = 4
	_damage_rect = ColorRect.new()
	_damage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_material = ShaderMaterial.new()
	_damage_material.shader = load(DAMAGE_SHADER_PATH)
	_damage_rect.material = _damage_material
	_damage_rect.visible = false
	add_child(_damage_rect)
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = load(SHADER_PATH)
	_rect.material = _material
	_rect.visible = false
	add_child(_rect)
	alert_label = _make_label(54, 212.0)
	level_label = _make_label(44, 286.0)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.color = Color(0.02, 0.05, 0.1, 1.0)
	_fade.visible = false
	add_child(_fade)


func _make_label(size: int, top: float) -> Label:
	var l := Label.new()
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.offset_left = 0.0
	l.offset_right = 0.0
	l.offset_top = top
	l.offset_bottom = top + size + 20.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 10)
	l.visible = false
	add_child(l)
	return l


func bind(health: AircraftHealth, boost: BoostController, threats: ThreatManager, director: ThreatDirector) -> void:
	_boost = boost
	_director = director
	health.damaged.connect(_on_damaged)
	health.state_changed.connect(_on_state_changed)
	threats.threat_spawned.connect(_on_threat_spawned)


## Remise à zéro au début de chaque partie, avec fondu d'entrée.
func reset() -> void:
	damage_flash = 0.0
	danger_active = false
	speed_amount = 0.0
	alert_left = 0.0
	level_left = 0.0
	_shown_level = 1
	alert_label.visible = false
	level_label.visible = false
	fade_left = FADE_TIME
	_fade.color.a = 1.0
	_fade.visible = true
	_warm_frames = 0 if _primed else 1
	_primed = true
	_apply()


## Intensité du liseré : flash d'impact (décroissant) ou pulsation d'avion endommagé.
static func vignette_strength(flash: float, danger: bool, clock: float) -> float:
	# Pulsation discrète (essai sur SM-A235F : 0,25 ± 0,2 teintait trop les côtés de l'écran).
	var pulse: float = (0.16 + 0.1 * sin(clock * TAU * DANGER_HZ)) if danger else 0.0
	return clampf(maxf(flash, pulse), 0.0, 1.0)


func _process(delta: float) -> void:
	_clock += delta
	damage_flash = maxf(damage_flash - delta / FLASH_TIME, 0.0)
	var goal: float = 1.0 if (_boost != null and _boost.active) else 0.0
	speed_amount = lerpf(speed_amount, goal, 1.0 - exp(-SPEED_SHARPNESS * delta))
	if speed_amount < 0.01:
		speed_amount = 0.0
	if _director != null:
		var lv: int = _director.level()
		if lv > _shown_level:
			level_label.text = "NIVEAU %d" % lv
			level_left = LEVEL_TIME
		_shown_level = lv
	alert_left = maxf(alert_left - delta, 0.0)
	level_left = maxf(level_left - delta, 0.0)
	_show_banner(alert_label, alert_left, true)
	_show_banner(level_label, level_left, false)
	if fade_left > 0.0:
		fade_left = maxf(fade_left - delta, 0.0)
		_fade.color.a = fade_left / FADE_TIME
		_fade.visible = fade_left > 0.0
	_apply()


func _show_banner(label: Label, left: float, blink: bool) -> void:
	var on: bool = left > 0.0
	if on and blink:
		on = fmod(left * 5.0, 1.0) < 0.7
	label.visible = on
	if on:
		label.modulate.a = clampf(left / 0.4, 0.0, 1.0)


func _apply() -> void:
	var dmg: float = vignette_strength(damage_flash, danger_active, _clock)
	if dmg > 0.01 or _damage_rect.visible or _warm_frames > 0:
		_damage_material.set_shader_parameter(&"damage", dmg)
	if speed_amount > 0.01 or _rect.visible or _warm_frames > 0:
		_material.set_shader_parameter(&"speed", speed_amount)
	_damage_rect.visible = dmg > 0.01 or _warm_frames > 0
	_rect.visible = speed_amount > 0.01 or _warm_frames > 0
	_warm_frames = maxi(_warm_frames - 1, 0)


func _on_damaged(_amount: float, _resistance: float, _source: Node) -> void:
	damage_flash = 1.0


func _on_state_changed(_previous: AircraftHealth.State, current: AircraftHealth.State) -> void:
	danger_active = current == AircraftHealth.State.DAMAGED
	if current == AircraftHealth.State.DESTROYED:
		damage_flash = 1.0


func _on_threat_spawned(_threat: Threat, type: ThreatManager.Type) -> void:
	if type == ThreatManager.Type.KAMIKAZE:
		alert_label.text = "ALERTE DRONE"
		alert_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.2))
	else:
		alert_label.text = "ALERTE MISSILE"
		alert_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
	alert_left = ALERT_TIME
