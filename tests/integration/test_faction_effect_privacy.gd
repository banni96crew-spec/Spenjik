extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_saved_heist_and_new_selectors_do_not_reveal_a_closed_opponent_kind() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("effect_privacy")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "effect_privacy", "character_id": "hero", "table_id": FactionIds.RAIDERS,
	}, {"faction_id": "", "unlocked_card_ids": [GameIds.CARD_GARAGE_AMBUSH]})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	CardInstances.migrate(state)
	CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_GRAND_HEIST]
	state["active_action_player_id"] = BOT
	var opened: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "card_id": GameIds.CARD_GRAND_HEIST, "targets": [
			{"target_id": HUMAN, "mode": AttackModes.STEAL_NAL},
			{"target_id": GameIds.PLAYER_AI_2, "mode": AttackModes.STEAL_NAL},
		],
	})
	assert_true(opened["ok"], str(opened.get("error")))
	GameStateManager.state = opened["state"]
	var before: Dictionary = GameStateManager.get_state_snapshot()
	var view: Dictionary = GameStateManager.get_view()["view"]
	assert_does_not_have(view, "faction_effects")
	assert_false(var_to_str(view).contains(GameIds.CARD_GRAND_HEIST))
	assert_false(var_to_str(GameStateManager.get_pending_decision()).contains(GameIds.CARD_GRAND_HEIST))
	assert_false(GameStateManager.get_special_market_view(BOT)["ok"])
	assert_false(GameStateManager.get_provocation_view(BOT)["ok"])
	assert_false(GameStateManager.get_ritual_options(BOT)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)
