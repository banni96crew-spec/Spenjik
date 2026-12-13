class_name RitualDecision


## Opens the catalog-defined immediate ritual after a successful faction attack.
static func offer(state: Dictionary, payload: Dictionary, effect: Dictionary, blocked: bool) -> void:
	if blocked or payload["attacker_id"] != GameIds.PLAYER_HUMAN:
		return
	var source: String = payload["card_id"]
	var choices: Array[Dictionary] = eligible_options(state, payload, effect, blocked)
	if choices.is_empty(): return
	FactionRuntime.ensure(state)
	state["faction_effects"]["pending"] = {
		"kind": "ritual", "player_id": payload["attacker_id"],
		"payload": {"source_card_id": source}, "options": choices, "ai_turn": {},
	}


static func is_valid(state: Dictionary, decision: Dictionary) -> bool:
	if decision["player_id"] != GameIds.PLAYER_HUMAN or typeof(decision["payload"]) != TYPE_DICTIONARY:
		return false
	var source: Variant = decision["payload"].get("source_card_id")
	if source not in [GameIds.CARD_ACCUSER, GameIds.CARD_EXCOMMUNICATION]:
		return false
	var expected: Array[Dictionary] = RitualLogic.available(state, decision["player_id"], source)
	expected = expected.filter(func(choice: Dictionary) -> bool: return choice["error"] == ValidationErrors.OK)
	return not expected.is_empty() and decision["options"] == expected and decision["ai_turn"].is_empty()


static func respond(state: Dictionary, player_id: String, instance_id: String) -> Dictionary:
	var decision: Dictionary = FactionRuntime.pending(state)
	var candidate: Dictionary = state.duplicate(true)
	candidate["faction_effects"]["pending"] = {}
	if instance_id.is_empty():
		var entry: Dictionary = FactionEffectLog.append(
			candidate, player_id, decision["payload"]["source_card_id"], "ritual_declined", {}
		)
		return {"ok": true, "error": ValidationErrors.OK, "state": candidate, "log_entries": [entry]}
	return RitualLogic.perform(candidate, player_id, instance_id, decision["payload"]["source_card_id"])


static func eligible_options(state: Dictionary, payload: Dictionary, effect: Dictionary, blocked: bool) -> Array[Dictionary]:
	if blocked: return []
	var source: String = payload["card_id"]
	if source == GameIds.CARD_ACCUSER:
		if effect["stolen_nal"] != 2:
			return []
	elif source == GameIds.CARD_EXCOMMUNICATION:
		if effect["destroyed_status_card_id"].is_empty():
			return []
	else:
		return []
	var choices: Array[Dictionary] = RitualLogic.available(state, payload["attacker_id"], source)
	choices = choices.filter(func(choice: Dictionary) -> bool: return choice["error"] == ValidationErrors.OK)
	return choices
