class_name AISkippedHumanFlow


## A consumed human skip leaves the remaining Action with the phase owner.
static func finish(market_result: Dictionary) -> Dictionary:
	var state: Dictionary = market_result["state"]
	var ai: Dictionary = AIPhaseCoordinator.run_all_actions(state)
	if not ai["ok"]: return ai
	var result: Dictionary = market_result.duplicate(true)
	result["state"] = ai["state"]
	result["log_entries"].append_array(ai["log_entries"])
	if not FactionRuntime.pending(ai["state"]).is_empty(): return result
	var advanced: Dictionary = GamePhaseController.advance_phase(ai["state"])
	if not advanced["ok"]: return advanced
	result["state"] = advanced["state"]
	result["log_entries"].append_array(advanced["log_entries"])
	return result
