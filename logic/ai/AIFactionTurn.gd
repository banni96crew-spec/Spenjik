class_name AIFactionTurn


## A faction turn has one attack roll; non-attack provocations are independent of it.
static func run(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Dictionary:
	var working: Dictionary = state.duplicate(true)
	var roll_value: float = -1.0
	var count: int = AIActionLogic.war_cards_in_hand(working, player_id).size()
	if count > 0:
		var roll: Dictionary = SeededRandom.next(working["random"], "ai_%s_attack_probability_round_%s" % [player_id, working["round"]])
		if not roll["ok"]: return _failure(state, roll["error"])
		working["random"] = roll["random"]
		roll_value = roll["value"]
	var sources: int = CardInstances.owned(working, player_id).size()
	for _index: int in sources:
		var choices: Array[Dictionary] = AIProvocationLogic.candidates(working, player_id, profile)
		var chosen: Dictionary = AIFactionPolicy.best(choices)
		if chosen.is_empty(): break
		var activated: Dictionary = AIProvocationLogic.execute(working, chosen)
		if not activated["ok"]: return _failure(state, activated["error"])
		working = activated["state"]
	var attacks: Array = []
	var fallback_used: String = ""
	if count > 0 and roll_value <= profile.attack_probability:
		var loop: Dictionary = AIBotController.run_attack_loop(working, player_id, profile, count)
		working = loop["state"]
		attacks = loop["attacks"]
		if not FactionRuntime.pending(working).is_empty():
			return AIWaitingTurn.suspend(working, player_id, profile, roll_value, attacks, working["combat_log"].slice(state["combat_log"].size()))
		if AIActionLogic.build_attack_options(working, player_id, profile)["options"].is_empty():
			var fallback: Dictionary = AIFallbackLogic.apply_action_fallback(working, player_id, profile, {})
			working = fallback["state"]
			attacks.append_array(fallback["attacks"])
			fallback_used = fallback["fallback_used"]
	if not FactionRuntime.pending(working).is_empty():
		return AIWaitingTurn.suspend(working, player_id, profile, roll_value, attacks, working["combat_log"].slice(state["combat_log"].size()))
	var ended: Dictionary = GamePhaseController.end_action_for_player(working, player_id)
	if not ended["ok"]: return _failure(state, ended["error"])
	return {"ok": true, "error": ValidationErrors.OK, "state": ended["state"], "player_id": player_id,
		"profile_id": profile.id, "attack_roll": roll_value, "attack_probability": profile.attack_probability,
		"attacks": attacks, "fallback_used": fallback_used, "log_entries": ended["state"]["combat_log"].slice(state["combat_log"].size())}


static func _failure(state: Dictionary, error: String) -> Dictionary:
	return {"ok": false, "error": error, "state": state, "attacks": [], "log_entries": []}
