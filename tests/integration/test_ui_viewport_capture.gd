extends GutTest

## Run without --headless to also capture the rendered frames.
const OUTPUT_DIR := "res://.godot/ui_checks/integration"


func before_each() -> void:
	GameStateManager.reset_game()


func after_each() -> void:
	GameStateManager.reset_game()


func test_income_market_action_viewports() -> void:
	var capture_images: bool = DisplayServer.get_name() != "headless"
	if capture_images:
		assert_eq(
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)),
			OK
		)
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		GameStateManager.reset_game()
		await _check_viewport(viewport_size, capture_images)


func _check_viewport(viewport_size: Vector2i, capture_images: bool) -> void:
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = viewport_size
	add_child_autofree(viewport)
	var main: Control = load("res://scenes/main/Main.tscn").instantiate()
	viewport.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.set_size(Vector2(viewport.size))
	main.custom_minimum_size = Vector2(viewport.size)
	var game_root: GameRoot = main.get_node("GameRoot")
	await _wait_frames(4)
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	await _check_phase(viewport, game_root.game_screen, PhaseIds.INCOME, capture_images)
	assert_true(GameStateManager.advance_phase()["ok"])
	await _check_phase(viewport, game_root.game_screen, PhaseIds.MARKET, capture_images)
	assert_true(
		GameStateManager.end_market_for_player(GameIds.PLAYER_HUMAN)["ok"]
	)
	await _check_phase(viewport, game_root.game_screen, PhaseIds.ACTION, capture_images)
	viewport.queue_free()
	await get_tree().process_frame


func _check_phase(
	viewport: SubViewport,
	screen: GameScreen,
	phase: String,
	capture_images: bool
) -> void:
	await _wait_frames(3)
	assert_eq(GameStateManager.get_current_phase(), phase)
	assert_true(screen.is_visible_in_tree(), phase)
	assert_eq(screen.income_button.is_visible_in_tree(), phase == PhaseIds.INCOME)
	assert_eq(screen.market_panel.is_visible_in_tree(), phase == PhaseIds.MARKET)
	assert_eq(screen.action_panel.is_visible_in_tree(), phase == PhaseIds.ACTION)
	if capture_images:
		var file_name := "%s_%dx%d.png" % [phase, viewport.size.x, viewport.size.y]
		await _save(viewport, file_name)


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _save(viewport: SubViewport, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var texture: ViewportTexture = viewport.get_texture()
	assert_not_null(texture, file_name)
	if texture == null:
		return
	var image: Image = texture.get_image()
	assert_not_null(image, file_name)
	if image == null:
		return
	assert_false(image.is_empty(), file_name)
	assert_eq(image.get_size(), viewport.size, file_name)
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
