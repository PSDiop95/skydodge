extends Control
## Les preuves sont relues depuis les PNG locaux et la progression depuis les missions.
signal launch(id: StringName)
const Film := preload("res://scripts/missions/recon_photo.gd")
const INK := Color("#071424")
const PANEL := Color("#102843")
const BLUE := Color("#9abbd1")
const GOLD := Color("#ffbd55")
const MINT := Color("#63f3d2")
var service: ProgressionService
## Chapitres de la campagne, dans l’ordre.
var chapters: Array[MissionDefinition] = []
var page := Control.new()
var chart: Control
var photo_view: TextureRect
var selection := 0
var gallery := false
var reading := false
var elapsed := 0.0
var dots: Array[Vector2] = []
var destination := Vector2.ZERO
var dispatch: Label
var start: Button


func setup(data: ProgressionService, photos: bool) -> void:
	service = data
	chapters = service.mission_catalog.campaign()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	page.set_anchors_preset(PRESET_CENTER)
	page.size = Vector2(1920, 1080)
	page.position = (size - page.size) * 0.5
	resized.connect(func(): page.position = (size - page.size) * 0.5)
	open_tab(photos)


func unlocked(index: int) -> bool:
	for i in index:
		if not service.is_mission_completed(chapters[i].id):
			return false
	return true


func open_tab(photos: bool) -> void:
	gallery = photos
	var index := 0
	if gallery:
		for i in range(chapters.size() - 1, -1, -1):
			if _is_photo(i) and FileAccess.file_exists(Film.path_for(chapters[i].id)):
				index = i
				break
	else:
		while index < chapters.size() - 1 and service.is_mission_completed(chapters[index].id):
			index += 1
	select(index)


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	page.add_child(node)
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


