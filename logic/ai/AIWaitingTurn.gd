class_name AIWaitingTurn


## Stores the completed probability draw while a human defense is pending.
static func suspend(
	state: Dictionary, player_id: String, profile: AIProfileDefinition,
	attack_roll: float, attacks: Array, log_entries: Array
) -> Dictionary:
	FactionRuntime.pending(state)["ai_turn"] = {
		"player_id": player_id, "profile_id": profile.id, "attack_roll": attack_roll,
		"attack_probability": profile.attack_probability, "auto_complete": false,
	}
	return {
		"ok": true, "error": ValidationErrors.OK, "pending": true, "state": state,
		"player_id": player_id, "profile_id": profile.id,
		"attack_roll": attack_roll, "attack_probability": profile.attack_probability,
		"attacks": attacks, "fallback_used": "", "log_entries": log_entries,
	}


## Continues the same AI turn without drawing its attack probability again.
static func resume(state: Dictionary, turn: Dictionary) -> Dictionary:
	var player_id: String = turn["player_id"]
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(turn["profile_id"])
	var war_count: int = AIActionLogic.war_cards_in_hand(state, player_id).size()
	var loop: Dictionary = AIBotController.run_attack_loop(state, player_id, profile, war_count)
	var working: Dictionary = loop["state"]
	if not FactionRuntime.pending(working).is_empty():
		var waiting: Dictionary = suspend(working, player_id, profile, turn["attack_roll"], loop["attacks"], loop["log_entries"])
		FactionRuntime.pending(working)["ai_turn"]["auto_complete"] = turn["auto_complete"]
		return waiting
	var fallback: Dictionary = {}
	if AIActionLogic.build_attack_options(working, player_id, profile)["options"].is_empty():
		fallback = AIFallbackLogic.apply_action_fallback(working, player_id, profile, {})
		working = fallback["state"]
		loop["attacks"].append_array(fallback["attacks"])
		loop["log_entries"].append_array(fallback["log_entries"])
	if not FactionRuntime.pending(working).is_empty():
		var waiting: Dictionary = suspend(working, player_id, profile, turn["attack_roll"], loop["attacks"], loop["log_entries"])
		FactionRuntime.pending(working)["ai_turn"]["auto_complete"] = turn["auto_complete"]
		return waiting
	var ended: Dictionary = GamePhaseController.end_action_for_player(working, player_id)
	if not ended["ok"]:
		return ended
	ended["log_entries"] = loop["log_entries"] + ended["log_entries"]
	ended["attacks"] = loop["attacks"]
	return ended

