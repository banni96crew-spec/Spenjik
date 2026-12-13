class_name FactionPurchaseRules

const STATUS_VP := {
	GameIds.CARD_SEIZED_WAREHOUSE: 2,
	GameIds.CARD_HOME_COURTYARD: 1,
	GameIds.CARD_DISTRICT_AUTHORITY: 2,
	GameIds.CARD_FUND_SIGN: 1,
	GameIds.CARD_CONTROLLING_STAKE: 2,
	GameIds.CARD_MEETING_HOUSE: 2,
	GameIds.CARD_APPARITION_DAY: 2,
}


## Checks faction-specific terms after the buyer's access and offer checks.
static func requirement_error(
	state: Dictionary, player: Dictionary, card: CardDefinition, target_instance_id: String = ""
) -> String:
	if not state.has("campaign_context") or card.faction_id.is_empty():
		return ValidationErrors.OK
	var player_id: String = player["id"]
	var participant: Dictionary = state["campaign_context"]["participants"][player_id]
	if card.requires_faction_membership and participant["faction_id"] != card.faction_id:
		return ValidationErrors.REQUIREMENT_NOT_MET
	match card.id:
		GameIds.CARD_FRONT_COMPANY:
			var target: Dictionary = CardInstances.find(state, target_instance_id)
			if target.is_empty() or target["owner_id"] != player_id:
				return ValidationErrors.REQUIREMENT_NOT_MET
			var target_card: CardDefinition = CardCatalog.get_by_id(target["card_id"])
			if target_card == null or target_card.type != CardTypes.ENGINE:
				return ValidationErrors.REQUIREMENT_NOT_MET
		GameIds.CARD_SEIZED_WAREHOUSE:
			var last_round: int = FactionMarket.owner(state, player_id)["last_successful_attack_round"]
			if last_round == 0 or last_round != state["round"] - 1:
				return ValidationErrors.REQUIREMENT_NOT_MET
	return ValidationErrors.OK


static func match_limit_reached(state: Dictionary, player_id: String, card: CardDefinition) -> bool:
	var personal: Dictionary = FactionMarket.owner(state, player_id)
	if personal.is_empty() or card.faction_id.is_empty():
		return false
	var bought: int = personal["purchased"].count(card.id)
	var owned: int = CardInstances.owned(state, player_id, card.id).size()
	return (
		(card.max_purchases_per_match > 0 and bought >= card.max_purchases_per_match)
		or (card.max_per_player > 0 and owned >= card.max_per_player)
	)


static func workshop_count(state: Dictionary, player: Dictionary) -> int:
	var count: int = player["status_buildings"]["workshop"]
	for id: String in [
		GameIds.CARD_SEIZED_WAREHOUSE, GameIds.CARD_DISTRICT_AUTHORITY,
		GameIds.CARD_CONTROLLING_STAKE, GameIds.CARD_MEETING_HOUSE,
	]:
		count += CardInstances.owned(state, player["id"], id).size()
	return count


## Registers the offer and places new tabletop cards. Existing destinations use the base resolver.
static func place(
	state: Dictionary, player: Dictionary, card: CardDefinition, target_instance_id: String = ""
) -> bool:
	var personal: Dictionary = FactionMarket.owner(state, player["id"])
	if personal.is_empty() or card.faction_id.is_empty():
		return false
	FactionMarket.consume(personal, card.id)
	if card.type == CardTypes.WAR or card.id == GameIds.CARD_LAUNDRY:
		return false
	var vp: int = int(STATUS_VP.get(card.id, 0))
	if card.id == GameIds.CARD_DISTRICT_AUTHORITY and protected_buildings(state, player) >= 2:
		vp += 1
	var instance_id: String = CardInstances.add(state, player["id"], card.id, vp)
	if card.id == GameIds.CARD_FRONT_COMPANY:
		CardInstances.find(state, instance_id)["attached_to"] = target_instance_id
	player["vp"] += vp
	return true


## Applies purchase-triggered income, using prices actually paid this market.
static func apply_purchase_income(state: Dictionary, player: Dictionary, card: CardDefinition, price: int) -> void:
	player["nal"] += purchase_income_bonus(state, player["id"], card.id, price)


## Returns the actual purchase-triggered bank payout before the purchase is logged.
static func purchase_income_bonus(state: Dictionary, player_id: String, card_id: String, price: int) -> int:
	if card_id == GameIds.CARD_MONEY_CHANGER or price < 5 or CardInstances.owned(state, player_id, GameIds.CARD_MONEY_CHANGER).is_empty():
		return 0
	var purchases: Array[Dictionary] = _purchases_this_market(state, player_id)
	for index: int in range(purchases.size() - 1, -1, -1):
		var purchase: Dictionary = purchases[index]
		if purchase["card_id"] == GameIds.CARD_MONEY_CHANGER: break
		if purchase["final_price"] >= 5: return 0
	return 1


static func price_modifiers(
	state: Dictionary, player_id: String, card: CardDefinition
) -> Array[Dictionary]:
	if not state.has("faction_market"):
		return []
	if card.type == CardTypes.ENGINE and not CardInstances.owned(
		state, player_id, GameIds.CARD_CONTROLLING_STAKE
	).is_empty():
		for purchase: Dictionary in _purchases_this_market(state, player_id):
			var bought: CardDefinition = CardCatalog.get_by_id(purchase["card_id"])
			if bought.type == CardTypes.ENGINE:
				return []
		return [_modifier(GameIds.CARD_CONTROLLING_STAKE, -1)]
	return []


static func fund_sign_price(state: Dictionary, player_id: String) -> int:
	for purchase: Dictionary in _purchases_this_market(state, player_id):
		if purchase["card_id"] != GameIds.CARD_FUND_SIGN and purchase["final_price"] >= 5:
			return 7
	return 9


static func protected_buildings(state: Dictionary, player: Dictionary) -> int:
	return BuildingProtection.protected_ids(state, player["id"]).size()


static func _modifier(card_id: String, delta: int) -> Dictionary:
	return {"id": card_id, "source": card_id, "delta": delta, "consume_on_success": false}


static func _purchases_this_market(state: Dictionary, player_id: String) -> Array[Dictionary]:
	var purchases: Array[Dictionary] = []
	for entry: Dictionary in state["combat_log"]:
		if (
			entry["round"] == state["round"] and entry["phase"] == PhaseIds.MARKET
			and entry["actor_id"] == player_id and entry["event_type"] == LogEventTypes.CARD_PURCHASED
			and not entry["details"].get("rebuild", false)
		):
			purchases.append(entry["details"])
	return purchases

