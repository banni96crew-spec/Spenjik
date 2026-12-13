extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const OTHER_BOT := GameIds.PLAYER_AI_2
const A := GameIds.CARD_RAIDER
const B := GameIds.CARD_BARRICADE
const C := GameIds.CARD_STOLEN_GOODS_FENCE
const D := GameIds.CARD_SEIZED_WAREHOUSE


func after_each() -> void:
	GameStateManager.reset_game()


func test_fifo_discards_and_counts_empty_slots() -> void:
	var state: Dictionary = _market([D, C, B, A])
	assert_eq(_slots(state), [A, B])
	var random_state: Dictionary = state["random"].duplicate(true)
	var bot_before: Dictionary = FactionMarket.owner(state, BOT).duplicate(true)
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, A)
	assert_true(bought["ok"], str(bought.get("error")))
	state = bought["state"]
	assert_eq(_slots(state), ["", B])
	FactionMarket.refresh(state)
	assert_eq(_slots(state), ["", B], "No refill in the same round.")
	assert_eq(FactionMarket.owner(state, BOT), bot_before)
	_next_market(state)
	assert_eq(_slots(state), [C, D])
	_next_market(state)
	assert_eq(_slots(state), [B, C])
	_next_market(state)
	assert_eq(_slots(state), [D, B])
	assert_eq(state["random"], random_state)
	assert_eq(FactionMarket.owner(state, HUMAN)["purchased"], [A])
	assert_eq(_slots(_market([A])), [A, ""])
	assert_eq(_slots(_market([])), ["", ""])


func test_corrupt_partition_and_round_are_rejected() -> void:
	var state: Dictionary = _market([A, B])
	var bad: Dictionary = state.duplicate(true)
	FactionMarket.owner(bad, HUMAN)["discard"].append(A)
	assert_false(GameStateValidator.validate_game_state(bad)["ok"])
	bad = state.duplicate(true)
	FactionMarket.owner(bad, HUMAN)["round"] = 0
	assert_false(GameStateValidator.validate_game_state(bad)["ok"])
	bad = state.duplicate(true)
	bad["faction_market"].erase(OTHER_BOT)
	assert_false(GameStateValidator.validate_game_state(bad)["ok"])


func test_replay_market_refresh_preserves_the_shared_random_sequence() -> void:
	var state: Dictionary = TestGameStateFactory.base_state("faction_market_replay")
	var standalone: Dictionary = MarketLogic.resolve_income_and_enter_market(state)
	var context: Dictionary = _context([A, B])
	state["campaign_context"] = context
	state["faction_market"] = FactionMarket.create(context)
	var replay_input: Dictionary = state.duplicate(true)
	var first: Dictionary = MarketLogic.resolve_income_and_enter_market(state)
	var replayed: Dictionary = MarketLogic.resolve_income_and_enter_market(replay_input)
	assert_true(first["ok"], str(first.get("error")))
	assert_eq(first, replayed)
	assert_eq(first["state"]["random"], standalone["state"]["random"])
	assert_eq(first["state"]["market"], standalone["state"]["market"])
	assert_eq(_slots(first["state"]), [A, B])
	assert_eq(state, replay_input)


func test_bot_buys_own_faction_offer_through_regular_turn_and_fallback() -> void:
	var laundry: String = GameIds.CARD_LAUNDRY
	var state: Dictionary = _market([])
	assert_has(_slots(state, BOT), laundry)
	assert_eq(MarketLogic.can_buy_card(state, OTHER_BOT, laundry)["error"],
		ValidationErrors.CARD_NOT_AVAILABLE_IN_MARKET)
	var bot_turn: Dictionary = AIBotController.run_market_for_ai(state, BOT)
	assert_true(bot_turn["ok"], str(bot_turn.get("error")))
	assert_true(bot_turn["purchases"].any(func(purchase: Dictionary) -> bool:
		return purchase["card_id"] == laundry and purchase["score"] > 0
	))
	assert_eq(TestPlayers.find(bot_turn["state"], BOT)["engine"]["laundries"], 1)
	assert_does_not_have(_slots(bot_turn["state"], BOT), laundry)
	var profile: AIProfileDefinition = AIBotController.get_ai_profile("paranoid")
	var fallback: Dictionary = AIFallbackLogic.apply_market_fallback(state, BOT, profile)
	assert_true(fallback["purchased"])
	assert_eq(fallback["purchase"]["card_id"], GameIds.CARD_MONEY_CHANGER)


