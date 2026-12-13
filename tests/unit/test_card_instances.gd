extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const FIRM := GameIds.CARD_FRONT_COMPANY


func after_each() -> void:
	GameStateManager.reset_game()


func test_migration_preserves_existing_cards_and_is_idempotent() -> void:
	var state: Dictionary = _market([GameIds.CARD_FUND_SIGN], false)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["engine"]["informers"] = 2
	human["vp"] = 1
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	FactionMarket.consume(personal, GameIds.CARD_FUND_SIGN)
	personal["table"][GameIds.CARD_FUND_SIGN] = "%s:%s" % [HUMAN, GameIds.CARD_FUND_SIGN]
	var purchases: Array = personal["purchased"].duplicate()
	CardInstances.migrate(state)
	assert_eq(CardInstances.owned(state, HUMAN, GameIds.CARD_INFORMANT).size(), 2)
	var buildings: Array[Dictionary] = CardInstances.owned(state, HUMAN, GameIds.CARD_FUND_SIGN)
	assert_eq(buildings.size(), 1)
	assert_eq(buildings[0]["vp"], 1)
	assert_eq(human["vp"], 1)
	assert_eq(personal["purchased"], purchases)
	assert_eq(personal["table"], {})
	var once: Dictionary = state.duplicate(true)
	CardInstances.migrate(state)
	assert_eq(state, once)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func test_migration_preserves_the_awarded_authority_bonus() -> void:
	var authority: String = GameIds.CARD_DISTRICT_AUTHORITY
	var state: Dictionary = _market([authority], false)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["status_buildings"]["stash"] = 2
	human["defense"]["cartel_state"] = DefenseStates.ACTIVE
	human["vp"] = 5
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	FactionMarket.consume(personal, authority)
	personal["table"][authority] = "%s:%s" % [HUMAN, authority]
	CardInstances.migrate(state)
	assert_eq(CardInstances.owned(state, HUMAN, authority)[0]["vp"], 3)
	assert_eq(human["vp"], 5)
	var before: Dictionary = state.duplicate(true)
	CardInstances.migrate(state)
	assert_eq(state, before)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func test_purchase_and_defense_bind_to_exact_informant() -> void:
	var state: Dictionary = _market([FIRM], false)
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 2
	CardInstances.migrate(state)
	GameStateManager.state = state.duplicate(true)
	var offers: Dictionary = GameStateManager.get_market_view(HUMAN)["view"]
	var economic: Array = offers["economic_targets"]
	assert_eq(economic.size(), 2)
	var first: String = economic[0]["instance_id"]
	var second: String = economic[1]["instance_id"]
	var before: Dictionary = GameStateManager.get_state_snapshot()
	assert_false(GameStateManager.buy_card(HUMAN, FIRM, "card_999999")["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)
	var bought: Dictionary = GameStateManager.buy_card(HUMAN, FIRM, first)
	assert_true(bought["ok"], str(bought))
	state = GameStateManager.get_state_snapshot()
	var firms: Array[Dictionary] = CardInstances.owned(state, HUMAN, FIRM)
	assert_eq(firms.size(), 1)
	assert_eq(firms[0]["attached_to"], first)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 28)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = BOT
	var bot: Dictionary = TestPlayers.find(state, BOT)
	bot["hand"].append(GameIds.CARD_SABOTEUR)
	TestPlayers.find(state, HUMAN)["defense"]["judge_state"] = DefenseStates.ACTIVE
	CardInstances.add(state, HUMAN, GameIds.CARD_JUDGE)
	var attack: Dictionary = _attack(BOT, HUMAN, GameIds.CARD_SABOTEUR, "", first)
	var judged: Dictionary = CombatEngine.resolve_attack(state, attack)
	assert_true(judged["ok"], str(judged.get("error")))
	assert_true(judged["blocked"])
	assert_eq(judged["blocker"], GameIds.CARD_JUDGE)
	state = judged["state"]
	assert_eq(CardInstances.owned(state, HUMAN, FIRM).size(), 1)
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	var blocked: Dictionary = CombatEngine.resolve_attack(state, attack)
	assert_true(blocked["ok"], str(blocked.get("error")))
	assert_true(blocked["blocked"])
	assert_eq(blocked["blocker"], FIRM)
	assert_eq(blocked["log_entries"][-1]["event_type"], LogEventTypes.ATTACK_BLOCKED)
	assert_eq(blocked["resolved_attack_event"]["destroyed_engine_card_id"], "")
	state = blocked["state"]
	assert_eq(CardInstances.owned(state, HUMAN, FIRM).size(), 0)
	assert_eq(CardInstances.owned(state, HUMAN, GameIds.CARD_INFORMANT).size(), 2)
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	attack["target_instance_id"] = second
	var hit: Dictionary = CombatEngine.resolve_attack(state, attack)
	assert_true(hit["ok"], str(hit.get("error")))
	assert_false(hit["blocked"])
	state = hit["state"]
	assert_eq(TestPlayers.find(state, HUMAN)["engine"]["informers"], 1)
	assert_false(CardInstances.find(state, first).is_empty())
	assert_true(CardInstances.find(state, second).is_empty())
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	before = state.duplicate(true)
	assert_false(CombatEngine.resolve_attack(state, attack)["ok"])
	assert_eq(state, before)


func test_selected_building_vp_and_federal_raid() -> void:
	var state: Dictionary = _market([], true)
	var target: Dictionary = TestPlayers.find(state, BOT)
	target["vp"] = 7
	var first: String = CardInstances.add(state, BOT, GameIds.CARD_MEETING_HOUSE, 2)
	var second: String = CardInstances.add(state, BOT, GameIds.CARD_MEETING_HOUSE, 3)
	var day: String = CardInstances.add(state, BOT, GameIds.CARD_APPARITION_DAY, 2)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, HUMAN)["hand"].append_array([GameIds.CARD_CLEANER, GameIds.CARD_FEDERAL_RAID])
	var ambiguous: Dictionary = _attack(HUMAN, BOT, GameIds.CARD_CLEANER, AttackModes.DESTROY_WORKSHOP, "")
	assert_false(CombatEngine.validate_attack(state, ambiguous)["ok"])
	var stale: Dictionary = ambiguous.duplicate(true)
	stale["target_instance_id"] = "card_999999"
	var before: Dictionary = state.duplicate(true)
	assert_false(CombatEngine.resolve_attack(state, stale)["ok"])
	assert_eq(state, before)
	var chosen: Dictionary = ambiguous.duplicate(true)
	chosen["target_instance_id"] = second
	var destroyed: Dictionary = CombatEngine.resolve_attack(state, chosen)
	assert_true(destroyed["ok"], str(destroyed.get("error")))
	state = destroyed["state"]
	assert_eq(TestPlayers.find(state, BOT)["vp"], 4)
	assert_eq(CardInstances.find(state, first)["vp"], 2)
	assert_true(CardInstances.find(state, second).is_empty())
	var raid: Dictionary = _attack(HUMAN, BOT, GameIds.CARD_FEDERAL_RAID, AttackModes.DESTROY_DISTRICT, day)
	var result: Dictionary = CombatEngine.resolve_attack(state, raid)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(TestPlayers.find(result["state"], BOT)["vp"], 2)
	assert_false(TestPlayers.find(result["state"], BOT)["status_buildings"]["can_rebuild_district_for_8"])
	assert_false(CardInstances.find(result["state"], first).is_empty())


