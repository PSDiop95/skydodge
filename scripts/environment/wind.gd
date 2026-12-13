class_name Wind
extends RefCounted
## Accès partagé au vent de la carte (une ressource, chargée une fois).
## Statique plutôt qu'autoload : lu par des effets visuels seulement, sans état de jeu.

const DEFAULT_PATH: String = "res://resources/environment/wind_ocean.tres"

static var _profile: WindProfile


static func profile() -> WindProfile:
	if _profile == null:
		_profile = load(DEFAULT_PATH) as WindProfile
		if _profile == null:
			_profile = WindProfile.new()
	return _profile


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func velocity() -> Vector3:
	return profile().velocity(now())


static func gust() -> float:
	return profile().gust(now())
