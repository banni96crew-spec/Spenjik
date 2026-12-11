extends GutTest

## Captures Income/Market/Action UI into tests/fixtures/screenshots/.
## Requires a rendering display: ViewportTexture.get_image() is null in --headless.
## Manual capture: godot --path . res://tests/fixtures/UIViewportCaptureRunner.tscn
const OUTPUT_DIR := "res://tests/fixtures/screenshots"


func before_each() -> void:
	GameStateManager.reset_game()


func after_each() -> void:
	GameStateManager.reset_game()


func test_capture_income_market_action_screenshots() -> void:
	if DisplayServer.get_name() == "headless":
		pending(
			"ViewportTexture.get_image() is null in --headless; "
				+ "run UIViewportCaptureRunner.tscn with display"
		)
		return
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
	main.set_size(Vector2(viewport.size))
	main.custom_minimum_size = Vector2(viewport.size)
	await _wait_frames(4)
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	_save(viewport, "income_1280x720.png")
	assert_true(GameStateManager.advance_phase()["ok"])
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	_save(viewport, "market_1280x720.png")
	assert_true(
		GameStateManager.end_market_for_player(GameIds.PLAYER_HUMAN)["ok"]
	)
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	_save(viewport, "action_1280x720.png")
	viewport.size = Vector2i(1920, 1080)
	main.set_size(Vector2(1920, 1080))
	await _wait_frames(3)
	_refresh_game(main)
	await _wait_frames(2)
	_save(viewport, "market_1920x1080.png")
	_save(viewport, "action_1920x1080.png")
	assert_true(FileAccess.file_exists("%s/market_1280x720.png" % OUTPUT_DIR))
	viewport.queue_free()


func _refresh_game(main: Control) -> void:
	var game_root: Node = main.get_node_or_null("GameRoot")
	if game_root != null and game_root.has_method("_refresh_screen"):
		game_root.call("_refresh_screen")


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(viewport: SubViewport, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var texture: ViewportTexture = viewport.get_texture()
	assert_not_null(texture, file_name)
	var image: Image = texture.get_image()
	assert_not_null(image, file_name)
	assert_false(image.is_empty(), file_name)
	var path := ProjectSettings.globalize_path("%s/%s" % [OUTPUT_DIR, file_name])
	assert_eq(image.save_png(path), OK, path)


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
