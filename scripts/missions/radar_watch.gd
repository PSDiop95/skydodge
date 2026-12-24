extends RefCounted
## Le relief et le vol bas réduisent l’exposition. Une interception lancée se poursuit.
var exposure := 0.0
var detected := false
var masked := false
## Vitesse d'exposition de l'avion (revêtement, furtivité). 1 = normale.
var sensitivity := 1.0
## Baisse appliquée au dernier pas, annulée si l’avion est vu directement.
var _relief := 0.0


func step(dt: float, distance: float, altitude: float, boost: bool, hidden: bool, mission: MissionDefinition) -> void:
	masked = hidden or distance > mission.watch_radius or (altitude < mission.cover_altitude and not boost)
	var rate := sensitivity / mission.detection_seconds
	if masked:
		rate = -1.5 / mission.detection_seconds
	elif boost:
		rate *= 2
	_relief = minf(exposure, maxf(-dt * rate, 0.0))
	_change(dt * rate)


## Exposition directe (projecteur, regard du courrier), en plus du radar.
func expose(amount: float) -> void:
	masked = false
	_change(amount * sensitivity + _relief)
	_relief = 0.0


func _change(amount: float) -> void:
	exposure = clampf(exposure + amount, 0, 1)
	if exposure >= 1:
		detected = true


func status() -> String:
	if detected:
		return "INTERCEPTION"
	if masked:
		return "DISCRET"
	return "REPÉRÉ" if exposure >= 0.65 else "SURVEILLÉ"
