class_name WindBuffet
extends Node
## Secousses de l'avion dans le vent : petites oscillations de roulis/tangage du MODÈLE
## (PlayerAircraft.visual_offset), plus fortes dans les rafales et sous boost.
## Purement visuel : trajectoire, collisions et commandes inchangées.

## Multiplicateur des secousses pendant le boost.
const BOOST_FACTOR: float = 1.6
## Fréquences des oscillations (Hz) : mélange non périodique, lisible mais pas mécanique.
const ROLL_HZ: Vector2 = Vector2(2.3, 5.1)
const PITCH_HZ: Vector2 = Vector2(1.7, 4.3)

var aircraft: PlayerAircraft
var boost: BoostController
var _time: float = 0.0


func _process(delta: float) -> void:
	step(delta)


## Amplitude courante (radians) selon la rafale et le boost.
func amplitude() -> float:
	var wind: WindProfile = Wind.profile()
	var gust01: float = clampf((Wind.gust() - 1.0) / maxf(wind.gust_strength, 0.01) * 0.5 + 0.5, 0.0, 1.0)
	var a: float = deg_to_rad(wind.buffet_degrees) * (0.35 + 0.65 * gust01)
	if boost != null and boost.active:
		a *= BOOST_FACTOR
	return a


func step(delta: float) -> void:
	if aircraft == null:
		return
	_time += delta
	var a: float = amplitude()
	var roll: float = 0.6 * sin(_time * TAU * ROLL_HZ.x) + 0.4 * sin(_time * TAU * ROLL_HZ.y + 0.7)
	var pitch: float = 0.6 * sin(_time * TAU * PITCH_HZ.x + 1.9) + 0.4 * sin(_time * TAU * PITCH_HZ.y)
	aircraft.visual_offset = Vector3(pitch * a * 0.6, 0.0, roll * a)
