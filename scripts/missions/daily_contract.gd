class_name DailyContract
extends RefCounted
## Contrat du jour : une opération composée à partir de la date locale. Même date, même
## contrat pour tout le monde, sans serveur. Calcul pur et reproductible.

const ID := &"daily"
const NAMES: Array[String] = ["CORMORAN", "BASALTE", "LANTERNE", "MISTRAL", "ORPHÉE", "GRANIT",
	"SEXTANT", "VERTIGE", "CENDRE", "BORÉAL", "MIRADOR", "ÉCUME", "ONYX", "SOLSTICE"]
## Dossiers réutilisés : leurs règles sont déjà équilibrées.
const TEMPLATES: Array[String] = ["prisme", "sillage", "eclipse", "murmure", "ombre"]
const ORDERS: Dictionary = {
	MissionDefinition.Objective.PHOTO: "Rapportez une preuve photographique.",
	MissionDefinition.Objective.STRIKE: "Neutralisez l'émetteur et rentrez.",
	MissionDefinition.Objective.LISTEN: "Interceptez la transmission du navire.",
	MissionDefinition.Objective.TAIL: "Suivez le courrier sans vous montrer.",
}


static func today() -> String:
	return Time.get_date_string_from_system()


static func previous_day(day: String) -> String:
	# Midi : aucun risque de décalage au changement d'heure.
	var noon: int = Time.get_unix_time_from_datetime_string(day + "T12:00:00")
	return Time.get_date_string_from_unix_time(noon - 86400)


static func build(day: String) -> MissionDefinition:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("skydodge-" + day).hash()
	var file: String = TEMPLATES[rng.randi_range(0, TEMPLATES.size() - 1)]
	var m := (load("res://resources/missions/%s.tres" % file) as MissionDefinition).duplicate() as MissionDefinition
	m.id = ID
	m.chapter = 0
	m.title = NAMES[rng.randi_range(0, NAMES.size() - 1)]
	m.display_name = "CONTRAT  /  %s" % m.title
	m.subject = "Contrat du jour"
	m.storm = rng.randf() < 0.3
	m.night = m.objective != MissionDefinition.Objective.TAIL and rng.randf() < 0.35
	m.mood = &"" if m.night or m.storm else [&"", &"dawn", &"dusk"][rng.randi_range(0, 2)]
	if not m.track_carrier:
		m.variant = rng.randi_range(0, 2)
	m.signals = rng.randi_range(6, 9)
	m.pickets = rng.randi_range(1, 2)
	m.sentinels = 0 if m.objective == MissionDefinition.Objective.TAIL else rng.randi_range(1, 3)
	var sky: String = "Orage sur la zone. " if m.storm else ""
	if m.night:
		sky += "Vol de nuit. "
	m.orders = sky + String(ORDERS[m.objective])
	m.radio_intro = PackedStringArray(["Contrat %s. %s" % [m.title.capitalize(), m.orders]])
	m.radio_done = "Bien reçu. Rentrez discrètement."
	return m