func _label(value: String, x: float, y: float, w: float, h: float, font: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", UiKit.font("strong" if font >= 32 else "body"))
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(label, x, y, w, h)
	return label


func _button(value: String, x: int, y: int, w: int, h: int, active: bool, callback: Callable) -> Button:
	var b := Button.new()
	b.text = value
	UiKit.dress(b, "primary" if active else "secondary", 30)
	b.pressed.connect(callback)
	_place(b, x, y, w, h)
	return b


func select(index: int, report := false) -> void:
	if not gallery and not unlocked(index):
		return
	for child in page.get_children():
		page.remove_child(child)
		child.queue_free()
	selection = index
	reading = report and service.is_mission_completed(chapters[index].id)
	elapsed = 0
	photo_view = null
	chart = null
	dispatch = null
	start = null
	_button("‹   HANGAR", 64, 46, 254, 84, false, queue_free)
	_button("CAMPAGNE", 1210, 46, 306, 84, not gallery, open_tab.bind(false))
	_button("GALERIE", 1534, 46, 310, 84, gallery, open_tab.bind(true))
	_label("OPÉRATION   /   MÉRIDIEN", 360, 57, 800, 75, 42, Color.WHITE)
	var done := 0
	for m in chapters:
		if service.is_mission_completed(m.id):
			done += 1
	_label("ARCHIVES PHOTO" if gallery else "DOSSIERS   •   %d / %d" % [done, chapters.size()], 65, 196, 490, 60, 32, MINT)
	var row := 0
	for i in chapters.size():
		var mission := chapters[i]
		if gallery and mission.objective != MissionDefinition.Objective.PHOTO:
			continue
		var locked := not gallery and not unlocked(i)
		var tag := "CLASSÉ" if service.is_mission_completed(chapters[i].id) else "OUVERT"
		if gallery:
			tag = "PNG" if FileAccess.file_exists(Film.path_for(chapters[i].id)) else "VIDE"
		elif locked:
			tag = "SCELLÉ"
		var b := _button("  %02d   %s" % [i+1, chapters[i].title.to_upper()] + ("   ·   " + tag if gallery or locked else ""), 64, 262+row*84, 515, 74, i==index, select.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not gallery and not locked:
			_medals(b, i)
		b.disabled = locked
		if locked:
			b.modulate = Color("#8495ae")
		row += 1
	_label("CONFIDENTIEL   /   SECTION AIR", 65, 968, 530, 50, 26, BLUE)
	_label("%02d   /   %s" % [index+1, chapters[index].subject], 650, 177, 1200, 85, 54, Color.WHITE)
	if gallery:
		_gallery(index)
	elif reading:
		_report(index)
	else:
		_brief(index)
	set_process(not gallery and not reading)


func _is_photo(index: int) -> bool:
	return chapters[index].objective == MissionDefinition.Objective.PHOTO


## Trois médailles à droite du bouton d’un chapitre.
func _medals(b: Button, index: int) -> void:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.position = Vector2(400, 37)
	var won := service.medals(chapters[index].id) | int(service.is_mission_completed(chapters[index].id))
	row.draw.connect(func():
		for i in 3:
			UiKit.draw_medal(row, Vector2(i * 38, 0), 15, won & (1 << i) != 0, GOLD if index != selection else INK.lightened(0.15)))


func _report(index: int) -> void:
	var m := chapters[index]
	_label("RAPPORT DE VOL    /    ACCÈS RESTREINT", 650, 320, 1170, 70, 34, GOLD)
	_label(chapters[index].report, 650, 400, 1130, 210, 43, Color.WHITE)
	_label("RENSEIGNEMENT VALIDÉ    •    EXTRACTION CONFIRMÉE", 650, 630, 1170, 68, 28, MINT)
	if m.objective == MissionDefinition.Objective.PHOTO and FileAccess.file_exists(Film.path_for(m.id)):
		_button("VOIR LE CLICHÉ", 650, 740, 510, 98, false, _evidence.bind(index))
	_button("BRIEFING", 650, 897, 390, 100, false, select.bind(index))
	if index + 1 < chapters.size():
		_button("DOSSIER SUIVANT", 1280, 897, 555, 100, true, select.bind(index + 1))
	else:
		_label("FIN DE L’OPÉRATION", 1180, 897, 650, 100, 38, GOLD)


func _evidence(index: int) -> void:
	gallery = true
	select(index)


func _gallery(index: int) -> void:
	var path := Film.path_for(chapters[index].id)
	var img := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if img == null or img.is_empty():
		_label("Aucun cliché lisible. Terminez la mission avec une photo pour l’archiver ici.", 660, 470, 1060, 200, 36, BLUE)
		return
	photo_view = TextureRect.new()
	photo_view.texture = ImageTexture.create_from_image(img)
	photo_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_place(photo_view, 650, 286, 1184, 666)
	var mode := "INFRAROUGE" if chapters[index].night else "OPTIQUE"
	_label("%s    /    %d × %d    /    DERNIER CLICHÉ RAPPORTÉ" % [mode, img.get_width(), img.get_height()], 655, 970, 1200, 58, 26, MINT)


func _brief(index: int) -> void:
	var m := chapters[index]
	dots.clear()
	for e in OceanLayout.build(OceanLayout.variant_for(m)):
		var pos: Vector3 = e.position
		var point := Vector2(pos.x, pos.z)
		if e.kind in ["main_island", "island", "platform"]:
			dots.append(point)
		if m.track_carrier and e.name == "ship_carrier":
			destination = point
		elif not m.track_carrier and e.kind == "main_island":
			destination = point - point.normalized()*158
	var background := Control.new()
	_place(background, 650, 280, 1184, 395)
	background.draw.connect(_map_background.bind(background))
	chart = Control.new()
	_place(chart, 650, 280, 1184, 395)
	chart.draw.connect(_map)
	if m.objective == MissionDefinition.Objective.TAIL:
		destination = Vector2(Courier.RADIUS, 0)
	var done := service.is_mission_completed(chapters[index].id)
	dispatch = _label(chapters[index].orders, 650, 690, 1175, 135, 29, Color.WHITE)
	dispatch.visible_ratio = 0
	var won := service.medals(m.id) | int(done)
	for i in 3:
		var medal := 1 << i
		var badge := Control.new()
		_place(badge, 672 + i * 392, 842, 40, 40)
		badge.draw.connect(UiKit.draw_medal.bind(badge, Vector2(4, 22), 21.0, won & medal != 0))
		_label("%s\n%s" % [m.medal_label(medal), m.medal_hint(medal)], 712 + i * 392, 830, 340, 70, 22, BLUE)
	if done:
		_button("RAPPORT CONFIDENTIEL", 650, 922, 600, 100, false, select.bind(index, true))
	else:
		_label("Délai : %d secondes" % int(m.time_limit), 650, 950, 600, 50, 28, BLUE)
	start = _button("REJOUER" if done else "DÉCOLLER", 1395, 922, 438, 100, true, _launch)


func _launch() -> void:
	if not gallery and not reading and unlocked(selection):
		start.disabled = true
		launch.emit(chapters[selection].id)


func _process(delta: float) -> void:
	elapsed += delta
	if dispatch.visible_ratio < 1.0:
		dispatch.visible_ratio = minf(1, elapsed / 1.6)
	chart.queue_redraw()
	if elapsed >= 3.5:
		set_process(false)


func _map_background(background: Control) -> void:
	var center := Vector2(592, 197)
	background.draw_rect(Rect2(Vector2.ZERO, background.size), PANEL)
	for x in range(0,1184,49):
		background.draw_line(Vector2(x,0),Vector2(x,395),Color("#1c4058"),1)
	for y in range(0,395,49):
		background.draw_line(Vector2(0,y),Vector2(1184,y),Color("#1c4058"),1)
	for point in dots:
		background.draw_circle(center + point*0.125, 12, Color("#356680"))
	for radius in [50,100,150]:
		background.draw_arc(center,radius,0,TAU,64,Color("#407183"),2,true)
	var m := chapters[selection]
	background.draw_string(ThemeDB.fallback_font,Vector2(32,55),("ORAGE  /  IR" if m.storm else "NUIT  /  IR") if m.night else "OPTIQUE",0,-1,27,MINT)
	background.draw_string(ThemeDB.fallback_font,Vector2(32,355),"ZONE OCÉAN",0,-1,26,BLUE)
	background.draw_string(ThemeDB.fallback_font,Vector2(910,55),"NAVIRE" if m.track_carrier else ("COURRIER" if m.objective == MissionDefinition.Objective.TAIL else "RADAR"),0,-1,27,GOLD)
	background.draw_string(ThemeDB.fallback_font,Vector2(910,355),"%d m" % roundi(destination.length()),0,-1,30,Color.WHITE)


func _map() -> void:
	var center := Vector2(592, 197)
	var finish := center + destination * 0.125
	var t := clampf(elapsed/3.5,0,1)
	var cursor := center.lerp(finish, minf(1,t*1.7))
	if t > 0.6:
		var returning := finish.lerp(center, (t-0.6)/0.4)
		chart.draw_dashed_line(finish + Vector2(0,8), returning + Vector2(0,8), GOLD, 3, 10)
		chart.draw_circle(returning + Vector2(0,8), 6, GOLD)
	chart.draw_line(center,cursor,MINT,5,true)
	chart.draw_circle(center,9,MINT)
	chart.draw_circle(cursor,7,Color.WHITE)
	chart.draw_arc(finish,20+6*sin(t*TAU*3),0,TAU,36,GOLD,4,true)
	chart.draw_line(center,center+Vector2.RIGHT.rotated(t*TAU)*165,Color(0.4,1,0.85,0.4),3)
