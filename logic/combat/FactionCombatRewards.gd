class_name FactionCombatRewards


static func successful(effect: Dictionary) -> bool:
	return (
		effect["stolen_nal"] > 0 or not effect["destroyed_status_card_id"].is_empty()
		or not effect["destroyed_engine_card_id"].is_empty()
	)


## Applies rewards using the actual unblocked result, once per source and round.
static func apply(state: Dictionary, payload: Dictionary, effect: Dictionary) -> void:
	if not successful(effect):
		return
	var player_id: String = payload["attacker_id"]
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	for fence: Dictionary in CardInstances.owned(state, player_id, GameIds.CARD_STOLEN_GOODS_FENCE):
		FactionRuntime.ensure(state)
		var flags: Dictionary = FactionRuntime.instance_state(state, fence["instance_id"])
		if flags["used_round"] != state["round"]:
			flags["used_round"] = state["round"]
			player["nal"] += 2
			effect["nal_gain"] += 2
	if not CardInstances.owned(state, player_id, GameIds.CARD_TROPHY_SALVAGE).is_empty():
		FactionRuntime.ensure(state)
		var flags: Dictionary = state["faction_effects"]["players"][player_id]
		var destroyed: bool = not effect["destroyed_status_card_id"].is_empty() or not effect["destroyed_engine_card_id"].is_empty()
		var discount: int = 4 if destroyed else 2
		if flags["salvage_round"] != state["round"] + 1:
			flags["salvage_discount"] = 0
		flags["salvage_round"] = state["round"] + 1
		flags["salvage_discount"] = maxi(flags["salvage_discount"], discount)


static func preview_bonus(state: Dictionary, payload: Dictionary, effect: Dictionary) -> int:
	if not successful(effect):
		return 0
	var bonus: int = 0
	for fence: Dictionary in CardInstances.owned(state, payload["attacker_id"], GameIds.CARD_STOLEN_GOODS_FENCE):
		if FactionRuntime.instance_state(state, fence["instance_id"]).get("used_round", 0) != state["round"]:
			bonus += 2
	return bonus


static func price_modifiers(state: Dictionary, player_id: String, card: CardDefinition) -> Array[Dictionary]:
	if card.type != CardTypes.STATUS:
		return []
	var flags: Dictionary = state.get("faction_effects", {}).get("players", {}).get(player_id, {})
	if flags.get("salvage_round", 0) != state["round"] or flags.get("salvage_discount", 0) <= 0:
		return []
	return [{
		"id": GameIds.CARD_TROPHY_SALVAGE, "source": "faction",
		"delta": -int(flags["salvage_discount"]), "consume_on_success": true,
	}]


static func after_purchase(state: Dictionary, player_id: String, modifiers: Array) -> void:
	for modifier: Dictionary in modifiers:
		if modifier.get("id") == GameIds.CARD_TROPHY_SALVAGE:
			state["faction_effects"]["players"][player_id]["salvage_discount"] = 0
