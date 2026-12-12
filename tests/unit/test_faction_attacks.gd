extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func test_raider_bonus_requires_actual_theft_and_an_empty_wallet() -> void:
	var state: Dictionary = _state(GameIds.CARD_RAIDER)
	TestPlayers.find(state, BOT)["nal"] = 3
	var result: Dictionary = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_RAIDER))
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(result["effect_result"]["stolen_nal"], 3)
	assert_eq(result["effect_result"]["nal_gain"], 5)
	assert_eq(TestPlayers.find(result["state"], BOT)["nal"], 0)
	TestPlayers.find(state, BOT)["nal"] = 0
	result = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_RAIDER))
	assert_eq(result["effect_result"]["nal_gain"], 0)
	TestPlayers.find(state, BOT)["defense"]["cops_active"] = true
	CardInstances.add(state, BOT, GameIds.CARD_COPS)
	result = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_RAIDER))
	assert_true(result["blocked"])
	assert_eq(result["blocker"], GameIds.CARD_COPS)


func test_barricade_is_automatic_once_per_round_and_preview_is_pure() -> void:
	var state: Dictionary = _state(GameIds.CARD_THUG)
	var barricade: String = CardInstances.add(state, BOT, GameIds.CARD_BARRICADE)
	var before: Dictionary = state.duplicate(true)
	var preview: Dictionary = CombatEngine.get_combat_preview(state, _payload(GameIds.CARD_THUG))
	assert_eq(preview["stealable_nal"], 3)
	assert_eq(state, before)
	var first: Dictionary = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_THUG))
	assert_eq(first["effect_result"]["stolen_nal"], 3)
	assert_eq(FactionRuntime.instance_state(first["state"], barricade)["used_round"], 1)
	state = first["state"]
	TestPlayers.find(state, HUMAN)["hand"].append(GameIds.CARD_THUG)
	var second: Dictionary = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_THUG))
	assert_eq(second["effect_result"]["stolen_nal"], 6)


func test_invoice_counts_other_actual_purchases_and_accuser_requires_vp_lead() -> void:
	var state: Dictionary = _state(GameIds.CARD_FAKE_INVOICE)
	TestPlayers.find(state, HUMAN)["purchased_this_round"] = [GameIds.CARD_FAKE_INVOICE, GameIds.CARD_STASH]
	var result: Dictionary = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_FAKE_INVOICE))
	assert_eq(result["effect_result"]["stolen_nal"], 3)
	state = _state(GameIds.CARD_ACCUSER)
	assert_false(CombatEngine.resolve_attack(state, _payload(GameIds.CARD_ACCUSER))["ok"])
	TestPlayers.find(state, BOT)["vp"] = 1
	result = CombatEngine.resolve_attack(state, _payload(GameIds.CARD_ACCUSER))
	assert_true(result["ok"])
	assert_eq(result["effect_result"]["stolen_nal"], 2)


func test_garage_talk_counts_a_recent_blocked_attack_and_expires_after_one_round() -> void:
	var state: Dictionary = _state(GameIds.CARD_GARAGE_TALK)
	TestPlayers.find(state, HUMAN)["defense"]["cops_active"] = true
	CardInstances.add(state, HUMAN, GameIds.CARD_COPS)
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_THUG]
	state["active_action_player_id"] = BOT
	var blocked: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_THUG,
	})
	assert_true(blocked["blocked"])
	state = blocked["state"]
	state["active_action_player_id"] = HUMAN
	assert_eq(CombatEngine.get_combat_preview(state, _payload(GameIds.CARD_GARAGE_TALK))["max_steal"], 4)
	state["round"] = 2
	state["market"]["round"] = 2
	assert_eq(CombatEngine.get_combat_preview(state, _payload(GameIds.CARD_GARAGE_TALK))["max_steal"], 4)
	state["round"] = 3
	state["market"]["round"] = 3
	assert_eq(CombatEngine.get_combat_preview(state, _payload(GameIds.CARD_GARAGE_TALK))["max_steal"], 2)


func _state(card_id: String) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("faction_attack")
	TestPlayers.find(state, HUMAN)["hand"].append(card_id)
	TestPlayers.find(state, BOT)["nal"] = 20
	CardInstances.migrate(state)
	return state


func _payload(card_id: String) -> Dictionary:
	return {"attacker_id": HUMAN, "target_id": BOT, "card_id": card_id}
