extends RefCounted
## Une seule passe hors écran par cliché, dans le monde du vol sans les CanvasLayer.
static func path_for(id: StringName) -> String:
	return "user://%s.png" % id
const SIZE := Vector2i(768, 432)
var _png := PackedByteArray()
var _task := -1
var image: Image
var magnification := 1
var saved := false


# Un seul tampon par mission photo, inactif entre les déclenchements.
static func prepare(owner: Node, camera: ChaseCamera) -> SubViewport:
	var film := owner.get_node_or_null("ReconBuffer") as SubViewport
	if film or DisplayServer.get_name() == "headless":
		return film
	film = SubViewport.new()
	film.name = &"ReconBuffer"
	film.render_target_update_mode = SubViewport.UPDATE_DISABLED
	film.size = SIZE
	film.world_3d = camera.get_world_3d()
	owner.add_child(film)
	var lens := Camera3D.new()
	lens.name = &"Lens"
	lens.far = camera.far
	film.add_child(lens)
	lens.current = true
	return film


func expose(owner: Node, camera: ChaseCamera, pilot: PlayerAircraft, aim: Vector3, zoom: int) -> void:
	magnification = zoom
	if DisplayServer.get_name() == "headless":
		return
	var film := prepare(owner, camera)
	var lens := film.get_node("Lens") as Camera3D
	lens.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(camera.base_fov) / 2.0) / zoom))
	lens.global_position = pilot.global_position + pilot.forward() * 2.5
	lens.look_at(aim, Vector3.UP)
	film.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if not is_instance_valid(film):
		return
	# Le GPU conserve son avance. En compatibilité, utiliser la lecture classique.
	if RenderingServer.get_rendering_device() != null:
		RenderingServer.call_on_render_thread(_request_pixels.bind(film.get_texture().get_rid(), film))
	else:
		_receive(PackedByteArray(), film)


func _request_pixels(texture: RID, film: SubViewport) -> void:
	var device := RenderingServer.get_rendering_device()
	var rid := RenderingServer.texture_get_rd_texture(texture)
	if rid.is_valid():
		var format := device.texture_get_format(rid)
		if format.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
			if device.texture_get_data_async(rid, 0, _on_pixels.bind(film)) == OK:
				return
	_receive.call_deferred(PackedByteArray(), film)


func _on_pixels(data: PackedByteArray, film: SubViewport) -> void:
	_receive.call_deferred(data, film)


func _receive(data: PackedByteArray, film: SubViewport) -> void:
	if not is_instance_valid(film):
		return
	if data.size() == SIZE.x * SIZE.y * 4:
		image = Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, data)
	else:
		image = film.get_texture().get_image()
	if not image or image.is_empty():
		return
	# Compression en vol, sans écriture tant que le retour n’est pas validé.
	_task = WorkerThreadPool.add_task(_encode, false, "Recon PNG")
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		await RenderingServer.frame_post_draw
	_join()


func _encode() -> void:
	_png = image.save_png_to_buffer()


func _join() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func archive(id: StringName) -> void:
	_join()
	if _png.is_empty():
		return
	var file := FileAccess.open(path_for(id), FileAccess.WRITE)
	if file:
		saved = file.store_buffer(_png)
		file.close()
	_png.clear()
	if not saved:
		push_warning("Échec de l’enregistrement du cliché")
