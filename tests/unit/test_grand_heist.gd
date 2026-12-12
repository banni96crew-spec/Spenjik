extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const SECOND := GameIds.PLAYER_AI_2


func test_heist_prevalidates_both_legs_and_pays_fence_only_once() -> void:
	var state: Dictionary = _state()
	var workshop: String = CardInstances.owned(state, SECOND, GameIds.CARD_WORKSHOP)[0]["instance_id"]
	CardInstances.add(state, HUMAN, GameIds.CARD_STOLEN_GOODS_FENCE)
	CardInstances.add(state, HUMAN, GameIds.CARD_TROPHY_SALVAGE)
	var payload: Dictionary = _payload(HUMAN, BOT, SECOND, workshop)
	var before: Dictionary = state.duplicate(true)
	var preview: Dictionary = CombatEngine.get_combat_preview(state, payload)
	assert_true(preview["ok"])
	assert_eq(state, before)
	payload["targets"][1]["target_id"] = BOT
	assert_false(CombatEngine.resolve_attack(state, payload)["ok"])
	assert_eq(state, before)
	payload = _payload(HUMAN, BOT, SECOND, workshop)
	var result: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(TestPlayers.find(result["state"], HUMAN)["nal"], TestPlayers.find(state, HUMAN)["nal"] + 10)
	assert_eq(TestPlayers.find(result["state"], SECOND)["vp"], 0)
	assert_false(TestPlayers.find(result["state"], SECOND)["skip_next_action"])
	assert_eq(TestPlayers.find(result["state"], HUMAN)["hand"].count(GameIds.CARD_GRAND_HEIST), 0)
	assert_eq(result["state"]["faction_effects"]["players"][HUMAN]["salvage_discount"], 4)
	assert_eq(result["state"]["random"], state["random"])


func test_heist_depletes_cartel_without_cancelling_the_other_leg() -> void:
	var state: Dictionary = _state()
	var workshop: String = CardInstances.owned(state, SECOND, GameIds.CARD_WORKSHOP)[0]["instance_id"]
	TestPlayers.find(state, SECOND)["defense"]["cartel_state"] = DefenseStates.ACTIVE
	CardInstances.add(state, SECOND, GameIds.CARD_CARTEL)
	var result: Dictionary = CombatEngine.resolve_attack(state, _payload(HUMAN, BOT, SECOND, workshop))
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(TestPlayers.find(result["state"], BOT)["nal"], 12)
	assert_eq(TestPlayers.find(result["state"], SECOND)["defense"]["cartel_state"], DefenseStates.DEPLETED)
	assert_false(CardInstances.find(result["state"], workshop).is_empty())


func test_heist_saves_second_leg_defense_and_consumes_only_one_card() -> void:
	var state: Dictionary = _state()
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_GRAND_HEIST]
	state["active_action_player_id"] = BOT
	var ambush: String = CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	var payload := {"attacker_id": BOT, "card_id": GameIds.CARD_GRAND_HEIST, "targets": [
		{"target_id": SECOND, "mode": AttackModes.STEAL_NAL},
		{"target_id": HUMAN, "mode": AttackModes.STEAL_NAL},
	]}
	var opened: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(opened["ok"], str(opened.get("error")))
	var pending: Dictionary = FactionRuntime.pending(opened["state"])
	assert_eq(pending["sequence"]["index"], 1)
	assert_true(pending["sequence"]["consumed"])
	assert_true(GameStateValidator.validate_game_state(opened["state"])["ok"])
	assert_eq(TestPlayers.find(opened["state"], BOT)["hand"].count(GameIds.CARD_GRAND_HEIST), 0)
	var defended: Dictionary = FactionDecision.respond(opened["state"], HUMAN, ambush)
	assert_true(defended["ok"], str(defended.get("error")))
	assert_true(FactionRuntime.pending(defended["state"]).is_empty())
	assert_eq(TestPlayers.find(defended["state"], BOT)["hand"].count(GameIds.CARD_GRAND_HEIST), 0)
	assert_eq(TestPlayers.find(defended["state"], HUMAN)["nal"], TestPlayers.find(state, HUMAN)["nal"] - 2)
	assert_eq(TestPlayers.find(defended["state"], SECOND)["nal"], 12)
	assert_eq(defended["state"]["random"], state["random"])


func test_heist_rejects_two_destructions_before_either_leg() -> void:
	var state: Dictionary = _state()
	TestPlayers.find(state, BOT)["status_buildings"]["stash"] = 1
	TestPlayers.find(state, BOT)["vp"] = 1
	var stash: String = CardInstances.add(state, BOT, GameIds.CARD_STASH, 1)
	var workshop: String = CardInstances.owned(state, SECOND, GameIds.CARD_WORKSHOP)[0]["instance_id"]
	var payload: Dictionary = _payload(HUMAN, BOT, SECOND, workshop)
	payload["targets"][0] = {"target_id": BOT, "mode": AttackModes.DESTROY_STASH, "target_instance_id": stash}
	var before: Dictionary = state.duplicate(true)
	assert_false(CombatEngine.get_combat_preview(state, payload)["ok"])
	assert_false(CombatEngine.resolve_attack(state, payload)["ok"])
	assert_eq(state, before)


func _state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("grand_heist")
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_GRAND_HEIST]
	TestPlayers.find(state, HUMAN)["nal"] = 20
	TestPlayers.find(state, BOT)["nal"] = 20
	TestPlayers.find(state, SECOND)["nal"] = 20
	TestPlayers.find(state, SECOND)["status_buildings"]["workshop"] = 1
	TestPlayers.find(state, SECOND)["vp"] = 2
	CardInstances.migrate(state)
	return state


func _payload(attacker: String, first: String, second: String, workshop: String) -> Dictionary:
	return {"attacker_id": attacker, "card_id": GameIds.CARD_GRAND_HEIST, "targets": [
		{"target_id": first, "mode": AttackModes.STEAL_NAL},
		{"target_id": second, "mode": AttackModes.DESTROY_WORKSHOP, "target_instance_id": workshop},
	]}