func test_hidden_laundry_stays_a_legal_neutral_target_and_logs_are_safe() -> void:
	var laundry: String = GameIds.CARD_LAUNDRY
	var state: Dictionary = _market([])
	GameStateManager.state = state
	assert_false(GameStateManager.get_market_view(BOT)["ok"])
	assert_false(GameStateManager.get_card_price_preview(BOT, laundry)["ok"])
	assert_false(GameStateManager.get_card_price_preview(HUMAN, laundry)["ok"])
	assert_false(GameStateManager.buy_card(BOT, laundry)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), state)
	var bot_turn: Dictionary = GameStateManager.run_market_for_ai(BOT)
	assert_true(bot_turn["ok"])
	assert_false(JSON.stringify(bot_turn).contains(JSON.stringify(laundry)))
	var human_view: Dictionary = GameStateManager.get_view()["view"]
	assert_does_not_have(human_view["card_definitions"], laundry)
	assert_false(JSON.stringify(human_view).contains(JSON.stringify(laundry)))
	var raw: Dictionary = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(raw, BOT)["engine"]["laundries"], 1)
	raw["current_phase"] = PhaseIds.ACTION
	raw["action_order"] = GameIds.PLAYER_IDS.duplicate()
	raw["active_action_player_id"] = HUMAN
	TestPlayers.find(raw, HUMAN)["hand"].append(GameIds.CARD_SABOTEUR)
	GameStateManager.state = raw
	var targets: Array = GameStateManager.get_valid_engine_targets(HUMAN, BOT)["engine_target_card_ids"]
	assert_eq(targets.size(), 2)
	assert_does_not_have(targets, laundry)
	assert_does_not_have(targets, GameIds.CARD_MONEY_CHANGER)
	var laundry_instance: String = CardInstances.owned(raw, BOT, laundry)[0]["instance_id"]
	var laundry_reference: String = CampaignMarketView.HIDDEN_INSTANCE_PREFIX + laundry_instance
	assert_has(targets, laundry_reference)
	var payload: Dictionary = CombatTestHelper.payload(GameIds.CARD_SABOTEUR, "", BOT, [], laundry)
	assert_false(GameStateManager.get_combat_preview(payload)["ok"])
	assert_false(GameStateManager.execute_attack(payload)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), raw)
	payload["engine_target_card_id"] = laundry_reference
	var preview: Dictionary = GameStateManager.get_combat_preview(payload)
	assert_true(preview["ok"])
	assert_eq(preview["would_destroy"], "Hidden card")
	var resolved: Dictionary = GameStateManager.execute_attack(payload)
	assert_true(resolved["ok"], str(resolved["error"]))
	assert_false(JSON.stringify(resolved).contains(JSON.stringify(laundry)))
	assert_eq(TestPlayers.find(GameStateManager.get_state_snapshot(), BOT)["engine"]["laundries"], 0)


func test_leader_purchase_requires_membership_and_cannot_repeat() -> void:
	var card_id: String = GameIds.CARD_GRAND_HEIST
	var closed: Dictionary = _market([card_id])
	assert_eq(MarketLogic.buy_card(closed, HUMAN, card_id)["error"], ValidationErrors.REQUIREMENT_NOT_MET)
	var state: Dictionary = _market([card_id], FactionIds.RAIDERS)
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, card_id)
	assert_true(bought["ok"])
	state = bought["state"]
	_next_market(state)
	var before: Dictionary = state.duplicate(true)
	assert_eq(MarketLogic.buy_card(state, HUMAN, card_id)["error"], ValidationErrors.CARD_LIMIT_REACHED)
	assert_eq(state, before)


func test_laundry_price_uses_existing_role_rules() -> void:
	var laundry: String = GameIds.CARD_LAUNDRY
	var state: Dictionary = _market([laundry])
	state["selected_role_id"] = RoleIds.ENFORCER
	GameStateManager.state = state
	var preview: Dictionary = GameStateManager.get_card_price_preview(HUMAN, laundry)
	assert_true(preview["ok"], str(preview))
	assert_eq(preview.get("final_price"), 9)
	var bought: Dictionary = GameStateManager.buy_card(HUMAN, laundry)
	assert_true(bought["ok"])
	assert_eq(bought.get("price"), 9)
	assert_eq(TestPlayers.find(GameStateManager.get_state_snapshot(), HUMAN)["engine"]["laundries"], 1)


