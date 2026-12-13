class_name HoldingDecision


## Lets the owner remember one destroyed economy card per round.
static func offer(state: Dictionary, payload: Dictionary, effect: Dictionary, blocked: bool) -> void:
	if blocked or payload["target_id"] != GameIds.PLAYER_HUMAN:
		return
	var destroyed: String = effect["destroyed_engine_card_id"]
	if destroyed.is_empty() or CardInstances.owned(state, payload["target_id"], GameIds.CARD_SHELL_HOLDING).is_empty():
		return
	FactionRuntime.ensure(state)
	var owner: String = payload["target_id"]
	if state["faction_effects"]["players"][owner]["holding_selected_round"] == state["round"]:
		return
	state["faction_effects"]["pending"] = {
		"kind": "holding", "player_id": owner,
		"payload": {
			"card_id": destroyed, "round": state["round"], "log_id": state["combat_log"][-1]["id"],
			"attacker_id": payload["attacker_id"],
		},
		"options": [{"instance_id": "remember", "card_id": destroyed, "cost": 0, "discard_required": false}],
		"ai_turn": {},
	}


static func is_valid(state: Dictionary, decision: Dictionary) -> bool:
	if decision["player_id"] != GameIds.PLAYER_HUMAN:
		return false
	var payload: Dictionary = decision["payload"]
	if not StateShapeValidator.exact_keys(payload, ["card_id", "round", "log_id", "attacker_id"], "holding_choice")["ok"]:
		return false
	if decision["options"] != [{"instance_id": "remember", "card_id": payload["card_id"], "cost": 0, "discard_required": false}]:
		return false
	if state["faction_effects"]["players"][decision["player_id"]]["holding_selected_round"] == state["round"]:
		return false
	if payload.get("round") != state["round"]:
		return false
	var card: CardDefinition = CardCatalog.get_by_id(str(payload.get("card_id", "")))
	if card == null or card.type != CardTypes.ENGINE:
		return false
	if CardInstances.owned(state, decision["player_id"], GameIds.CARD_SHELL_HOLDING).is_empty():
		return false
	for entry: Dictionary in state["combat_log"]:
		if entry["id"] == payload.get("log_id"):
			return (
				entry["event_type"] == LogEventTypes.ATTACK_EXECUTED
				and entry["target_id"] == decision["player_id"]
				and entry["actor_id"] == payload["attacker_id"]
				and entry["round"] == state["round"]
				and entry["details"].get("engine_target_card_id") == card.id
			)
	return false


static func respond(state: Dictionary, player_id: String, choice_id: String) -> Dictionary:
	if choice_id not in ["", "remember"]:
		return CombatResult.failure(state, ValidationErrors.INVALID_TARGET)
	var decision: Dictionary = FactionRuntime.pending(state)
	var candidate: Dictionary = state.duplicate(true)
	candidate["faction_effects"]["pending"] = {}
	if choice_id == "remember":
		var flags: Dictionary = candidate["faction_effects"]["players"][player_id]
		flags["holding"] = {
			"card_id": decision["payload"]["card_id"], "market_round": state["round"] + 1,
		}
		flags["holding_selected_round"] = state["round"]
	var entry: Dictionary = FactionEffectLog.append(candidate, player_id, GameIds.CARD_SHELL_HOLDING,
		"holding_choice", {"choice_id": choice_id, "card_id": decision["payload"]["card_id"]})
	return {"ok": true, "error": ValidationErrors.OK, "state": candidate, "log_entries": [entry]}


## Records the same right for a bot, without opening a human-only decision window.
static func remember_destroyed(state: Dictionary, payload: Dictionary, effect: Dictionary) -> Dictionary:
	var owner: String = payload["target_id"]
	var card_id: String = str(effect["destroyed_engine_card_id"])
	if card_id.is_empty() or CardInstances.owned(state, owner, GameIds.CARD_SHELL_HOLDING).is_empty(): return state
	var working: Dictionary = state.duplicate(true)
	FactionRuntime.ensure(working)
	var flags: Dictionary = working["faction_effects"]["players"][owner]
	if flags["holding_selected_round"] == state["round"]: return state
	flags["holding"] = {"card_id": card_id, "market_round": state["round"] + 1}
	flags["holding_selected_round"] = state["round"]
	FactionEffectLog.append(working, owner, GameIds.CARD_SHELL_HOLDING, "holding_choice", {"choice_id": "remember", "card_id": card_id})
	return working
