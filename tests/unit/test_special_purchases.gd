extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func test_exchange_takes_a_card_from_deck_and_preserves_the_remaining_order() -> void:
	var state: Dictionary = _exchange_state()
	_next_round(state)
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	assert_has(personal["deck"], GameIds.CARD_FAKE_INVOICE)
	var expected: Array = personal["deck"].duplicate()
	expected.erase(GameIds.CARD_FAKE_INVOICE)
	TestPlayers.find(state, HUMAN)["nal"] = 0
	var source: String = CardInstances.owned(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)[0]["instance_id"]
	var result: Dictionary = FactionSpecialPurchase.exchange(state, HUMAN, source, [
		GameIds.CARD_LAUNDRY, GameIds.CARD_FAKE_INVOICE,
	])
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(FactionMarket.owner(result["state"], HUMAN)["deck"], expected)
	assert_eq(TestPlayers.find(result["state"], HUMAN)["nal"], 0)
	assert_eq(TestPlayers.find(result["state"], HUMAN)["engine"]["laundries"], 1)
	assert_has(TestPlayers.find(result["state"], HUMAN)["hand"], GameIds.CARD_FAKE_INVOICE)
	assert_true(CardInstances.find(result["state"], source).is_empty())


func test_exchange_takes_from_discard_and_invalid_pair_changes_nothing() -> void:
	var state: Dictionary = _exchange_state()
	_next_round(state)
	_next_round(state)
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	assert_has(personal["discard"], GameIds.CARD_LAUNDRY)
	var source: String = CardInstances.owned(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)[0]["instance_id"]
	var before: Dictionary = state.duplicate(true)
	assert_false(FactionSpecialPurchase.exchange(state, HUMAN, source, [
		GameIds.CARD_LAUNDRY, GameIds.CARD_LAUNDRY,
	])["ok"])
	assert_eq(state, before)
	var expected: Array = personal["discard"].duplicate()
	expected.erase(GameIds.CARD_LAUNDRY)
	var result: Dictionary = FactionSpecialPurchase.exchange(state, HUMAN, source, [
		GameIds.CARD_LAUNDRY, GameIds.CARD_FUND_SIGN,
	])
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(FactionMarket.owner(result["state"], HUMAN)["discard"], expected)


func test_exchange_uses_the_22_threshold_before_personal_discounts() -> void:
	var state: Dictionary = _exchange_state()
	_next_round(state)
	state["market"]["always_available_card_ids"] = []
	state["market"]["rotating_card_ids"] = [GameIds.CARD_FEDERAL_RAID, GameIds.CARD_STASH, GameIds.CARD_DISTRICT_CONTROL]
	state["market"]["all_available_card_ids"] = state["market"]["rotating_card_ids"].duplicate()
	TestPlayers.find(state, HUMAN)["status_buildings"]["workshop"] = 1
	CardInstances.add(state, HUMAN, GameIds.CARD_WORKSHOP, 2)
	state["selected_role_id"] = RoleIds.DISTRICT_BOSS
	var source: String = CardInstances.owned(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)[0]["instance_id"]
	var before: Dictionary = state.duplicate(true)
	var too_expensive: Dictionary = FactionSpecialPurchase.exchange(state, HUMAN, source, [
		GameIds.CARD_DISTRICT_CONTROL, GameIds.CARD_STASH,
	])
	assert_false(too_expensive["ok"])
	assert_eq(state, before)
	var allowed: Dictionary = FactionSpecialPurchase.exchange(state, HUMAN, source, [
		GameIds.CARD_FEDERAL_RAID, GameIds.CARD_STASH,
	])
	assert_true(allowed["ok"], str(allowed.get("error")))