func test_warehouse_uses_actual_previous_round_attack_result() -> void:
	var state: Dictionary = _market([D])
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_THUG)
	var payload: Dictionary = CombatTestHelper.payload(GameIds.CARD_THUG, "", BOT)
	TestPlayers.find(state, BOT)["nal"] = 0
	var empty_theft: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(empty_theft["ok"])
	_next_market(empty_theft["state"])
	assert_eq(MarketLogic.buy_card(empty_theft["state"], HUMAN, D)["error"],
		ValidationErrors.REQUIREMENT_NOT_MET)
	TestPlayers.find(state, BOT)["nal"] = 3
	var theft: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(theft["ok"])
	_next_market(theft["state"])
	var bought: Dictionary = MarketLogic.buy_card(theft["state"], HUMAN, D)
	assert_true(bought["ok"], str(bought.get("error")))
	var warehouses: Array[Dictionary] = CardInstances.owned(bought["state"], HUMAN, D)
	assert_eq(warehouses.size(), 1)
	assert_eq(warehouses[0]["vp"], 2)
	assert_eq(TestPlayers.find(bought["state"], HUMAN)["vp"], 2)


func test_purchase_effects_use_actual_paid_price_and_only_pay_once() -> void:
	var money_changer: String = GameIds.CARD_MONEY_CHANGER
	var fund_sign: String = GameIds.CARD_FUND_SIGN
	var state: Dictionary = _market([money_changer, fund_sign])
	state["market"]["always_available_card_ids"] = [GameIds.CARD_INFORMANT, GameIds.CARD_STASH]
	state["market"]["all_available_card_ids"] = state["market"]["always_available_card_ids"].duplicate()
	var bought: Dictionary = MarketLogic.buy_card(state, HUMAN, money_changer)
	assert_true(bought["ok"])
	state = bought["state"]
	assert_eq(PriceLogic.get_card_price(state, HUMAN, fund_sign)["final_price"], 9)
	bought = MarketLogic.buy_card(state, HUMAN, GameIds.CARD_INFORMANT)
	assert_true(bought["ok"])
	state = bought["state"]
	var balance: int = TestPlayers.find(state, HUMAN)["nal"]
	assert_eq(balance, 30 - 3 - 5 + 1)
	assert_eq(PriceLogic.get_card_price(state, HUMAN, fund_sign)["final_price"], 7)
	bought = MarketLogic.buy_card(state, HUMAN, fund_sign)
	assert_true(bought["ok"])
	var player: Dictionary = TestPlayers.find(bought["state"], HUMAN)
	assert_eq(player["nal"], balance - 7)
	assert_eq(player["vp"], 1)


func test_front_company_requires_link_before_charging() -> void:
	var card_id: String = GameIds.CARD_FRONT_COMPANY
	var state: Dictionary = _market([card_id])
	var before: Dictionary = state.duplicate(true)
	var denied: Dictionary = MarketLogic.buy_card(state, HUMAN, card_id)
	assert_eq(denied["error"], ValidationErrors.REQUIREMENT_NOT_MET)
	assert_eq(state, before)


func _market(unlocked: Array, membership: String = "") -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("faction_market")
	state["campaign_context"] = _context(unlocked, membership)
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	for player: Dictionary in state["players"]:
		player["nal"] = 30
	assert_true(GameStateValidator.validate_game_state(state)["ok"])
	return state


func _context(unlocked: Array, membership: String = "") -> Dictionary:
	return CampaignMatchContext.build({
		"match_id": "market", "character_id": "hero", "table_id": CampaignMatchContext.COMMON_TABLE,
		"bot_factions": {BOT: FactionIds.ECONOMISTS, OTHER_BOT: FactionIds.RAIDERS,
			GameIds.PLAYER_AI_3: FactionIds.FANATICS},
	}, {"faction_id": membership, "unlocked_card_ids": unlocked})


func _slots(state: Dictionary, player_id: String = HUMAN) -> Array:
	return FactionMarket.owner(state, player_id)["slots"]


func _next_market(state: Dictionary) -> void:
	state["current_phase"] = PhaseIds.MARKET
	state["active_action_player_id"] = ""
	state["action_order"] = []
	state["round"] += 1
	state["market"]["round"] = state["round"]
	PhaseStateHelper.apply_market_reset(state)
	FactionMarket.refresh(state)

