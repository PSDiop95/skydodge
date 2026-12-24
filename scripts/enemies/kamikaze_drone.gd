class_name KamikazeDrone
extends Threat
## Drone kamikaze : apparaît loin devant, intercepte le joueur avec une poursuite
## plus lente mais plus agile qu'un missile, avec une oscillation latérale
## configurable qui rend sa trajectoire moins rectiligne.

const EngineEffectScript: GDScript = preload("res://scripts/aircraft/engine_effect.gd")

var _phase_offset: float = 0.0


func _ready() -> void:
	super._ready()
	var visual: Node3D = _make_visual_root()
	visual.add_child(preload("res://assets/recon/sentinel.glb").instantiate())
	var engine: Node3D = EngineEffectScript.new()
	engine.name = &"EngineEffect"
	engine.set(&"color", Color(0.3, 0.8, 1.0))
	engine.set(&"base_length", 0.6)
	engine.set(&"radius", 0.15)
	engine.position = Vector3(0, 0, 0.8)
	visual.add_child(engine)


func _on_activated() -> void:
	_phase_offset = randf() * TAU


func _update_behaviour(delta: float) -> void:
	pursue(delta)
	if profile.wobble_amplitude > 0.0 and profile.wobble_frequency > 0.0:
		var w: float = TAU * profile.wobble_frequency
		var side: Vector3 = heading.cross(Vector3.UP)
		if side.length_squared() > 0.0001:
			# Dérivée d'un sinus : déplacement latéral borné à ±wobble_amplitude.
			velocity += side.normalized() * profile.wobble_amplitude * w * cos(w * age + _phase_offset)
