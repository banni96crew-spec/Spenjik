extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const OUTPUT_DIR := "res://.godot/ui_checks/step4"


func after_each() -> void:
	GameStateManager.reset_game()


func test_real_screen_binds_company_and_selects_an_exact_attack_target() -> void:
	GameStateManager.state = _market_state()
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1920, 1080)
	add_child_autofree(viewport)
	var main: Control = load("res://scenes/main/Main.tscn").instantiate()
	viewport.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.set_size(Vector2(viewport.size))
	main.custom_minimum_size = Vector2(viewport.size)
	await _wait_frames(4)
	var screen: GameScreen = main.get_node("GameRoot").game_screen
	assert_true(screen.is_visible_in_tree())
	var market: MarketPanel = screen.market_panel
	market._on_card_selected(GameIds.CARD_FRONT_COMPANY)
	assert_true(market.company_target.is_visible_in_tree())
	assert_eq(market.company_target.item_count, 3)
	assert_ne(market.company_target.get_item_text(1), market.company_target.get_item_text(2))
	market.company_target.select(2)
	market.company_target.item_selected.emit(2)
	assert_false(market.buy_button.disabled)
	await _capture(viewport, "company_target.png")
	var selected: String = market.selected_company_target
	market.buy_button.pressed.emit()
	var state: Dictionary = GameStateManager.get_state_snapshot()
	var firms: Array[Dictionary] = CardInstances.owned(state, HUMAN, GameIds.CARD_FRONT_COMPANY)
	assert_eq(firms.size(), 1)
	if firms.is_empty():
		return
	assert_eq(firms[0]["attached_to"], selected)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_SABOTEUR)
	GameStateManager.state = state
	GameStateManager.state_changed.emit(CampaignMarketView.snapshot(state))
	await _wait_frames(3)
	var action: ActionPanel = screen.action_panel
	_select(action.card_options, GameIds.CARD_SABOTEUR)
	_select(action.target_options, BOT)
	assert_eq(action.engine_options.item_count, 3)
	assert_ne(action.engine_options.get_item_text(1), action.engine_options.get_item_text(2))
	var target_id: String = str(action.engine_options.get_item_metadata(2))
	_select(action.engine_options, target_id)
	assert_false(action.execute_button.disabled)
	assert_eq(action.build_payload()["target_instance_id"], target_id)
	await _capture(viewport, "attack_target.png")
	action.execute_button.pressed.emit()
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, BOT)["engine"]["informers"], 1)
	assert_true(CardInstances.find(state, target_id).is_empty())
	viewport.queue_free()
	await get_tree().process_frame


func _market_state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("instance_ui")
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 2
	TestPlayers.find(state, BOT)["engine"]["informers"] = 2
	TestPlayers.find(state, HUMAN)["nal"] = 30
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "instance_ui", "character_id": "hero", "table_id": FactionIds.ECONOMISTS,
	}, {"faction_id": "", "unlocked_card_ids": [GameIds.CARD_FRONT_COMPANY]})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	CardInstances.migrate(state)
	return state


func _select(options: OptionButton, metadata: String) -> void:
	for index: int in range(1, options.item_count):
		if str(options.get_item_metadata(index)) == metadata:
			options.select(index)
			options.item_selected.emit(index)
			return
	fail_test("Missing target option: %s" % metadata)


func _wait_frames(count: int) -> void:
	for _index: int in range(count):
		await get_tree().process_frame


func _capture(viewport: SubViewport, file_name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait_frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	assert_not_null(image)
	if image == null:
		return
	assert_false(image.is_empty())
	var output: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	assert_eq(DirAccess.make_dir_recursive_absolute(output), OK)
	assert_eq(image.save_png(output.path_join(file_name)), OK)
