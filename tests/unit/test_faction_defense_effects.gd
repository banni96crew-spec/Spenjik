extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func test_cartel_precedes_lookout_and_the_first_home_protection_is_free() -> void:
	var state: Dictionary = _state(GameIds.CARD_BRUISER)
	var home: String = CardInstances.add(state, HUMAN, GameIds.CARD_HOME_COURTYARD, 1)
	var lookout: String = CardInstances.add(state, HUMAN, GameIds.CARD_LOOKOUT)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["nal"] = 0
	human["vp"] = 1
	human["defense"]["cartel_state"] = DefenseStates.ACTIVE
	CardInstances.add(state, HUMAN, GameIds.CARD_CARTEL)
	var attack: Dictionary = _attack(GameIds.CARD_BRUISER, home)
	var blocked: Dictionary = CombatEngine.resolve_attack(state, attack)
	assert_true(blocked["ok"], str(blocked.get("error")))
	assert_true(blocked["blocked"])
	assert_false(CardInstances.find(blocked["state"], lookout).is_empty())
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["defense"]["cartel_state"], DefenseStates.ACTIVE)
	state = blocked["state"]
	TestPlayers.find(state, HUMAN)["defense"]["cartel_state"] = DefenseStates.DEPLETED
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_BRUISER)
	var waiting: Dictionary = CombatEngine.resolve_attack(state, attack)
	assert_true(waiting["ok"])
	assert_eq(FactionRuntime.pending(waiting["state"])["options"][0]["cost"], 0)
	blocked = FactionDecision.respond(waiting["state"], HUMAN, lookout)
	assert_true(blocked["ok"], str(blocked.get("error")))
	assert_true(blocked["blocked"])
	assert_true(FactionRuntime.instance_state(blocked["state"], home)["home_free_used"])
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["nal"], 0)
	state = blocked["state"]
	var next: String = CardInstances.add(state, HUMAN, GameIds.CARD_LOOKOUT)
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_BRUISER)
	assert_true(FactionDefense.options(state, AttackValidator.normalize_payload(attack)).is_empty())
	TestPlayers.find(state, HUMAN)["nal"] = 1
	waiting = CombatEngine.resolve_attack(state, attack)
	blocked = FactionDecision.respond(waiting["state"], HUMAN, next)
	assert_true(blocked["ok"])
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["nal"], 0)


func test_authority_reconciles_protection_without_accumulating_bonus() -> void:
	var state: Dictionary = _state(GameIds.CARD_THUG)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["status_buildings"]["stash"] = 2
	for _i: int in range(2):
		CardInstances.add(state, HUMAN, GameIds.CARD_STASH, 1)
	var authority: String = CardInstances.add(state, HUMAN, GameIds.CARD_DISTRICT_AUTHORITY, 2)
	human["vp"] = 4
	human["defense"]["cartel_state"] = DefenseStates.ACTIVE
	CardInstances.add(state, HUMAN, GameIds.CARD_CARTEL)
	FactionAuthority.refresh(state)
	assert_eq(human["vp"], 5)
	assert_eq(CardInstances.find(state, authority)["vp"], 3)
	FactionAuthority.refresh(state)
	assert_eq(human["vp"], 5)
	human["defense"]["cartel_state"] = DefenseStates.DEPLETED
	FactionAuthority.refresh(state)
	assert_eq(human["vp"], 4)
	human["defense"]["cartel_state"] = DefenseStates.ACTIVE
	FactionAuthority.refresh(state)
	assert_eq(human["vp"], 5)
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func test_chain_requires_both_cards_and_preserves_the_exact_fanatic_building() -> void:
	var state: Dictionary = _state(GameIds.CARD_EXCOMMUNICATION)
	var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	var chain: String = CardInstances.add(state, HUMAN, GameIds.CARD_HUMAN_CHAIN)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_THUG]
	var waiting: Dictionary = CombatEngine.resolve_attack(state, _attack(GameIds.CARD_EXCOMMUNICATION, portrait))
	assert_true(waiting["ok"])
	var before: Dictionary = waiting["state"].duplicate(true)
	assert_false(FactionDecision.respond(waiting["state"], HUMAN, chain)["ok"])
	assert_eq(waiting["state"], before)
	var blocked: Dictionary = FactionDecision.respond(waiting["state"], HUMAN, chain, GameIds.CARD_THUG)
	assert_true(blocked["ok"], str(blocked.get("error")))
	assert_true(blocked["blocked"])
	assert_false(CardInstances.find(blocked["state"], portrait).is_empty())
	assert_true(CardInstances.find(blocked["state"], chain).is_empty())
	assert_eq(TestPlayers.find(blocked["state"], HUMAN)["hand"], [])
	assert_eq(TestPlayers.find(blocked["state"], BOT)["hand"], [])
	assert_eq(blocked["state"]["combat_log"][-2]["event_type"], LogEventTypes.ATTACK_BLOCKED)


func test_barricade_charge_survives_protected_money_then_precedes_ambush() -> void:
	var state: Dictionary = _state(GameIds.CARD_BRUISER)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["nal"] = 4
	human["engine"]["accountants"] = 1
	CardInstances.add(state, HUMAN, GameIds.CARD_ACCOUNTANT)
	var barricade: String = CardInstances.add(state, HUMAN, GameIds.CARD_BARRICADE)
	var ambush: String = CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	var payload := {"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_BRUISER, "mode": AttackModes.STEAL_NAL}
	var no_theft: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(no_theft["ok"])
	assert_eq(FactionRuntime.instance_state(no_theft["state"], barricade).get("used_round", 0), 0)
	state = no_theft["state"]
	TestPlayers.find(state, HUMAN)["nal"] = 12
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_BRUISER)
	FactionRuntime.ensure(state)
	state["faction_effects"]["players"][HUMAN]["last_success_round"] = 1
	var waiting: Dictionary = CombatEngine.resolve_attack(state, payload)
	var defended: Dictionary = FactionDecision.respond(waiting["state"], HUMAN, ambush)
	assert_true(defended["ok"], str(defended.get("error")))
	assert_eq(defended["effect_result"]["stolen_nal"], 0)
	assert_eq(TestPlayers.find(defended["state"], HUMAN)["nal"], 14)
	assert_eq(FactionRuntime.instance_state(defended["state"], barricade)["used_round"], 1)


func _state(card: String) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("faction_defenses")
	TestPlayers.find(state, BOT)["hand"] = [card]
	state["active_action_player_id"] = BOT
	CardInstances.migrate(state)
	return state


func _attack(card: String, instance: String) -> Dictionary:
	return {"attacker_id": BOT, "target_id": HUMAN, "card_id": card,
		"mode": AttackModes.DESTROY_STASH, "target_instance_id": instance}
