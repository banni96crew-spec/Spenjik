class_name AIFactionPolicy


static func faction(state: Dictionary, player_id: String) -> String:
	return str(state.get("campaign_context", {}).get("participants", {}).get(player_id, {}).get("faction_id", ""))


static func enabled(state: Dictionary, player_id: String) -> bool:
	return GameIds.AI_PLAYER_IDS.has(player_id) and FactionIds.ALL.has(faction(state, player_id))


## Faction ordering is separate from immutable profile scores and card rules.
static func rank(state: Dictionary, player_id: String, operation: String, card_id: String) -> int:
	var card: CardDefinition = CardCatalog.get_by_id(card_id)
	match faction(state, player_id):
		FactionIds.RAIDERS:
			if operation == "attack": return 0
			if card.type == CardTypes.WAR: return 1
			if card.type == CardTypes.ENGINE: return 2
			if card.type == CardTypes.DEFENSE: return 3
			return 4
		FactionIds.BROTHERS:
			if operation == "provoke": return 1
			if card.type == CardTypes.DEFENSE: return 2
			if card.type == CardTypes.ENGINE: return 3
			if card.type == CardTypes.STATUS: return 4
			return 5
		FactionIds.ECONOMISTS:
			if operation == "exchange": return 0
			if operation == "holding" or card.type == CardTypes.ENGINE: return 1
			if card.type == CardTypes.STATUS: return 2
			if card.type == CardTypes.DEFENSE: return 3
			return 4
		FactionIds.FANATICS:
			if operation == "ritual": return 0
			if card.type == CardTypes.DEFENSE:
				for instance: Dictionary in CardInstances.owned(state, player_id):
					if FactionRuntime.instance_state(state, instance["instance_id"]).get("consecrated", false): return 1
				return 4
			if card.type == CardTypes.STATUS or card_id == GameIds.CARD_DONATION_CUP: return 2
			if operation == "attack" or card.type == CardTypes.WAR: return 3
	return 4


static func candidate(
	state: Dictionary, player_id: String, profile: AIProfileDefinition,
	operation: String, card_id: String, price: int, vp: int = 0, nal: int = 0, suffix: String = ""
) -> Dictionary:
	var score: float = float(profile.purchase_scores.get(card_id, 0))
	score *= TurfLevelLogic.get_ai_war_purchase_weight_multiplier(state, CardCatalog.get_by_id(card_id))
	return {"operation": operation, "card_id": card_id, "player_id": player_id,
		"priority": rank(state, player_id, operation, card_id), "expected_vp": vp,
		"expected_nal": nal, "price": price, "base_score": int(profile.purchase_scores.get(card_id, 0)),
		"final_score": score, "stable_key": card_id + ":" + suffix,
		"reserve_after_purchase": AttackValidator.find_player(state, player_id)["nal"] - price}


## Every non-random faction tie ends in stable identifiers.
static func before(left: Dictionary, right: Dictionary) -> bool:
	for field: String in ["priority", "expected_vp", "expected_nal", "price", "final_score"]:
		if left[field] != right[field]:
			return left[field] < right[field] if field in ["priority", "price"] else left[field] > right[field]
	return str(left["stable_key"]) < str(right["stable_key"])


static func best(candidates: Array[Dictionary]) -> Dictionary:
	if candidates.is_empty(): return {}
	var ordered: Array[Dictionary] = candidates.duplicate()
	ordered.sort_custom(before)
	return ordered[0]


static func purchase_vp(card_id: String) -> int:
	return int(CardInstances.BASE_VP.get(card_id, FactionPurchaseRules.STATUS_VP.get(card_id, 0)))
