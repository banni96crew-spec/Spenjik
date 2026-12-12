class_name FactionDecision


## Saves the normalized attack before a human defender chooses.
static func open(state: Dictionary, payload: Dictionary, options: Array[Dictionary]) -> Dictionary:
	var candidate: Dictionary = state.duplicate(true)
	FactionRuntime.ensure(candidate)
	candidate["faction_effects"]["pending"] = {
		"kind": "defense", "player_id": payload["target_id"],
		"payload": payload.duplicate(true), "options": options.duplicate(true), "ai_turn": {},
	}
	var result: Dictionary = CombatResult.failure(candidate, ValidationErrors.OK)
	result.merge({
		"ok": true, "pending": true, "attacker_id": payload["attacker_id"],
		"target_id": payload["target_id"], "card_id": payload["card_id"],
		"mode": payload["mode"], "modifiers": payload["modifiers"].duplicate(),
	}, true)
	return result


static func is_valid(state: Dictionary, decision: Dictionary) -> bool:
	var keys: Array[String] = ["kind", "player_id", "payload", "options", "ai_turn"]
	if decision.has("sequence"):
		keys.append("sequence")
	if not StateShapeValidator.exact_keys(decision, keys, "pending_decision")["ok"]:
		return false
	if decision["player_id"] != GameIds.PLAYER_HUMAN:
		return false
	if typeof(decision["payload"]) != TYPE_DICTIONARY or typeof(decision["options"]) != TYPE_ARRAY:
		return false
	if typeof(decision["ai_turn"]) != TYPE_DICTIONARY:
		return false
	var turn: Dictionary = decision["ai_turn"]
	if not turn.is_empty():
		var turn_keys: Array[String] = ["player_id", "profile_id", "attack_roll", "attack_probability", "auto_complete"]
		if not StateShapeValidator.exact_keys(turn, turn_keys, "waiting_ai")["ok"]:
			return false
		if turn["player_id"] != decision["payload"].get("attacker_id") or not GameIds.AI_PLAYER_IDS.has(turn["player_id"]):
			return false
		if not AIProfileIds.ALL.has(turn["profile_id"]) or typeof(turn["auto_complete"]) != TYPE_BOOL:
			return false
		if typeof(turn["attack_roll"]) != TYPE_FLOAT or typeof(turn["attack_probability"]) != TYPE_FLOAT:
			return false
	if decision.has("sequence") and decision["kind"] != "defense":
		return false
	if decision["kind"] == "ritual":
		return RitualDecision.is_valid(state, decision)
	if decision["kind"] == "holding":
		return HoldingDecision.is_valid(state, decision)
	if decision["kind"] != "defense":
		return false
	var payload: Dictionary = decision["payload"]
	var valid_attack: bool = GrandHeistLogic.valid_sequence(state, decision) if decision.has("sequence") else AttackValidator.validate_attack(state, payload)["ok"]
	return (
		payload.get("target_id") == decision["player_id"]
		and valid_attack
		and decision["options"] == FactionDefense.options(state, payload)
		and not decision["options"].is_empty()
	)


## Resolves a saved choice or refusal against the same attack.
static func respond(
	state: Dictionary, player_id: String, instance_id: String = "", discard_card_id: String = ""
) -> Dictionary:
	var validation: Dictionary = GameStateValidator.validate_game_state(state)
	if not validation["ok"]:
		return CombatResult.failure(state, validation["error"])
	var pending: Dictionary = FactionRuntime.pending(state)
	if pending.is_empty() or pending["player_id"] != player_id:
		return CombatResult.failure(state, ValidationErrors.INVALID_PLAYER_ID)
	if pending["kind"] == "ritual":
		var ritual: Dictionary = RitualDecision.respond(state, player_id, instance_id)
		return ritual if ritual["ok"] else CombatResult.failure(state, ritual["error"])
	var result: Dictionary
	if pending["kind"] == "holding":
		result = HoldingDecision.respond(state, player_id, instance_id)
	else:
		var candidate: Dictionary = state.duplicate(true)
		candidate["faction_effects"]["pending"] = {}
		var choice := {"instance_id": instance_id, "discard_card_id": discard_card_id}
		var consume: bool = not pending.get("sequence", {}).get("consumed", false)
		result = CombatEngine.resolve_immediate(candidate, pending["payload"], choice, consume)
		if result["ok"]:
			FactionEffectLog.append(result["state"], player_id, "", "defense_choice", choice)
			if pending.has("sequence"):
				var continued: Dictionary = GrandHeistLogic.continue_after_decision(result["state"], pending["sequence"])
				if not continued["ok"]:
					return CombatResult.failure(state, continued["error"])
				result["state"] = continued["state"]
	if not result["ok"]:
		return CombatResult.failure(state, result["error"])
	if not FactionRuntime.pending(result["state"]).is_empty():
		FactionRuntime.pending(result["state"])["ai_turn"] = pending["ai_turn"].duplicate(true)
	elif not pending["ai_turn"].is_empty():
		var continued: Dictionary = AIPhaseCoordinator.resume_waiting_action(result["state"], pending["ai_turn"])
		if not continued["ok"]:
			return CombatResult.failure(state, continued["error"])
		result["state"] = continued["state"]
	result["log_entries"] = result["state"]["combat_log"].slice(state["combat_log"].size())
	return result


static func view(state: Dictionary) -> Dictionary:
	var pending: Dictionary = FactionRuntime.pending(state)
	if pending.is_empty():
		return {"ok": true, "error": ValidationErrors.OK, "decision": {}}
	return {
		"ok": true, "error": ValidationErrors.OK,
		"decision": {
			"kind": pending["kind"], "player_id": pending["player_id"],
			"options": pending["options"].duplicate(true),
			"discard_card_ids": AttackValidator.find_player(state, pending["player_id"])["hand"].duplicate(),
		},
	}

