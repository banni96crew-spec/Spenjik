extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func test_small_provocation_forces_only_a_suitable_card_and_expires_after_attack() -> void:
	var state: Dictionary = _state()
	var mark: String = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH)[0]["instance_id"]
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_UNDER_OUR_PROTECTION)
	var activated: Dictionary = ProvocationLogic.activate(state, HUMAN, source, [mark], BOT)
	assert_true(activated["ok"], str(activated.get("error")))
	state = activated["state"]
	state["active_action_player_id"] = BOT
	var money := {"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_THUG}
	assert_true(CombatEngine.validate_attack(state, money)["ok"])
	var wrong := {"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_BRUISER, "mode": AttackModes.STEAL_NAL}
	var before: Dictionary = state.duplicate(true)
	assert_false(CombatEngine.resolve_attack(state, wrong)["ok"])
	assert_eq(state, before)
	var destroyed: Dictionary = CombatEngine.resolve_attack(state, _attack(BOT, mark))
	assert_true(destroyed["ok"], str(destroyed.get("error")))
	assert_false(destroyed["blocked"])
	assert_true(CardInstances.find(destroyed["state"], mark).is_empty())
	assert_true(ProvocationLogic.effects(destroyed["state"]).is_empty())
	assert_true(CardInstances.find(destroyed["state"], source).is_empty())
	assert_eq(TestPlayers.find(destroyed["state"], HUMAN)["vp"], 0)


func test_small_provocation_can_be_declined_and_missing_marks_do_not_force_attacks() -> void:
	var state: Dictionary = _state()
	var mark: String = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH)[0]["instance_id"]
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_UNDER_OUR_PROTECTION)
	state = ProvocationLogic.activate(state, HUMAN, source, [mark], BOT)["state"]
	state["active_action_player_id"] = BOT
	var ended: Dictionary = PlayerPhaseEndLogic.end_action_for_player(state, BOT)
	assert_true(ended["ok"])
	assert_true(ProvocationLogic.effects(ended["state"]).is_empty())
	assert_eq(TestPlayers.find(ended["state"], HUMAN)["vp"], 1)
	CardInstances.remove(state, mark)
	TestPlayers.find(state, HUMAN)["status_buildings"]["stash"] = 0
	assert_true(CombatEngine.validate_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_BRUISER,
		"mode": AttackModes.STEAL_NAL,
	})["ok"])


func test_senior_has_two_shared_blocks_and_one_reward_before_ordinary_defense() -> void:
	var state: Dictionary = _state()
	var mark: String = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH)[0]["instance_id"]
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_STAND_FOR_THE_BLOCK)
	state = ProvocationLogic.activate(state, HUMAN, source, [mark])["state"]
	for index: int in GameIds.AI_PLAYER_IDS.size():
		var bot: String = GameIds.AI_PLAYER_IDS[index]
		state["active_action_player_id"] = bot
		var result: Dictionary = CombatEngine.resolve_attack(state, _attack(bot, mark))
		assert_true(result["ok"], str(result.get("error")))
		assert_eq(result["blocked"], index < 2)
		state = result["state"]
		assert_eq(ProvocationLogic.effects(state)[0]["blocks"], maxi(0, 1 - index))
	assert_eq(TestPlayers.find(state, HUMAN)["vp"], 1)
	assert_true(CardInstances.find(state, mark).is_empty())
	ProvocationLogic.turn_started(state, HUMAN)
	assert_true(ProvocationLogic.effects(state).is_empty())
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func test_provocation_reward_is_shared_and_cartel_is_preserved_by_free_blocks() -> void:
	var state: Dictionary = _state()
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["defense"]["cartel_state"] = DefenseStates.ACTIVE
	CardInstances.add(state, HUMAN, GameIds.CARD_CARTEL)
	var mark: String = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH)[0]["instance_id"]
	for card: String in [GameIds.CARD_STAND_FOR_THE_BLOCK, GameIds.CARD_UNDER_OUR_PROTECTION]:
		var id: String = CardInstances.add(state, HUMAN, card)
		state = ProvocationLogic.activate(state, HUMAN, id, [mark], BOT)["state"]
	state["active_action_player_id"] = BOT
	var blocked: Dictionary = CombatEngine.resolve_attack(state, _attack(BOT, mark))
	assert_true(blocked["ok"], str(blocked.get("error")))
	assert_true(blocked["blocked"])
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["vp"], 2)
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["defense"]["cartel_state"], DefenseStates.ACTIVE)
	assert_eq(ProvocationLogic.effects(blocked["state"]).size(), 1)
	ProvocationLogic.clear(blocked["state"])
	assert_true(ProvocationLogic.effects(blocked["state"]).is_empty())


func _state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("provocations")
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["status_buildings"]["stash"] = 1
	human["vp"] = 1
	for id: String in GameIds.AI_PLAYER_IDS:
		TestPlayers.find(state, id)["hand"] = [GameIds.CARD_BRUISER, GameIds.CARD_THUG]
	CardInstances.migrate(state)
	return state


func _attack(attacker: String, mark: String) -> Dictionary:
	return {"attacker_id": attacker, "target_id": HUMAN, "card_id": GameIds.CARD_BRUISER,
		"mode": AttackModes.DESTROY_STASH, "target_instance_id": mark}
