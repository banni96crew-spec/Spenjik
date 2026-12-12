extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_accuser_opens_one_immediate_portrait_ritual_after_two_actual_nal() -> void:
	var state: Dictionary = _state(GameIds.CARD_ACCUSER)
	var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	TestPlayers.find(state, BOT)["nal"] = 2
	GameStateManager.state = state
	assert_true(GameStateManager.execute_attack(_payload(GameIds.CARD_ACCUSER))["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(FactionRuntime.pending(state)["kind"], "ritual")
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 7)
	assert_false(GameStateManager.end_action_for_player(HUMAN)["ok"])
	assert_true(GameStateManager.resolve_pending_decision(HUMAN, portrait)["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(CardInstances.find(state, portrait)["vp"], 1)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 5)
	assert_eq(TestPlayers.find(state, HUMAN)["hand"], [])


func test_accuser_refusal_keeps_the_stolen_money_and_one_nal_opens_no_window() -> void:
	var state: Dictionary = _state(GameIds.CARD_ACCUSER)
	CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	TestPlayers.find(state, BOT)["nal"] = 2
	GameStateManager.state = state
	assert_true(GameStateManager.execute_attack(_payload(GameIds.CARD_ACCUSER))["ok"])
	assert_true(GameStateManager.resolve_pending_decision(HUMAN)["ok"])
	assert_eq(TestPlayers.find(GameStateManager.get_state_snapshot(), HUMAN)["nal"], 7)
	state = _state(GameIds.CARD_ACCUSER)
	CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	TestPlayers.find(state, BOT)["nal"] = 1
	var result: Dictionary = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_ACCUSER))
	assert_true(result["ok"])
	assert_true(FactionRuntime.pending(result["state"]).is_empty())


func test_excommunication_can_pay_for_a_house_from_cup_and_wallet() -> void:
	var state: Dictionary = _state(GameIds.CARD_EXCOMMUNICATION)
	var house: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 2)
	var cup: String = CardInstances.add(state, HUMAN, GameIds.CARD_DONATION_CUP)
	TestPlayers.find(state, BOT)["status_buildings"]["stash"] = 1
	var target: String = CardInstances.add(state, BOT, GameIds.CARD_STASH, 1)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, cup)["cup_nal"] = 2
	TestPlayers.find(state, HUMAN)["nal"] = 1
	GameStateManager.state = state
	var payload: Dictionary = _payload(GameIds.CARD_EXCOMMUNICATION)
	payload["target_instance_id"] = target
	assert_true(GameStateManager.execute_attack(payload)["ok"])
	assert_true(GameStateManager.resolve_pending_decision(HUMAN, house)["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(CardInstances.find(state, house)["vp"], 3)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 0)
	assert_eq(FactionRuntime.instance_state(state, cup)["cup_nal"], 0)


func _state(card_id: String) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("immediate_ritual")
	TestPlayers.find(state, HUMAN)["hand"].append(card_id)
	TestPlayers.find(state, BOT)["vp"] = 2
	CardInstances.migrate(state)
	return state


func _payload(card_id: String) -> Dictionary:
	return {"attacker_id": HUMAN, "target_id": BOT, "card_id": card_id}
