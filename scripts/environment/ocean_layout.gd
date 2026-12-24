class_name OceanLayout
extends RefCounted
## Plan de disposition des décors océan (calcul pur, reproductible par variante).
## Aucune collision : les décors sont purement visuels et restent hors du cœur de la
## zone de combat (rayon `clear_radius`) pour ne pas gêner la lecture des menaces.

const VARIANT_COUNT: int = 3
## Pièces d'îles et leur emprise (rayon d'écume en m, mesuré sur le kit Blender).
const ISLANDS: Array[Dictionary] = [
	{"name": "island_small", "foam": "foam_small", "radius": 52.0},
	{"name": "island_medium", "foam": "foam_medium", "radius": 88.0},
	{"name": "island_large", "foam": "foam_large", "radius": 135.0},
]
const CLOUDS: Array[String] = ["cloud_a", "cloud_b", "cloud_c"]

## Rayon central libre de tout décor (m) : la scène de combat reste dégagée.
const CLEAR_RADIUS: float = 500.0
const OUTER_RADIUS: float = 1400.0
const CLOUD_MIN_RADIUS: float = 650.0
const CLOUD_MIN_Y: float = 200.0
const CLOUD_MAX_Y: float = 360.0

## Variante reproductible dérivée de l'identifiant de mission (0 en Survie libre).
static func variant_for(mission: MissionDefinition) -> int:
	if mission == null:
		return 0
	if mission.variant >= 0:
		return mission.variant
	if mission.track_carrier:
		return 1
	return absi(String(mission.id).hash()) % VARIANT_COUNT


## Navires : pièce, sillage, demi-longueur (m, position de la poupe), vitesse (m/s).
const SHIPS: Array[Dictionary] = [
	{"name": "ship_carrier", "wake": "wake_l", "stern": 75.0, "speed": 4.0, "reach": 95.0},
	{"name": "ship_destroyer", "wake": "wake_m", "stern": 33.0, "speed": 7.0, "reach": 50.0},
	{"name": "ship_destroyer", "wake": "wake_m", "stern": 33.0, "speed": 7.0, "reach": 50.0},
	{"name": "ship_boat", "wake": "wake_s", "stern": 10.0, "speed": 9.0, "reach": 25.0},
]
const PLATFORMS: Array[String] = ["platform_mil_a", "platform_mil_b"]
## Rayon d'emprise de l'île principale (anneau d'écume compris) et des plateformes.
const MAIN_ISLAND_RADIUS: float = 170.0
const PLATFORM_RADIUS: float = 45.0
## Distance au centre au-delà de laquelle un navire est invisible (brouillard) : il y est recyclé.
const SHIP_WRAP_RADIUS: float = 1800.0
## Écart maximal du cap d'un navire par rapport à la tangente du cercle (rad) : le navire
## longe la zone de combat au lieu de la traverser.
const SHIP_MAX_TILT: float = 0.35

## Chaque entrée : {name, foam, position (Vector3), yaw, scale, kind}.
## kind : "island" | "main_island" | "spire" | "reef" | "platform" | "ship" | "cloud".
## Les navires portent aussi `wake`, `stern`, `speed`, `dir` (Vector3 horizontal).
static func build(variant: int, island_count: int = 6, cloud_count: int = 8) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * (posmod(variant, VARIANT_COUNT) + 1)
	var out: Array[Dictionary] = []
	var taken: Array[Vector3] = []  # x,z = centre, y = rayon d'emprise
	var hero: Vector2 = _free_spot(rng, MAIN_ISLAND_RADIUS, taken)
	if hero != Vector2.INF:
		taken.append(Vector3(hero.x, MAIN_ISLAND_RADIUS, hero.y))
		out.append(_entry("island_main", Vector3(hero.x, 0.0, hero.y), rng.randf() * TAU, 1.0, "main_island", "foam_main"))
	for i in island_count:
		var def: Dictionary = ISLANDS[rng.randi_range(0, ISLANDS.size() - 1)]
		var r: float = float(def["radius"])
		var pos: Vector2 = _free_spot(rng, r, taken)
		if pos == Vector2.INF:
			continue
		taken.append(Vector3(pos.x, r, pos.y))
		out.append(_entry(def["name"], Vector3(pos.x, 0.0, pos.y), rng.randf() * TAU, 1.0, "island", def["foam"]))
	for pf: String in PLATFORMS:
		var pp: Vector2 = _free_spot(rng, PLATFORM_RADIUS, taken)
		if pp != Vector2.INF:
			taken.append(Vector3(pp.x, PLATFORM_RADIUS, pp.y))
			out.append(_entry(pf, Vector3(pp.x, 0.0, pp.y), rng.randf() * TAU, 1.0, "platform"))
	for i in 5:
		var nm: String = "spire_a" if rng.randf() < 0.5 else "spire_b"
		var pos2: Vector2 = _free_spot(rng, 40.0, taken)
		if pos2 != Vector2.INF:
			taken.append(Vector3(pos2.x, 40.0, pos2.y))
			out.append(_entry(nm, Vector3(pos2.x, 0.0, pos2.y), rng.randf() * TAU, rng.randf_range(0.8, 1.2), "spire"))
	for i in 4:
		var nm2: String = "reef_a" if rng.randf() < 0.5 else "reef_b"
		var pos3: Vector2 = _free_spot(rng, 40.0, taken)
		if pos3 != Vector2.INF:
			taken.append(Vector3(pos3.x, 40.0, pos3.y))
			out.append(_entry(nm2, Vector3(pos3.x, 0.0, pos3.y), rng.randf() * TAU, rng.randf_range(1.0, 2.2), "reef"))
	for def: Dictionary in SHIPS:
		var ship: Dictionary = _ship_entry(rng, def, taken)
		if not ship.is_empty():
			out.append(ship)
	for i in cloud_count:
		var a: float = rng.randf() * TAU
		var d: float = rng.randf_range(CLOUD_MIN_RADIUS, OUTER_RADIUS)
		var y: float = rng.randf_range(CLOUD_MIN_Y, CLOUD_MAX_Y)
		out.append(_entry(CLOUDS[rng.randi_range(0, CLOUDS.size() - 1)], Vector3(cos(a) * d, y, sin(a) * d),
			rng.randf() * TAU, rng.randf_range(0.8, 1.5), "cloud"))
	return out


