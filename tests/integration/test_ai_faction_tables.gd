extends GutTest


func after_each() -> void:
	GameStateManager.reset_game()


func test_four_clubs_and_the_common_table_use_only_each_bots_own_market() -> void:
	var tables: Array = FactionIds.ALL.duplicate()
	tables.append(CampaignMatchContext.COMMON_TABLE)
	for table: String in tables:
		var state: Dictionary = FactionAITestStates.market(FactionIds.RAIDERS if table == CampaignMatchContext.COMMON_TABLE else table)
		if table == CampaignMatchContext.COMMON_TABLE:
			state["campaign_context"] = CampaignMatchContext.build({
				"match_id": "common_ai", "character_id": "hero", "table_id": table,
				"bot_factions": {GameIds.PLAYER_AI_1: FactionIds.RAIDERS, GameIds.PLAYER_AI_2: FactionIds.BROTHERS, GameIds.PLAYER_AI_3: FactionIds.ECONOMISTS},
			}, {"faction_id": "", "unlocked_card_ids": []})
			state["faction_market"] = FactionMarket.create(state["campaign_context"])
			FactionMarket.refresh(state)
		for id: String in GameIds.AI_PLAYER_IDS: TestPlayers.find(state, id)["nal"] = 35
		assert_true(GameStateValidator.validate_game_state(state)["ok"])
		GameStateManager.state = state
		var result: Dictionary = GameStateManager.run_all_ai_market()
		assert_true(result["ok"], table + ": " + str(result.get("error")))
		state = GameStateManager.get_state_snapshot()
		for bot: String in GameIds.AI_PLAYER_IDS:
			var own: String = state["campaign_context"]["participants"][bot]["faction_id"]
			var bought_own: bool = false
			for entry: Dictionary in state["combat_log"]:
				if entry["event_type"] != LogEventTypes.CARD_PURCHASED or entry["actor_id"] != bot: continue
				var faction: String = CardCatalog.get_by_id(entry["card_id"]).faction_id
				assert_has(["", own], faction)
				bought_own = bought_own or faction == own
			assert_true(bought_own, table + ": " + bot)
			assert_true(TestPlayers.find(state, bot)["ready_for_action"])
			assert_gte(TestPlayers.find(state, bot)["nal"], AIProfileCatalog.get_by_id(AIBotController.get_ai_boss_state(state, bot)["profile_id"]).minimum_reserve_nal)
