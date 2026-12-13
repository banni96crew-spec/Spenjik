extends GutTest


func before_each() -> void:
	GameStateManager.reset_game()


func after_each() -> void:
	GameStateManager.reset_game()


func test_setup_layout_fits_supported_viewports() -> void:
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		var setup: SetupScreen = _host_scene(
			"res://scenes/ui/screens/SetupScreen.tscn", viewport_size
		)
		if setup == null:
			continue
		assert_eq(setup.size, viewport_size)
		assert_true(setup.start_button.is_visible_in_tree())
		setup.get_parent().queue_free()


func test_game_layout_exposes_tabletop_zones_at_supported_viewports() -> void:
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		var screen: GameScreen = _host_scene(
			"res://scenes/ui/screens/GameScreen.tscn", viewport_size
		)
		screen.refresh()
		assert_eq(screen.size, viewport_size)
		assert_not_null(screen.get_node("%PhaseHeader"))
		assert_not_null(screen.get_node("%TableWorkspace"))
		assert_not_null(screen.get_node("%LeftOpponentZone"))
		assert_not_null(screen.get_node("%TopOpponentZone"))
		assert_not_null(screen.get_node("%RightOpponentZone"))
		assert_not_null(screen.get_node("%CenterColumn"))
		assert_not_null(screen.get_node("%CenterTable"))
		assert_not_null(screen.get_node("%CentralPhaseArea"))
		assert_not_null(screen.get_node("%HumanZone"))
		assert_not_null(screen.get_node("%SideInfoColumn"))
		assert_null(screen.get_node_or_null("%AIZones"))
		assert_ne(screen.get_node("%RightOpponentZone"), screen.get_node("%SideInfoColumn"))
		assert_ne(screen.get_node("%RightOpponentZone").get_parent(), screen.get_node("%SideInfoColumn"))
		assert_true(screen.income_button.is_visible_in_tree())
		assert_true(screen.round_label.is_visible_in_tree())
		assert_true(screen.phase_label.is_visible_in_tree())
		assert_true(screen.active_label.is_visible_in_tree())
		var human_board: PlayerBoard = screen.get_node("%HumanBoard")
		assert_true(human_board.is_visible_in_tree())
		assert_true(human_board.resources.is_visible_in_tree())
		assert_ai_boards_are_seated(screen)
		screen.get_parent().queue_free()


func test_game_layout_width_budget_at_design_viewport() -> void:
	var expected_center: float = UITabletopLayoutTokens.expected_center_column_width(
		UITabletopLayoutTokens.DESIGN_VIEWPORT.x
	)
	assert_gte(
		expected_center,
		float(UITabletopLayoutTokens.MIN_CENTER_WIDTH_FOR_SIX_MARKET_CARDS),
		"Center column budget too narrow for six market cards"
	)
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	var screen: GameScreen = _host_scene(
		"res://scenes/ui/screens/GameScreen.tscn",
		UITabletopLayoutTokens.DESIGN_VIEWPORT
	)
	screen.refresh()
	var left: Control = screen.get_node("%LeftOpponentZone")
	var right: Control = screen.get_node("%RightOpponentZone")
	var side: Control = screen.get_node("%SideInfoColumn")
	assert_eq(int(left.custom_minimum_size.x), UITabletopLayoutTokens.OPPONENT_ZONE_WIDTH)
	assert_eq(int(right.custom_minimum_size.x), UITabletopLayoutTokens.OPPONENT_ZONE_WIDTH)
	assert_lte(int(side.custom_minimum_size.x), 280)
	assert_lte(int(left.custom_minimum_size.x), 260)
	assert_lte(int(right.custom_minimum_size.x), 260)
	assert_eq(int(left.custom_minimum_size.x), 256)
	assert_eq(int(right.custom_minimum_size.x), 256)
	assert_gte(int(left.custom_minimum_size.x), int(CardVisualTokens.MARKET_CARD_SIZE.y))
	assert_gte(int(right.custom_minimum_size.x), int(CardVisualTokens.MARKET_CARD_SIZE.y))
	assert_gte(
		screen.size.x,
		UITabletopLayoutTokens.DESIGN_VIEWPORT.x * 0.95,
		"Tabletop root should use most design viewport width"
	)
	screen.get_parent().queue_free()


