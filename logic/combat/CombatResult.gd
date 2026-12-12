class_name CombatResult


static func failure(state: Dictionary, error: String) -> Dictionary:
	return {
		"ok": false, "error": error, "attacker_id": "", "target_id": "",
		"card_id": "", "mode": "", "modifiers": [], "engine_target_card_id": "",
		"blocked": false, "blocker": "", "success": false, "effect_result": {},
		"cards_consumed": [], "contract_results": [], "contact_results": [],
		"contract_hook_events": [], "contact_hook_events": [],
		"resolved_attack_event": {}, "log_entries": [], "state": state,
	}
