extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_removed_ids_are_not_reused_and_counters_are_validated() -> void:
	var state: Dictionary = TestGameStateFactory.base_state("instance_ids")
	CardInstances.migrate(state)
	var first: String = CardInstances.add(state, HUMAN, GameIds.CARD_INFORMANT)
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 1
	assert_true(GameStateValidator.validate_game_state(state)["ok"])
	CardInstances.remove(state, first)
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 0
	var second: String = CardInstances.add(state, HUMAN, GameIds.CARD_INFORMANT)
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 1
	assert_ne(first, second)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 2
	var before: Dictionary = state.duplicate(true)
	assert_false(GameStateValidator.validate_game_state(state)["ok"])
	assert_eq(state, before)


func test_kind_form_requires_one_copy_and_foreign_instance_is_rejected() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("instance_old_command")
	TestPlayers.find(state, BOT)["engine"]["informers"] = 1
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_SABOTEUR)
	CardInstances.migrate(state)
	GameStateManager.state = state
	var payload: Dictionary = CombatTestHelper.payload(
		GameIds.CARD_SABOTEUR, "", BOT, [], GameIds.CARD_INFORMANT
	)
	assert_true(GameStateManager.get_combat_preview(payload)["ok"])
	assert_true(GameStateManager.execute_attack(payload)["ok"])
	state = TestGameStateFactory.action_state("instance_ambiguous_command")
	TestPlayers.find(state, BOT)["engine"]["informers"] = 2
	TestPlayers.find(state, HUMAN)["engine"]["informers"] = 1
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_SABOTEUR)
	CardInstances.migrate(state)
	GameStateManager.state = state
	var before: Dictionary = state.duplicate(true)
	assert_false(GameStateManager.execute_attack(payload)["ok"])
	payload["target_instance_id"] = CardInstances.owned(state, HUMAN)[0]["instance_id"]
	assert_false(GameStateManager.execute_attack(payload)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)


func test_faction_status_contributes_its_actual_vp_and_destruction_hooks() -> void:
	var state: Dictionary = TestStates.with_contract(
		TestGameStateFactory.action_state("instance_hooks"), ContractIds.BLOODY_TURF_WAR
	)
	CardInstances.migrate(state)
	for player: Dictionary in state["players"]:
		player["vp"] = 5
		player["nal"] = 5
	var house: String = CardInstances.add(state, BOT, GameIds.CARD_MEETING_HOUSE, 3)
	var other: Dictionary = TestPlayers.find(state, GameIds.PLAYER_AI_2)
	other["status_buildings"]["workshop"] = 1
	CardInstances.add(state, other["id"], GameIds.CARD_WORKSHOP, 2)
	var winner: Dictionary = WinnerResolver.resolve(state)
	assert_true(winner["ok"])
	assert_eq(winner["winner_id"], BOT)
	assert_eq(winner["game_result"]["final_scores"][1]["status_building_vp_value"], 3)
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_CLEANER)
	var payload: Dictionary = {
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_CLEANER,
		"mode": AttackModes.DESTROY_WORKSHOP, "target_instance_id": house,
	}
	var result: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(TestPlayers.find(result["state"], BOT)["vp"], 2)
	assert_eq(TestPlayers.find(result["state"], HUMAN)["contracts"][0]["progress"], 1)
	assert_false(result["state"]["contacts"]["pending_offer"].is_empty())
	assert_eq(result, CombatEngine.resolve_attack(state.duplicate(true), payload))


func test_cartel_protects_a_stash_analogue() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("instance_cartel")
	var target: Dictionary = TestPlayers.find(state, BOT)
	target["defense"]["cartel_state"] = DefenseStates.ACTIVE
	target["vp"] = 1
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_BRUISER)
	CardInstances.migrate(state)
	var courtyard: String = CardInstances.add(state, BOT, GameIds.CARD_HOME_COURTYARD, 1)
	var result: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_BRUISER,
		"mode": AttackModes.DESTROY_STASH, "target_instance_id": courtyard,
	})
	assert_true(result["ok"])
	assert_true(result["blocked"])
	assert_eq(result["blocker"], GameIds.CARD_CARTEL)
	assert_false(CardInstances.find(result["state"], courtyard).is_empty())
	assert_eq(TestPlayers.find(result["state"], BOT)["vp"], 1)