func test_human_zone_uses_space_released_by_removed_label() -> void:
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	var screen: GameScreen = _host_scene(
		"res://scenes/ui/screens/GameScreen.tscn",
		UITabletopLayoutTokens.DESIGN_VIEWPORT
	)
	var human_zone_layout: HBoxContainer = screen.get_node(
		"TabletopMargin/TabletopLayout/TableWorkspace/CenterColumn/"
			+ "HumanZone/HumanZoneLayout"
	)
	var human_board: PlayerBoard = screen.get_node("%HumanBoard")
	assert_null(human_zone_layout.get_node_or_null("ZoneLabel"))
	assert_eq(human_board.get_parent(), human_zone_layout)
	assert_eq(human_zone_layout.get_child_count(), 1)
	assert_eq(human_board.size_flags_horizontal, Control.SIZE_EXPAND_FILL)
	screen.get_parent().queue_free()


func test_case_file_defaults_hidden_and_center_expands() -> void:
	assert_true(GameStateManager.start_new_game(_valid_config())["ok"])
	var screen: GameScreen = _host_scene(
		"res://scenes/ui/screens/GameScreen.tscn",
		UITabletopLayoutTokens.DESIGN_VIEWPORT
	)
	screen.refresh()
	await _settle_layout()
	var center_column: Control = screen.get_node("%CenterColumn")
	var hidden_width: float = center_column.size.x
	assert_not_null(screen.case_file_toggle_button)
	assert_false(screen.is_case_file_visible())
	assert_false(screen.side_info_column.visible)
	assert_eq(screen.case_file_toggle_button.text, "CASE >")

	screen.set_case_file_visible(true)
	await _settle_layout()
	var open_width: float = center_column.size.x
	assert_true(screen.is_case_file_visible())
	assert_true(screen.side_info_column.visible)
	assert_eq(screen.case_file_toggle_button.text, "CASE <")
	assert_gt(hidden_width, open_width)

	screen.set_case_file_visible(false)
	await _settle_layout()
	assert_false(screen.side_info_column.visible)
	assert_gt(center_column.size.x, open_width)
	screen.get_parent().queue_free()


func test_core_phase_buttons_have_stable_reachable_paths() -> void:
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080)]:
		var screen: Node = _host_scene(
			"res://scenes/ui/screens/GameScreen.tscn", viewport_size
		)
		if screen == null:
			continue
		for button_name: String in [
			"IncomeButton", "BuyButton", "RebuildButton", "ExecuteButton",
			"DiscardButton", "OptionA", "OptionB", "ClaimButton", "SelectButton",
		]:
			assert_not_null(
				screen.find_child(button_name, true, false),
				"Missing core button at %s: %s" % [str(viewport_size), button_name]
			)
		assert_gte(
			screen.find_children("EndButton", "Button", true, false).size(),
			2,
			"Market and Action end buttons must remain reachable"
		)
		screen.get_parent().queue_free()


func assert_ai_boards_are_seated(screen: GameScreen) -> void:
	var ai_1: Node = screen.get_node("%AiBoard1")
	var ai_2: Node = screen.get_node("%AiBoard2")
	var ai_3: Node = screen.get_node("%AiBoard3")
	assert_eq(ai_1.get_parent(), screen.get_node("%LeftOpponentZone"))
	assert_eq(ai_2.get_parent(), screen.get_node("%TopOpponentZone"))
	assert_eq(ai_3.get_parent(), screen.get_node("%RightOpponentZone"))
	assert_ne(ai_1.get_parent(), ai_2.get_parent())
	assert_ne(ai_2.get_parent(), ai_3.get_parent())


func _host_scene(path: String, viewport_size: Vector2) -> Variant:
	var packed: PackedScene = load(path)
	assert_not_null(packed, path)
	if packed == null:
		return null
	var host := Control.new()
	host.size = viewport_size
	host.theme = load("res://themes/main_theme.tres")
	add_child_autofree(host)
	var instance: Control = packed.instantiate()
	host.add_child(instance)
	instance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return instance


func _settle_layout() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _valid_config() -> Dictionary:
	var seed_value := "ui_layout"
	var preview: Dictionary = GameStateManager.generate_contract_offers({
		"game_seed": seed_value,
		"turf_level": TurfLevelIds.BASE,
		"selected_role_id": RoleIds.MERCHANT,
	})
	return {
		"game_seed": seed_value,
		"turf_level": TurfLevelIds.BASE,
		"selected_role_id": RoleIds.MERCHANT,
		"selected_contract_id": preview["contract_offer_ids"][0],
	}
