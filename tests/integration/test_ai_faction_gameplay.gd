extends GutTest

const BOT := GameIds.PLAYER_AI_1
const HUMAN := GameIds.PLAYER_HUMAN


func after_each() -> void:
	GameStateManager.reset_game()


func test_raider_uses_its_real_turn_and_actual_loot_rewards() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.RAIDERS, [GameIds.CARD_RAIDER])
	for player: Dictionary in state["players"]: player["nal"] = 0
	TestPlayers.find(state, HUMAN)["nal"] = 3
	FactionAITestStates.give(state, BOT, GameIds.CARD_STOLEN_GOODS_FENCE)
	FactionAITestStates.passing_roll(state)
	GameStateManager.state = state
	assert_true(GameStateManager.run_action_for_ai(BOT)["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, BOT)["nal"], 7)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 0)
	assert_eq(TestPlayers.find(state, BOT)["hand"], [])
	assert_eq(state["random"]["step"], 1)
	assert_does_not_have(GameStateManager.get_view()["view"]["card_definitions"], GameIds.CARD_RAIDER)


func test_brother_provokes_then_defends_its_exact_home_through_shared_combat() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.BROTHERS)
	var home: String = FactionAITestStates.give(state, BOT, GameIds.CARD_HOME_COURTYARD)
	FactionAITestStates.give(state, BOT, GameIds.CARD_LOOKOUT)
	FactionAITestStates.give(state, BOT, GameIds.CARD_UNDER_OUR_PROTECTION)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_BRUISER]
	TestPlayers.find(state, BOT)["nal"] = 0
	GameStateManager.state = state
	var turn: Dictionary = GameStateManager.run_action_for_ai(BOT)
	assert_true(turn["ok"], str(turn.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_eq(ProvocationLogic.effects(state).size(), 1)
	assert_eq(ProvocationLogic.effects(state)[0]["opponents"], [HUMAN])
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, HUMAN)["action_done"] = false
	GameStateManager.state = state
	var targets: Array = GameStateManager.get_valid_instance_targets({
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_BRUISER, "mode": AttackModes.DESTROY_STASH,
	})["targets"]
	assert_eq(targets.size(), 1)
	var attacked: Dictionary = GameStateManager.execute_attack({
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_BRUISER,
		"mode": AttackModes.DESTROY_STASH, "target_instance_id": targets[0]["instance_id"],
	})
	assert_true(attacked["ok"], str(attacked.get("error")))
	assert_true(attacked["blocked"])
	state = GameStateManager.get_state_snapshot()
	assert_false(CardInstances.find(state, home).is_empty())
	assert_true(CardInstances.owned(state, BOT, GameIds.CARD_LOOKOUT).is_empty())
	assert_eq(TestPlayers.find(state, BOT)["vp"], 2)
	assert_true(ProvocationLogic.effects(state).is_empty())


func test_economist_remembers_a_destroyed_engine_and_buys_it_next_market() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.ECONOMISTS)
	var engine: String = FactionAITestStates.give(state, BOT, GameIds.CARD_INFORMANT)
	FactionAITestStates.give(state, BOT, GameIds.CARD_SHELL_HOLDING)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_SABOTEUR]
	TestPlayers.find(state, HUMAN)["action_done"] = false
	state["active_action_player_id"] = HUMAN
	GameStateManager.state = state
	assert_true(GameStateManager.execute_attack({
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_SABOTEUR, "target_instance_id": engine,
	})["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(state["faction_effects"]["players"][BOT]["holding"]["card_id"], GameIds.CARD_INFORMANT)
	_next_market(state)
	state["market"]["always_available_card_ids"] = [GameIds.CARD_INFORMANT]
	state["market"]["all_available_card_ids"] = [GameIds.CARD_INFORMANT]
	TestPlayers.find(state, BOT)["nal"] = 4
	GameStateManager.state = state
	var bought: Dictionary = GameStateManager.run_market_for_ai(BOT)
	assert_true(bought["ok"], str(bought.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, BOT)["engine"]["informers"], 1)
	assert_eq(TestPlayers.find(state, BOT)["nal"], 3)
	assert_true(state["faction_effects"]["players"][BOT]["holding"].is_empty())
	assert_eq(bought["purchases"][0]["price"], 1)


func test_economist_activates_a_real_purchased_exchange_for_a_free_legal_pair() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.ECONOMISTS)
	FactionAITestStates.offer(state, BOT, GameIds.CARD_SHADOW_EXCHANGE)
	TestPlayers.find(state, BOT)["nal"] = 30
	var bought: Dictionary = MarketLogic.buy_card(state, BOT, GameIds.CARD_SHADOW_EXCHANGE)
	assert_true(bought["ok"], str(bought.get("error")))
	state = bought["state"]
	_next_market(state)
	state["market"]["always_available_card_ids"] = [GameIds.CARD_STASH, GameIds.CARD_WORKSHOP]
	state["market"]["all_available_card_ids"] = state["market"]["always_available_card_ids"].duplicate()
	TestPlayers.find(state, BOT)["nal"] = 3
	GameStateManager.state = state
	var turn: Dictionary = GameStateManager.run_market_for_ai(BOT)
	assert_true(turn["ok"], str(turn.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_true(CardInstances.owned(state, BOT, GameIds.CARD_SHADOW_EXCHANGE).is_empty())
	assert_eq(turn["purchases"].size(), 2)
	for entry: Dictionary in state["combat_log"]:
		if entry["event_type"] == LogEventTypes.CARD_PURCHASED and entry["round"] == 2 and entry["actor_id"] == BOT:
			assert_eq(entry["details"]["final_price"], 0)
	assert_eq(TestPlayers.find(state, BOT)["nal"], 3)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func test_fanatic_pays_for_a_specific_ritual_and_refuses_if_unaffordable() -> void:
	for affordable: bool in [true, false]:
		var state: Dictionary = FactionAITestStates.market(FactionIds.FANATICS)
		var portrait: String = FactionAITestStates.give(state, BOT, GameIds.CARD_LEADER_PORTRAIT)
		var cup: String = FactionAITestStates.give(state, BOT, GameIds.CARD_DONATION_CUP)
		FactionRuntime.ensure(state)
		FactionRuntime.instance_state(state, cup)["cup_nal"] = 2 if affordable else 0
		TestPlayers.find(state, BOT)["nal"] = 0
		GameStateManager.state = state
		assert_true(GameStateManager.run_market_for_ai(BOT)["ok"])
		state = GameStateManager.get_state_snapshot()
		assert_eq(FactionRuntime.instance_state(state, portrait)["consecrated"], affordable)
		assert_eq(CardInstances.find(state, portrait)["vp"], 1 if affordable else 0)
		assert_eq(FactionRuntime.instance_state(state, cup)["cup_nal"], 0)


func test_fanatic_takes_an_immediate_ritual_after_its_accuser_attack() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.FANATICS, [GameIds.CARD_ACCUSER])
	var portrait: String = FactionAITestStates.give(state, BOT, GameIds.CARD_LEADER_PORTRAIT)
	TestPlayers.find(state, BOT)["nal"] = 0
	TestPlayers.find(state, HUMAN)["vp"] = 1
	TestPlayers.find(state, HUMAN)["nal"] = 2
	FactionAITestStates.passing_roll(state)
	GameStateManager.state = state
	var attacked: Dictionary = GameStateManager.run_action_for_ai(BOT)
	assert_true(attacked["ok"], str(attacked.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_eq(CardInstances.find(state, portrait)["vp"], 1)
	assert_eq(TestPlayers.find(state, BOT)["nal"], 0)
	assert_eq(state["faction_effects"]["players"][BOT]["action_ritual_round"], 1)
	assert_true(FactionRuntime.pending(state).is_empty())


func _next_market(state: Dictionary) -> void:
	state["current_phase"] = PhaseIds.MARKET
	state["round"] += 1
	state["market"]["round"] = state["round"]
	state["action_order"] = []
	state["active_action_player_id"] = ""
	PhaseStateHelper.apply_market_reset(state)
	FactionMarket.refresh(state)
