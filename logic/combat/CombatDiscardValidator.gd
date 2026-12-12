class_name CombatDiscardValidator

static func validate(
	state: Dictionary,
	player_id: String,
	card_id: String
) -> Dictionary:
	if not FactionRuntime.pending(state).is_empty():
		return {"ok": false, "error": ValidationErrors.PHASE_NOT_READY}
	if state.get("current_phase") != PhaseIds.ACTION:
		return {"ok": false, "error": ValidationErrors.INVALID_PHASE}
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	if (
		player.is_empty()
		or state.get("active_action_player_id") != player_id
	):
		return {"ok": false, "error": ValidationErrors.INVALID_TARGET}
	var definition: CardDefinition = CardCatalog.get_by_id(card_id)
	if (
		definition == null
		or definition.type != CardTypes.WAR
		or not player["hand"].has(card_id)
	):
		return {
			"ok": false,
			"error": ValidationErrors.INVALID_ACTION_CARD,
		}
	return {"ok": true, "error": ValidationErrors.OK}


