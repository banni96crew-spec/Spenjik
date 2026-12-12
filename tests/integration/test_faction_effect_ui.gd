extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const SECOND := GameIds.PLAYER_AI_2


func after_each() -> void:
	GameStateManager.reset_game()


func test_action_panel_declares_both_heist_targets_and_executes_once() -> void:
	var state: Dictionary = _state(FactionIds.RAIDERS, true)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_GRAND_HEIST]
	TestPlayers.find(state, BOT)["nal"] = 20
	TestPlayers.find(state, SECOND)["nal"] = 20
	GameStateManager.state = state
	var panel: ActionPanel = load("res://scenes/ui/panels/ActionPanel.tscn").instantiate()
	add_child_autofree(panel)
	panel.refresh(GameStateManager.get_view()["view"])
	_select(panel.card_options, GameIds.CARD_GRAND_HEIST)
	_select(panel.mode_options, AttackModes.STEAL_NAL)
	_select(panel.target_options, BOT)
	_select(panel.heist_panel.target, SECOND)
	assert_true(panel.heist_panel.visible)
	assert_false(panel.execute_button.disabled, panel.reason_label.text)
	assert_eq(panel.build_payload()["targets"].size(), 2)
	panel.execute_button.pressed.emit()
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, BOT)["nal"], 12)
	assert_eq(TestPlayers.find(state, SECOND)["nal"], 12)
	assert_eq(TestPlayers.find(state, HUMAN)["hand"], [])


func test_action_panel_activates_provocation_with_a_specific_mark() -> void:
	var state: Dictionary = _state(FactionIds.BROTHERS, true)
	var mark: String = CardInstances.add(state, HUMAN, GameIds.CARD_HOME_COURTYARD, 1)
	TestPlayers.find(state, HUMAN)["vp"] = 1
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_UNDER_OUR_PROTECTION)
	GameStateManager.state = state
	var panel: ActionPanel = load("res://scenes/ui/panels/ActionPanel.tscn").instantiate()
	add_child_autofree(panel)
	panel.refresh(GameStateManager.get_view()["view"])
	var controls: ProvocationPanel = panel.provocation_panel
	assert_true(controls.visible)
	_select(controls.source, source)
	_select(controls.first, mark)
	assert_false(controls.activate.disabled)
	controls.activate.pressed.emit()
	assert_eq(ProvocationLogic.effects(GameStateManager.get_state_snapshot())[0]["marks"], [mark])


func test_pending_defense_panel_confirms_a_saved_choice_and_disables_phase_end() -> void:
	var state: Dictionary = _state(FactionIds.RAIDERS, true)
	TestPlayers.find(state, HUMAN)["nal"] = 10
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_THUG]
	var ambush: String = CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	state["active_action_player_id"] = BOT
	var pending: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_THUG,
	})
	assert_true(pending["ok"])
	GameStateManager.state = pending["state"]
	var panel: ActionPanel = load("res://scenes/ui/panels/ActionPanel.tscn").instantiate()
	add_child_autofree(panel)
	panel.refresh(GameStateManager.get_view()["view"])
	assert_true(panel.decision_panel.visible)
	assert_true(panel.get_node("%EndButton").disabled)
	panel.decision_panel.accept.pressed.emit()
	state = GameStateManager.get_state_snapshot()
	assert_true(FactionRuntime.pending(state).is_empty())
	assert_true(CardInstances.find(state, ambush).is_empty())
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 10)


func test_market_panel_pays_a_ritual_from_the_cup_and_wallet() -> void:
	var state: Dictionary = _state(FactionIds.FANATICS)
	var house: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 2)
	var cup: String = CardInstances.add(state, HUMAN, GameIds.CARD_DONATION_CUP)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, cup)["cup_nal"] = 2
	TestPlayers.find(state, HUMAN)["nal"] = 1
	TestPlayers.find(state, HUMAN)["vp"] = 2
	GameStateManager.state = state
	var panel: MarketPanel = load("res://scenes/ui/panels/MarketPanel.tscn").instantiate()
	add_child_autofree(panel)
	panel.refresh(GameStateManager.get_view()["view"])
	assert_true(panel.ritual_panel.visible)
	assert_false(panel.ritual_panel.confirm.disabled)
	panel.ritual_panel.confirm.pressed.emit()
	state = GameStateManager.get_state_snapshot()
	assert_eq(CardInstances.find(state, house)["vp"], 3)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 0)
	assert_eq(FactionRuntime.instance_state(state, cup)["cup_nal"], 0)


