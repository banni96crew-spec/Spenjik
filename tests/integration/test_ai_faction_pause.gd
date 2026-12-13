extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_faction_heist_resumes_a_saved_second_leg_for_acceptance_and_refusal() -> void:
	for accept: bool in [true, false]:
		var state: Dictionary = FactionAITestStates.action(FactionIds.RAIDERS, [GameIds.CARD_GRAND_HEIST])
		state["campaign_context"] = CampaignMatchContext.build({
			"match_id": "faction_pause", "character_id": "hero", "table_id": FactionIds.RAIDERS,
		}, {"faction_id": "", "unlocked_card_ids": [GameIds.CARD_GARAGE_AMBUSH]})
		state["faction_market"] = FactionMarket.create(state["campaign_context"])
		FactionMarket.refresh(state)
		for player: Dictionary in state["players"]: player["nal"] = 20
		TestPlayers.find(state, BOT)["nal"] = 0
		var ambush: String = FactionAITestStates.give(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
		FactionAITestStates.give(state, BOT, GameIds.CARD_STOLEN_GOODS_FENCE)
		FactionAITestStates.passing_roll(state)
		GameStateManager.state = state
		var started: Dictionary = GameStateManager.run_action_for_ai(BOT)
		assert_true(started["ok"], str(started.get("error")))
		state = GameStateManager.get_state_snapshot()
		assert_eq(FactionRuntime.pending(state)["sequence"]["index"], 1)
		assert_true(FactionRuntime.pending(state)["sequence"]["consumed"])
		assert_eq(state["random"]["step"], 1)
		assert_eq(TestPlayers.find(state, BOT)["hand"], [])
		var waiting: Dictionary = state.duplicate(true)
		assert_false(GameStateManager.advance_phase()["ok"])
		assert_false(GameStateManager.end_action_for_player(BOT)["ok"])
		assert_false(GameStateManager.resolve_pending_decision(HUMAN, "card_999999")["ok"])
		assert_eq(GameStateManager.get_state_snapshot(), waiting)
		var answered: Dictionary = GameStateManager.resolve_pending_decision(HUMAN, ambush if accept else "")
		assert_true(answered["ok"], str(answered.get("error")))
		state = GameStateManager.get_state_snapshot()
		assert_true(FactionRuntime.pending(state).is_empty())
		assert_eq(state["random"]["step"], 1)
		assert_eq(TestPlayers.find(state, HUMAN)["nal"], 18 if accept else 12)
		assert_eq(TestPlayers.find(state, BOT)["nal"], 12 if accept else 18)
		var consumed: int = 0
		for entry: Dictionary in state["combat_log"]:
			if entry["event_type"] in [LogEventTypes.ATTACK_EXECUTED, LogEventTypes.ATTACK_BLOCKED] and entry["actor_id"] == BOT:
				consumed += entry["details"]["cards_consumed"].count(GameIds.CARD_GRAND_HEIST)
		assert_eq(consumed, 1)
		assert_true(GameStateValidator.validate_game_state(state)["ok"])
