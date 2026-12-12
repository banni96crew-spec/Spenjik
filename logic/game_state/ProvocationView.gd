class_name ProvocationView


## Returns only the human's own available defense instances and marks.
static func build(state: Dictionary, player_id: String) -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	if player.is_empty():
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	var sources: Array[Dictionary] = []
	var marks: Array[Dictionary] = []
	for instance: Dictionary in CardInstances.owned(state, player_id):
		var used: bool = ProvocationLogic.effects(state).any(func(effect: Dictionary) -> bool:
			return effect["source_instance_id"] == instance["instance_id"])
		var projected := {"instance_id": instance["instance_id"], "card_id": instance["card_id"],
			"title": CardCatalog.get_by_id(instance["card_id"]).title + " · " + instance["instance_id"]}
		if instance["card_id"] in ProvocationLogic.CARDS and not used:
			sources.append(projected)
		if instance["card_id"] in InstanceCombat.STASH_IDS + InstanceCombat.WORKSHOP_IDS:
			marks.append(projected)
	var error: String = ValidationErrors.OK
	if state["current_phase"] != PhaseIds.ACTION or state["active_action_player_id"] != player_id:
		error = ValidationErrors.INVALID_PHASE
	elif not FactionRuntime.pending(state).is_empty():
		error = ValidationErrors.PHASE_NOT_READY
	return {"ok": true, "error": error, "sources": sources, "marks": marks}
