extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_invoice_and_garage_talk_are_played_through_normal_turns() -> void:
	for card_id: String in [GameIds.CARD_FAKE_INVOICE, GameIds.CARD_GARAGE_TALK]:
		var state: Dictionary = FactionAITestStates.action(FactionIds.ECONOMISTS if card_id == GameIds.CARD_FAKE_INVOICE else FactionIds.BROTHERS, [card_id])
		for player: Dictionary in state["players"]: player["nal"] = 0
		TestPlayers.find(state, HUMAN)["nal"] = 10
		if card_id == GameIds.CARD_FAKE_INVOICE:
			TestPlayers.find(state, BOT)["purchased_this_round"] = [GameIds.CARD_INFORMANT, GameIds.CARD_STASH]
		FactionAITestStates.passing_roll(state)
		GameStateManager.state = state
		var result: Dictionary = GameStateManager.run_action_for_ai(BOT)
		assert_true(result["ok"], str(result.get("error")))
		var final: Dictionary = GameStateManager.get_state_snapshot()
		assert_eq(TestPlayers.find(final, BOT)["hand"], [])
		assert_eq(TestPlayers.find(final, BOT)["nal"], 4 if card_id == GameIds.CARD_FAKE_INVOICE else 2)
		assert_eq(final["random"]["step"], 1)


func test_excommunication_offers_the_bot_an_immediate_house_ritual() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.FANATICS, [GameIds.CARD_EXCOMMUNICATION])
	var house: String = FactionAITestStates.give(state, BOT, GameIds.CARD_MEETING_HOUSE)
	var cup: String = FactionAITestStates.give(state, BOT, GameIds.CARD_DONATION_CUP)
	FactionAITestStates.give(state, HUMAN, GameIds.CARD_STASH)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, cup)["cup_nal"] = 2
	TestPlayers.find(state, BOT)["nal"] = 1
	FactionAITestStates.passing_roll(state)
	GameStateManager.state = state
	var result: Dictionary = GameStateManager.run_action_for_ai(BOT)
	assert_true(result["ok"], str(result.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, HUMAN)["status_buildings"]["stash"], 0)
	assert_eq(CardInstances.find(state, house)["vp"], 3)
	assert_eq(TestPlayers.find(state, BOT)["nal"], 0)
	assert_eq(FactionRuntime.instance_state(state, cup)["cup_nal"], 0)


func test_senior_provocation_and_paid_firm_binding_use_domain_owners() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.BROTHERS)
	FactionAITestStates.give(state, BOT, GameIds.CARD_STAND_FOR_THE_BLOCK)
	FactionAITestStates.give(state, BOT, GameIds.CARD_HOME_COURTYARD)
	FactionAITestStates.give(state, BOT, GameIds.CARD_DISTRICT_AUTHORITY)
	GameStateManager.state = state
	assert_true(GameStateManager.run_action_for_ai(BOT)["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(ProvocationLogic.effects(state)[0]["opponents"].size(), 3)
	assert_eq(ProvocationLogic.effects(state)[0]["marks"].size(), 2)
	assert_eq(ProvocationLogic.effects(state)[0]["blocks"], 2)
	state = FactionAITestStates.market(FactionIds.ECONOMISTS)
	FactionAITestStates.give(state, BOT, GameIds.CARD_INFORMANT)
	FactionAITestStates.offer(state, BOT, GameIds.CARD_FRONT_COMPANY)
	TestPlayers.find(state, BOT)["nal"] = 5
	GameStateManager.state = state
	assert_true(GameStateManager.run_market_for_ai(BOT)["ok"])
	state = GameStateManager.get_state_snapshot()
	var firms: Array[Dictionary] = CardInstances.owned(state, BOT, GameIds.CARD_FRONT_COMPANY)
	assert_eq(firms.size(), 1)
	assert_eq(firms[0]["attached_to"], CardInstances.owned(state, BOT, GameIds.CARD_INFORMANT)[0]["instance_id"])