## Navire sur un cap proche de la tangente, dont toute la trajectoire évite les décors fixes.
static func _ship_entry(rng: RandomNumberGenerator, def: Dictionary, taken: Array[Vector3]) -> Dictionary:
	var reach: float = float(def["reach"])
	for attempt in 60:
		var a: float = rng.randf() * TAU
		var d: float = rng.randf_range(CLEAR_RADIUS + 150.0, OUTER_RADIUS)
		var base := Vector2(cos(a) * d, sin(a) * d)
		var tangent := Vector2(-sin(a), cos(a)) * (1.0 if rng.randf() < 0.5 else -1.0)
		var dir: Vector2 = tangent.rotated(rng.randf_range(-SHIP_MAX_TILT, SHIP_MAX_TILT))
		if _path_clear(base, dir, reach, taken):
			# Cap -Z local = direction de marche : yaw tel que (-sin yaw, -cos yaw) = dir.
			var yaw: float = atan2(-dir.x, -dir.y)
			var e: Dictionary = _entry(def["name"], Vector3(base.x, 0.0, base.y), yaw, 1.0, "ship", "")
			e["wake"] = def["wake"]
			e["stern"] = def["stern"]
			e["speed"] = def["speed"]
			e["dir"] = Vector3(dir.x, 0.0, dir.y)
			return e
	return {}


## Vrai si le segment [-SHIP_WRAP_RADIUS, +SHIP_WRAP_RADIUS] le long de `dir` reste à
## distance des décors fixes (rayon d'emprise + demi-longueur du navire + marge).
static func _path_clear(base: Vector2, dir: Vector2, reach: float, taken: Array[Vector3]) -> bool:
	# La distance minimale sur la grille historique est au point le plus
	# proche de la projection orthogonale. Conserver le pas et les extrémités.
	const STEP := 40.0
	for t in taken:
		var point := Vector2(t.x, t.z)
		var projection := (point - base).dot(dir) / dir.length_squared()
		var s := clampf(snappedf(projection, STEP), -SHIP_WRAP_RADIUS, SHIP_WRAP_RADIUS)
		if (base + dir * s).distance_to(point) < t.y + reach + 25.0:
			return false
	return true


## Distance minimale entre l'origine et la trajectoire d'un navire.
static func ship_min_distance(e: Dictionary) -> float:
	var p: Vector3 = e["position"]
	var dir: Vector3 = e["dir"]
	return absf(p.x * dir.z - p.z * dir.x)


## Bornes [s_min, s_max] de la trajectoire à l'intérieur du cercle de recyclage.
static func ship_range(e: Dictionary) -> Vector2:
	var p: Vector3 = e["position"]
	var dir: Vector3 = e["dir"]
	var b: float = p.x * dir.x + p.z * dir.z
	var c: float = p.x * p.x + p.z * p.z - SHIP_WRAP_RADIUS * SHIP_WRAP_RADIUS
	var disc: float = sqrt(maxf(b * b - c, 0.0))
	return Vector2(-b - disc, -b + disc)


static func _entry(piece: String, pos: Vector3, yaw: float, scl: float, kind: String, foam: String = "") -> Dictionary:
	return {"name": piece, "foam": foam, "position": pos, "yaw": yaw, "scale": scl, "kind": kind}


## Position libre dans l'anneau [CLEAR_RADIUS + r, OUTER_RADIUS], sans chevaucher les autres.
static func _free_spot(rng: RandomNumberGenerator, r: float, taken: Array[Vector3]) -> Vector2:
	for attempt in 40:
		var a: float = rng.randf() * TAU
		var d: float = rng.randf_range(CLEAR_RADIUS + r, OUTER_RADIUS)
		var p := Vector2(cos(a) * d, sin(a) * d)
		var ok: bool = true
		for t: Vector3 in taken:
			if p.distance_to(Vector2(t.x, t.z)) < r + t.y + 30.0:
				ok = false
				break
		if ok:
			return p
	return Vector2.INF
