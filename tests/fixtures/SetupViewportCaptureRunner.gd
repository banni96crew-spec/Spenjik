extends Node

const OUTPUT_DIR := "res://tests/fixtures/screenshots"

func _ready() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(OUTPUT_DIR)
	)

	# Capture SetupScreen only (no start_new_game), so we verify borders.
	await _capture_for_size(Vector2i(1280, 720), "setup_1280x720.png")
	await _capture_for_size(Vector2i(1920, 1080), "setup_1920x1080.png")

	get_tree().quit()


func _capture_for_size(size: Vector2i, file_name: String) -> void:
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = size
	add_child(viewport)

	var main: Control = load("res://scenes/main/Main.tscn").instantiate()
	viewport.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	await _wait_frames(4)
	await RenderingServer.frame_post_draw

	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		push_error("viewport texture null for %s" % file_name)
		return

	var image: Image = texture.get_image()
	if image.is_empty():
		push_error("viewport image empty for %s" % file_name)
		return

	var path := ProjectSettings.globalize_path("%s/%s" % [OUTPUT_DIR, file_name])
	var err: Error = image.save_png(path)
	if err != OK:
		push_error("save_png failed %s err=%s" % [file_name, err])
		return

	print("saved ", path)

	# Cleanup viewport node to avoid stacking.
	viewport.queue_free()


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame

