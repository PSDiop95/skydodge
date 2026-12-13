class_name SurfaceToAirMissile
extends Threat
## Missile sol-air : un lanceur au sol signale l'attaque (feu clignotant) pendant
## `arming_delay`, puis le missile monte verticalement pendant `climb_duration`
## avant de poursuivre le joueur (poursuite arcade, virage borné).
## Le lanceur est un nœud frère (SamLauncher) : il survit à la désactivation du
## missile et se retire progressivement au lieu de disparaître d'un coup.

enum Phase { WARNING, CLIMB, PURSUIT }

@export var body_color: Color = Color(0.95, 0.6, 0.1)
## Durée de la montée verticale après le lancement (s).
@export_range(0.0, 5.0, 0.05) var climb_duration: float = 0.6
## Fréquence de clignotement de l'alerte (Hz).
@export var warning_blink_hz: float = 5.0

var phase: Phase = Phase.WARNING
var launch_position: Vector3 = Vector3.ZERO

var launcher: SamLauncher
var _trail: TrailEffect


func _ready() -> void:
	super._ready()
	var visual: Node3D = _make_visual_root()
	ThreatVisuals.build_missile(visual, body_color, 2.0)
	_trail = TrailEffect.new()
	# Fumée de propulseur : volutes qui s'élargissent, dérivent au vent, ~1,6 s de long.
	_trail.start_size = 0.6
	_trail.end_size = 3.6
	_trail.segment_count = 40
	_trail.sample_interval = 0.045
	_trail.jitter = 0.35
	_trail.drift_with_wind = true
	_trail.color = Color(0.9, 0.9, 0.88, 0.85)
	_trail.name = &"Trail"
	add_child(_trail)
	# Frère et non enfant : masquer le missile ne masque pas le lanceur.
	launcher = SamLauncher.new()
	launcher.name = &"%sLauncher" % name
	_attach_launcher.call_deferred()


func _attach_launcher() -> void:
	if is_instance_valid(launcher) and is_inside_tree() and not launcher.is_inside_tree():
		get_parent().add_child(launcher)


func _notification(what: int) -> void:
	# PREDELETE et non _exit_tree : un retrait temporaire de l'arbre ne détruit pas le lanceur.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(launcher):
		if launcher.is_inside_tree():
			launcher.queue_free()
		else:
			launcher.free()


func deactivate() -> void:
	super.deactivate()
	if is_instance_valid(launcher) and launcher.is_inside_tree():
		launcher.retire()


func _on_activated() -> void:
	launch_position = global_position
	launcher.deploy(Vector3(global_position.x, 0.0, global_position.z))
	phase = Phase.WARNING
	speed = 0.0
	heading = Vector3.UP
	velocity = Vector3.UP * 0.001  # orientation verticale sur la rampe
	_trail.clear()
	_trail.emitting = false


func _update_behaviour(delta: float) -> void:
	match phase:
		Phase.WARNING:
			speed = 0.0
			velocity = Vector3.UP * 0.001
			if age >= profile.arming_delay:
				phase = Phase.CLIMB
				speed = profile.initial_speed
				_trail.emitting = true
		Phase.CLIMB:
			velocity = Vector3.UP * speed
			if age >= profile.arming_delay + climb_duration:
				phase = Phase.PURSUIT
		Phase.PURSUIT:
			pursue(delta)


func _update_visual(_delta: float) -> void:
	launcher.set_warning(phase == Phase.WARNING and fmod(age * warning_blink_hz, 1.0) < 0.5)
