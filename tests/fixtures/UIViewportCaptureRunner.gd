extends Node

const OUTPUT_DIR := "res://tests/fixtures/screenshots"


func _ready() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(OUTPUT_DIR)
	)
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1280, 720)
	add_child(viewport)
	var main: Control = load("res://scenes/main/Main.tscn").instantiate()
	viewport.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _wait_frames(4)
	var config := _valid_config()
	if not GameStateManager.start_new_game(config)["ok"]:
		push_error("start_new_game failed")
		get_tree().quit(1)
		return
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	await _save(viewport, "income_1280x720.png")
	if not GameStateManager.advance_phase()["ok"]:
		push_error("advance_phase failed")
		get_tree().quit(1)
		return
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	await _save(viewport, "market_1280x720.png")
	if not GameStateManager.end_market_for_player(GameIds.PLAYER_HUMAN)["ok"]:
		push_error("end_market failed")
		get_tree().quit(1)
		return
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	await _save(viewport, "action_1280x720.png")
	viewport.size = Vector2i(1920, 1080)
	main.set_size(Vector2(1920, 1080))
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	await _save(viewport, "market_1920x1080.png")
	await _save(viewport, "action_1920x1080.png")
	print("UIViewportCaptureRunner done: ", ProjectSettings.globalize_path(OUTPUT_DIR))
	get_tree().quit()


func _refresh_game(main: Control) -> void:
	var game_root: Node = main.get_node_or_null("GameRoot")
	if game_root != null and game_root.has_method("_refresh_screen"):
		game_root.call("_refresh_screen")


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(viewport: SubViewport, file_name: String) -> void:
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


func _valid_config() -> Dictionary:
	var game_seed := "ui_viewport_capture"
	var preview: Dictionary = GameStateManager.generate_contract_offers({
		"game_seed": game_seed,
		"turf_level": TurfLevelIds.BASE,
		"selected_role_id": RoleIds.MERCHANT,
	})
	return {
		"game_seed": game_seed,
		"turf_level": TurfLevelIds.BASE,
		"selected_role_id": RoleIds.MERCHANT,
		"selected_contract_id": preview["contract_offer_ids"][0],
	}
