extends GutTest

const BOT := GameIds.PLAYER_AI_1


func test_reserve_uses_the_atomic_final_wallet_including_money_changer_income() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.ECONOMISTS)
	FactionAITestStates.give(state, BOT, GameIds.CARD_MONEY_CHANGER)
	TestPlayers.find(state, BOT)["nal"] = 7
	state["market"]["always_available_card_ids"] = [GameIds.CARD_INFORMANT]
	state["market"]["all_available_card_ids"] = [GameIds.CARD_INFORMANT]
	var before: Dictionary = state.duplicate(true)
	var candidates: Array[Dictionary] = AIFactionMarket.purchases(state, BOT, AIProfileCatalog.get_by_id(AIProfileIds.BUILDER))
	var informants: Array[Dictionary] = candidates.filter(func(item: Dictionary) -> bool: return item["card_id"] == GameIds.CARD_INFORMANT)
	assert_eq(informants.size(), 1)
	assert_eq(state, before)
	var actual: Dictionary = MarketLogic.buy_card(state, BOT, GameIds.CARD_INFORMANT)
	assert_true(actual["ok"])
	assert_eq(TestPlayers.find(actual["state"], BOT)["nal"], 3)
	if not informants.is_empty(): assert_eq(informants[0]["reserve_after_purchase"], 3)


func test_holding_uses_its_discounted_paid_price_and_the_same_bank_payout() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.ECONOMISTS, 2)
	FactionAITestStates.give(state, BOT, GameIds.CARD_MONEY_CHANGER)
	FactionAITestStates.give(state, BOT, GameIds.CARD_SHELL_HOLDING)
	FactionAITestStates.give(state, BOT, GameIds.CARD_LAUNDRY)
	FactionAITestStates.give(state, BOT, GameIds.CARD_LAUNDRY)
	FactionRuntime.ensure(state)
	state["faction_effects"]["players"][BOT]["holding"] = {"card_id": GameIds.CARD_LAUNDRY, "market_round": 2}
	TestPlayers.find(state, BOT)["nal"] = 10
	var candidates: Array[Dictionary] = AIFactionSpecialMarket.candidates(state, BOT, AIProfileCatalog.get_by_id(AIProfileIds.BUILDER))
	var buybacks: Array[Dictionary] = candidates.filter(func(item: Dictionary) -> bool: return item["operation"] == "holding")
	assert_eq(buybacks.size(), 1)
	var actual: Dictionary = FactionSpecialPurchase.buy_holding_copy(state, BOT)
	assert_true(actual["ok"])
	assert_eq(TestPlayers.find(actual["state"], BOT)["nal"], 3)
	if not buybacks.is_empty(): assert_eq(buybacks[0]["reserve_after_purchase"], 3)
