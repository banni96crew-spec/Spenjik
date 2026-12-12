class_name BuildingProtection


## Lists concrete status copies with at least one currently usable protection.
static func protected_ids(state: Dictionary, player_id: String) -> Array[String]:
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	var protected: Array[String] = []
	if player.is_empty():
		return protected
	var cartel: bool = player["defense"]["cartel_state"] == DefenseStates.ACTIVE
	var lookout: bool = not CardInstances.owned(state, player_id, GameIds.CARD_LOOKOUT).is_empty()
	var chain: bool = not CardInstances.owned(state, player_id, GameIds.CARD_HUMAN_CHAIN).is_empty() and not player["hand"].is_empty()
	for instance: Dictionary in CardInstances.owned(state, player_id):
		var id: String = instance["instance_id"]
		var stash: bool = instance["card_id"] in InstanceCombat.STASH_IDS
		var workshop: bool = instance["card_id"] in InstanceCombat.WORKSHOP_IDS
		var card: CardDefinition = CardCatalog.get_by_id(instance["card_id"])
		if card.type != CardTypes.STATUS:
			continue
		var free: bool = instance["card_id"] == GameIds.CARD_HOME_COURTYARD and not FactionRuntime.instance_state(state, id).get("home_free_used", false)
		var covered: bool = (cartel and (stash or workshop)) or (lookout and stash and (free or player["nal"] > 0)) or (chain and card.faction_id == FactionIds.FANATICS)
		for effect: Dictionary in ProvocationLogic.effects(state):
			if effect["owner_id"] == player_id and effect["blocks"] > 0 and effect["marks"].has(id) and effect["triggered"].size() < effect["opponents"].size():
				covered = true
		if covered:
			protected.append(id)
	return protected
