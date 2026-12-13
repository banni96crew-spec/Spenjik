extends GutTest

const BOT := GameIds.PLAYER_AI_1
const HUMAN := GameIds.PLAYER_HUMAN


func test_defense_declines_zero_damage_and_uses_the_least_cost_legal_source() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.BROTHERS)
	var home: String = FactionAITestStates.give(state, BOT, GameIds.CARD_HOME_COURTYARD)
	var lookout: String = FactionAITestStates.give(state, BOT, GameIds.CARD_LOOKOUT)
	FactionAITestStates.give(state, BOT, GameIds.CARD_LOOKOUT)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_BRUISER]
	TestPlayers.find(state, HUMAN)["action_done"] = false
	state["active_action_player_id"] = HUMAN
	TestPlayers.find(state, BOT)["nal"] = 0
	var payload := {"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_BRUISER,
		"mode": AttackModes.DESTROY_STASH, "target_instance_id": home, "modifiers": [], "engine_target_card_id": ""}
	var before: Dictionary = state.duplicate(true)
	var chosen: Dictionary = AIDefenseLogic.choose(state, payload)
	assert_eq(chosen["instance_id"], lookout)
	assert_eq(state, before)
	var blocked: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(blocked["ok"])
	assert_true(blocked["blocked"])
	assert_eq(CardInstances.owned(blocked["state"], BOT, GameIds.CARD_LOOKOUT).size(), 1)
	state = blocked["state"]
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_BRUISER]
	assert_true(AIDefenseLogic.choose(state, payload).is_empty())
	var destroyed: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(destroyed["ok"])
	assert_false(destroyed["blocked"])
	assert_true(CardInstances.find(destroyed["state"], home).is_empty())


func test_ambush_declines_protected_money_and_minimizes_chain_discard_cost() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.RAIDERS)
	FactionAITestStates.give(state, BOT, GameIds.CARD_GARAGE_AMBUSH)
	TestPlayers.find(state, BOT)["nal"] = 0
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_THUG]
	TestPlayers.find(state, HUMAN)["action_done"] = false
	state["active_action_player_id"] = HUMAN
	var money := {"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_THUG, "mode": "", "modifiers": [], "engine_target_card_id": "", "target_instance_id": ""}
	assert_true(AIDefenseLogic.choose(state, money).is_empty())
	state = FactionAITestStates.action(FactionIds.FANATICS, [GameIds.CARD_EXCOMMUNICATION, GameIds.CARD_ACCUSER])
	var house: String = FactionAITestStates.give(state, BOT, GameIds.CARD_MEETING_HOUSE)
	FactionAITestStates.give(state, BOT, GameIds.CARD_HUMAN_CHAIN)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_CLEANER]
	TestPlayers.find(state, HUMAN)["action_done"] = false
	state["active_action_player_id"] = HUMAN
	var building := {"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_CLEANER,
		"mode": AttackModes.DESTROY_WORKSHOP, "modifiers": [], "target_instance_id": house, "engine_target_card_id": ""}
	var chosen: Dictionary = AIDefenseLogic.choose(state, building)
	assert_eq(chosen["discard_card_id"], GameIds.CARD_ACCUSER)
	var result: Dictionary = CombatEngine.resolve_attack(state, building)
	assert_true(result["ok"])
	assert_true(result["blocked"])
	assert_eq(TestPlayers.find(result["state"], BOT)["hand"], [GameIds.CARD_EXCOMMUNICATION])
