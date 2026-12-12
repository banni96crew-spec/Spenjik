extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN


func test_actual_payment_controls_money_changer_and_fund_sign_in_the_purchase_round() -> void:
	var state: Dictionary = _market()
	_offer(state, GameIds.CARD_MONEY_CHANGER)
	state = _buy(state, GameIds.CARD_MONEY_CHANGER)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["temporary_modifiers"].append(GameStateFactory.create_temporary_modifier({
		"id": "test_player_1_round_1", "source": "test", "type": ModifierTypes.CARD_PRICE_DELTA,
		"owner_player_id": HUMAN, "affected_card_id": GameIds.CARD_STASH, "min_value": 1,
		"delta": -4, "expires_at": "end_of_round", "consumed": false,
	}))
	# A base price of eight becomes four; only actual payment matters.
	state = _buy(state, GameIds.CARD_STASH)
	assert_eq(state["combat_log"].filter(func(entry: Dictionary) -> bool:
		return entry["event_type"] == LogEventTypes.CARD_PURCHASED)[-1]["details"]["final_price"], 4)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_FUND_SIGN)["final_price"], 9)
	var before: int = TestPlayers.find(state, HUMAN)["nal"]
	state = _buy(state, GameIds.CARD_INFORMANT)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], before - 4)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_FUND_SIGN)["final_price"], 7)
	before = TestPlayers.find(state, HUMAN)["nal"]
	state = _buy(state, GameIds.CARD_WORKSHOP)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], before - 12)


func test_stakes_do_not_stack_and_only_reduce_the_first_engine_purchase() -> void:
	var state: Dictionary = _market()
	CardInstances.add(state, HUMAN, GameIds.CARD_CONTROLLING_STAKE, 2)
	CardInstances.add(state, HUMAN, GameIds.CARD_CONTROLLING_STAKE, 2)
	TestPlayers.find(state, HUMAN)["vp"] = 4
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_INFORMANT)["final_price"], 4)
	state = _buy(state, GameIds.CARD_INFORMANT)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_ACCOUNTANT)["final_price"], 4)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_LAUNDRY)["final_price"], 8)


func test_salvage_applies_to_one_status_purchase_on_only_the_next_market() -> void:
	var state: Dictionary = _market()
	FactionRuntime.ensure(state)
	var flags: Dictionary = state["faction_effects"]["players"][HUMAN]
	flags["salvage_discount"] = 4
	flags["salvage_round"] = 2
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_STASH)["final_price"], 8)
	state["round"] = 2
	state["market"]["round"] = 2
	FactionMarket.refresh(state)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_STASH)["final_price"], 4)
	var before: Dictionary = state.duplicate(true)
	TestPlayers.find(state, HUMAN)["nal"] = 0
	assert_false(MarketLogic.buy_card(state, HUMAN, GameIds.CARD_STASH)["ok"])
	assert_eq(state["faction_effects"], before["faction_effects"])
	TestPlayers.find(state, HUMAN)["nal"] = 100
	state = _buy(state, GameIds.CARD_STASH)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_WORKSHOP)["final_price"], 12)
	state["faction_effects"]["players"][HUMAN]["salvage_discount"] = 2
	state["round"] = 3
	state["market"]["round"] = 3
	FactionMarket.refresh(state)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, GameIds.CARD_WORKSHOP)["final_price"], 12)


func test_exchange_rejects_future_activation_closed_kinds_leaders_and_lost_source() -> void:
	var state: Dictionary = _market()
	_offer(state, GameIds.CARD_SHADOW_EXCHANGE)
	state = _buy(state, GameIds.CARD_SHADOW_EXCHANGE)
	var source: String = CardInstances.owned(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)[0]["instance_id"]
	var pair: Array = [GameIds.CARD_INFORMANT, GameIds.CARD_STASH]
	assert_false(FactionSpecialPurchase.exchange(state, HUMAN, source, pair)["ok"])
	state["round"] = 2
	state["market"]["round"] = 2
	PhaseStateHelper.apply_market_reset(state)
	FactionMarket.refresh(state)
	for invalid: Array in [[GameIds.CARD_INFORMANT, GameIds.CARD_GRAND_HEIST], [GameIds.CARD_INFORMANT, GameIds.CARD_RAIDER]]:
		var before: Dictionary = state.duplicate(true)
		assert_false(FactionSpecialPurchase.exchange(state, HUMAN, source, invalid)["ok"])
		assert_eq(state, before)
	CardInstances.remove(state, source)
	assert_false(FactionSpecialPurchase.exchange(state, HUMAN, source, pair)["ok"])


func _market() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("economy_effects")
	var unlocked: Array[String] = []
	for id: String in GameIds.CARD_IDS:
		if CardCatalog.get_by_id(id).faction_id == FactionIds.ECONOMISTS:
			unlocked.append(id)
	state["market"]["always_available_card_ids"] = [GameIds.CARD_INFORMANT, GameIds.CARD_STASH, GameIds.CARD_ACCOUNTANT, GameIds.CARD_WORKSHOP]
	state["market"]["all_available_card_ids"] = state["market"]["always_available_card_ids"].duplicate()
	TestPlayers.find(state, HUMAN)["role_flags"]["merchant_first_engine_discount_used"] = true
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "economy_effects", "character_id": "hero", "table_id": FactionIds.ECONOMISTS,
	}, {"faction_id": FactionIds.ECONOMISTS, "unlocked_card_ids": unlocked})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	CardInstances.migrate(state)
	TestPlayers.find(state, HUMAN)["nal"] = 100
	return state


func _offer(state: Dictionary, card_id: String) -> void:
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	var remaining: Array = personal["slots"] + personal["deck"] + personal["discard"]
	remaining = remaining.filter(func(id: String) -> bool: return not id.is_empty() and id != card_id)
	personal["slots"] = [card_id, ""]
	personal["deck"] = remaining
	personal["discard"] = []


func _buy(state: Dictionary, card_id: String) -> Dictionary:
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, card_id)
	assert_true(bought["ok"], card_id + ": " + str(bought.get("error")))
	return bought["state"]