func test_market_panel_selects_and_receives_a_free_exchange_pair() -> void:
	var state: Dictionary = _state(FactionIds.ECONOMISTS)
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	var available: Array = personal["slots"] + personal["deck"]
	available.erase(GameIds.CARD_SHADOW_EXCHANGE)
	personal["slots"] = [GameIds.CARD_SHADOW_EXCHANGE, ""]
	personal["deck"] = available
	TestPlayers.find(state, HUMAN)["nal"] = 100
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)
	assert_true(bought["ok"])
	state = bought["state"]
	state["round"] = 2
	state["market"]["round"] = 2
	state["market"]["always_available_card_ids"] = [GameIds.CARD_INFORMANT, GameIds.CARD_STASH]
	state["market"]["all_available_card_ids"] = state["market"]["always_available_card_ids"].duplicate()
	PhaseStateHelper.apply_market_reset(state)
	FactionMarket.refresh(state)
	TestPlayers.find(state, HUMAN)["nal"] = 0
	GameStateManager.state = state
	var panel: MarketPanel = load("res://scenes/ui/panels/MarketPanel.tscn").instantiate()
	add_child_autofree(panel)
	panel.refresh(GameStateManager.get_view()["view"])
	assert_true(panel.special_panel.visible)
	_select(panel.special_panel.first, GameIds.CARD_INFORMANT)
	_select(panel.special_panel.second, GameIds.CARD_STASH)
	assert_false(panel.special_panel.activate.disabled, panel.special_panel.reason.text)
	panel.special_panel.activate.pressed.emit()
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, HUMAN)["engine"]["informers"], 1)
	assert_eq(TestPlayers.find(state, HUMAN)["status_buildings"]["stash"], 1)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 0)


func test_full_game_screen_keeps_pending_defense_visible_and_clickable() -> void:
	var state: Dictionary = _state(FactionIds.RAIDERS, true)
	TestPlayers.find(state, HUMAN)["nal"] = 10
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_THUG]
	CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	state["active_action_player_id"] = BOT
	GameStateManager.state = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_THUG,
	})["state"]
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1920, 1080)
	add_child_autofree(viewport)
	var main: Control = load("res://scenes/main/Main.tscn").instantiate()
	viewport.add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.set_size(Vector2(viewport.size))
	for _frame: int in range(5):
		await get_tree().process_frame
	var screen: GameScreen = main.get_node("GameRoot").game_screen
	var decisions: DecisionPanel = screen.action_panel.decision_panel
	assert_true(decisions.is_visible_in_tree())
	assert_true(viewport.get_visible_rect().encloses(decisions.accept.get_global_rect()))
	assert_true(viewport.get_visible_rect().encloses(decisions.decline.get_global_rect()))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var output: String = ProjectSettings.globalize_path("res://.godot/ui_checks/step5")
		assert_eq(DirAccess.make_dir_recursive_absolute(output), OK)
		assert_eq(viewport.get_texture().get_image().save_png(output.path_join("defense.png")), OK)
	decisions.decline.pressed.emit()
	assert_true(FactionRuntime.pending(GameStateManager.get_state_snapshot()).is_empty())
	assert_eq(TestPlayers.find(GameStateManager.get_state_snapshot(), HUMAN)["nal"], 4)
	viewport.queue_free()
	await get_tree().process_frame


func _state(faction: String, action: bool = false) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("effects_ui") if action else TestGameStateFactory.market_state("effects_ui")
	var unlocked: Array[String] = []
	for id: String in GameIds.CARD_IDS:
		if CardCatalog.get_by_id(id).faction_id == faction:
			unlocked.append(id)
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "effects_ui", "character_id": "hero", "table_id": faction,
	}, {"faction_id": faction, "unlocked_card_ids": unlocked})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	CardInstances.migrate(state)
	return state


func _select(options: OptionButton, metadata: String) -> void:
	for index: int in options.item_count:
		if str(options.get_item_metadata(index)) == metadata:
			options.select(index)
			options.item_selected.emit(index)
			return
	fail_test("Missing option: " + metadata)