func test_normal_ai_turn_selects_one_of_two_identical_targets() -> void:
	var state: Dictionary = _market([], false)
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 2
	CardInstances.migrate(state)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = BOT
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_SABOTEUR)
	var profile: AIProfileDefinition = AIBotController.get_ai_profile(AIProfileIds.BUILDER)
	var options: Dictionary = AIActionLogic.build_attack_options(state, BOT, profile)
	var valid: Array = options["options"].filter(func(item: Dictionary) -> bool:
		return item["target_id"] == HUMAN and item["card_id"] == GameIds.CARD_SABOTEUR
	)
	assert_eq(valid.size(), 2)
	if not valid.is_empty():
		var chosen: Dictionary = AIActionLogic.choose_attack_option(state, valid)
		assert_eq(chosen["random"], state["random"])
		var payload: Dictionary = AIActionLogic.build_payload_from_option(chosen["option"])
		assert_false(payload["target_instance_id"].is_empty())
		var result: Dictionary = CombatEngine.resolve_attack(state, payload)
		assert_true(result["ok"], str(result.get("error")))
		assert_eq(TestPlayers.find(result["state"], HUMAN)["engine"]["informers"], 1)


func _market(unlocked: Array, migrate_now: bool) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("instance_test")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "instances", "character_id": "hero", "table_id": FactionIds.ECONOMISTS,
	}, {"faction_id": "", "unlocked_card_ids": unlocked})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	for player: Dictionary in state["players"]:
		player["nal"] = 30
	if migrate_now:
		CardInstances.migrate(state)
	return state


func _attack(attacker: String, target: String, card_id: String, mode: String, instance_id: String) -> Dictionary:
	return {
		"attacker_id": attacker, "target_id": target, "card_id": card_id,
		"mode": mode, "modifiers": [], "engine_target_card_id": "",
		"target_instance_id": instance_id,
	}