func test_holding_remembers_one_destroyed_copy_for_the_next_market() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("holding_copy")
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 1
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	state["active_action_player_id"] = BOT
	CardInstances.migrate(state)
	CardInstances.add(state, HUMAN, GameIds.CARD_SHELL_HOLDING)
	var target: String = CardInstances.owned(state, HUMAN, GameIds.CARD_INFORMANT)[0]["instance_id"]
	var attacked: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_SABOTEUR,
		"target_instance_id": target,
	})
	assert_true(attacked["ok"], str(attacked.get("error")))
	assert_eq(FactionRuntime.pending(attacked["state"])["kind"], "holding")
	var remembered: Dictionary = FactionDecision.respond(attacked["state"], HUMAN, "remember")
	assert_true(remembered["ok"])
	state = remembered["state"]
	state["current_phase"] = PhaseIds.MARKET
	state["active_action_player_id"] = ""
	state["action_order"] = []
	state["round"] = 2
	state["market"]["round"] = 2
	PhaseStateHelper.apply_market_reset(state)
	var before: Dictionary = state.duplicate(true)
	TestPlayers.find(state, HUMAN)["nal"] = 0
	var denied: Dictionary = FactionSpecialPurchase.buy_holding_copy(state, HUMAN)
	assert_false(denied["ok"])
	assert_eq(state["faction_effects"], before["faction_effects"])
	TestPlayers.find(state, HUMAN)["nal"] = 5
	var bought: Dictionary = FactionSpecialPurchase.buy_holding_copy(state, HUMAN)
	assert_true(bought["ok"], str(bought.get("error")))
	assert_eq(TestPlayers.find(bought["state"], HUMAN)["engine"]["informers"], 1)
	assert_eq(TestPlayers.find(bought["state"], HUMAN)["nal"], 4)
	assert_true(bought["state"]["faction_effects"]["players"][HUMAN]["holding"].is_empty())
	state["round"] = 3
	state["market"]["round"] = 3
	assert_false(FactionSpecialPurchase.buy_holding_copy(state, HUMAN)["ok"])


func test_holding_preview_reports_a_lost_defense_source() -> void:
	var state: Dictionary = TestGameStateFactory.market_state("holding_source", 2)
	CardInstances.migrate(state)
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_SHELL_HOLDING)
	FactionRuntime.ensure(state)
	state["faction_effects"]["players"][HUMAN]["holding"] = {"card_id": GameIds.CARD_INFORMANT, "market_round": 2}
	CardInstances.remove(state, source)
	var before: Dictionary = state.duplicate(true)
	var view: Dictionary = FactionSpecialPurchase.view(state, HUMAN)
	assert_eq(view["holding"]["error"], ValidationErrors.REQUIREMENT_NOT_MET)
	assert_false(FactionSpecialPurchase.buy_holding_copy(state, HUMAN)["ok"])
	assert_eq(state, before)


func _exchange_state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("exchange")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "exchange", "character_id": "hero", "table_id": FactionIds.ECONOMISTS,
	}, {
		"faction_id": FactionIds.ECONOMISTS,
		"unlocked_card_ids": [
			GameIds.CARD_SHADOW_EXCHANGE, GameIds.CARD_LAUNDRY,
			GameIds.CARD_FAKE_INVOICE, GameIds.CARD_MONEY_CHANGER,
			GameIds.CARD_FUND_SIGN,
		],
	})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	var all_cards: Array = personal["slots"] + personal["deck"]
	all_cards.erase(GameIds.CARD_SHADOW_EXCHANGE)
	personal["slots"] = [GameIds.CARD_SHADOW_EXCHANGE, ""]
	personal["deck"] = all_cards
	TestPlayers.find(state, HUMAN)["nal"] = 100
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, GameIds.CARD_SHADOW_EXCHANGE)
	assert_true(bought["ok"], str(bought.get("error")))
	return bought["state"]


func _next_round(state: Dictionary) -> void:
	state["round"] += 1
	state["market"]["round"] = state["round"]
	PhaseStateHelper.apply_market_reset(state)
	FactionMarket.refresh(state)
