class_name FactionEffectLog


## Appends a deterministic card-effect decision to the existing match journal.
static func append(
	state: Dictionary, player_id: String, card_id: String, effect_id: String, payload: Dictionary
) -> Dictionary:
	var entry: Dictionary = GameStateFactory.create_combat_log_entry(
		LogEventTypes.CARD_EFFECT_RESOLVED, {
			"id": "log_%06d" % (state["combat_log"].size() + 1),
			"round": state["round"], "phase": state["current_phase"],
			"actor_id": player_id, "card_id": card_id,
			"summary": LogEventTypes.CARD_EFFECT_RESOLVED,
			"details": {"effect_id": effect_id, "payload": payload.duplicate(true)},
		}
	)
	state["combat_log"].append(entry)
	return entry
