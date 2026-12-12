extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_bot_buys_front_company_through_its_market_turn() -> void:
	var state: Dictionary = _market()
	var bot: Dictionary = TestPlayers.find(state, BOT)
	bot["engine"]["informers"] = 2
	bot["nal"] = 6
	CardInstances.migrate(state)
	state["ai_bosses"][0]["profile_id"] = AIProfileIds.PARANOID
	var personal: Dictionary = FactionMarket.owner(state, BOT)
	var cards: Array = personal["deck"] + personal["discard"] + personal["slots"]
	personal["slots"] = [GameIds.CARD_FRONT_COMPANY, GameIds.CARD_SHADOW_EXCHANGE]
	personal["discard"] = []
	personal["deck"] = cards.filter(func(id: String) -> bool:
		return not personal["slots"].has(id) and not id.is_empty()
	)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])
	var result: Dictionary = AIBotController.run_market_for_ai(state, BOT)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(result["purchases"].size(), 1)
	var firms: Array[Dictionary] = CardInstances.owned(result["state"], BOT, GameIds.CARD_FRONT_COMPANY)
	assert_eq(firms.size(), 1)
	if not firms.is_empty():
		assert_eq(firms[0]["attached_to"], CardInstances.owned(result["state"], BOT, GameIds.CARD_INFORMANT)[0]["instance_id"])
	assert_eq(TestPlayers.find(result["state"], BOT)["nal"], 4)
	assert_true(TestPlayers.find(result["state"], BOT)["ready_for_action"])


func test_normal_ai_action_uses_exact_target_without_extra_random_steps() -> void:
	var state: Dictionary = _market()
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 2
	CardInstances.migrate(state)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = BOT
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	var profile: AIProfileDefinition = AIBotController.get_ai_profile(AIProfileIds.BUILDER)
	var chosen_seed: String = ""
	for index: int in range(50):
		var seed_value: String = "instance_ai_%d" % index
		var random_state: Dictionary = SeededRandom.create_random_state(seed_value)
		var draw: Dictionary = SeededRandom.next(random_state, "ai_%s_attack_probability_round_1" % BOT)
		if draw["value"] <= profile.attack_probability:
			chosen_seed = seed_value
			break
	assert_false(chosen_seed.is_empty())
	state["game_seed"] = chosen_seed
	state["random"] = SeededRandom.create_random_state(chosen_seed)
	var replay: Dictionary = state.duplicate(true)
	var result: Dictionary = AIBotController.run_action_for_ai(state, BOT)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(result["attacks"].size(), 1)
	assert_eq(TestPlayers.find(result["state"], HUMAN)["engine"]["informers"], 1)
	assert_eq(result["state"]["random"]["step"], 1)
	assert_eq(result, AIBotController.run_action_for_ai(replay, BOT))


func test_money_attack_rejects_an_instance_payload_without_mutation() -> void:
	var state: Dictionary = _market()
	TestPlayers.find(state, BOT)["engine"]["informers"] = 1
	CardInstances.migrate(state)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_THUG)
	var before: Dictionary = state.duplicate(true)
	var result: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_THUG,
		"target_instance_id": CardInstances.owned(state, BOT)[0]["instance_id"],
	})
	assert_false(result["ok"])
	assert_eq(result["error"], ValidationErrors.INVALID_TARGET)
	assert_eq(state, before)


func _market() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("instance_integration")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "instance_integration", "character_id": "hero", "table_id": FactionIds.ECONOMISTS,
	}, {"faction_id": "", "unlocked_card_ids": []})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	return state
