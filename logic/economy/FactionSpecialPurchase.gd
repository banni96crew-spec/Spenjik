class_name FactionSpecialPurchase


## Exchanges one live Exchange instance for a validated, atomic pair.
static func validate_exchange(
	state: Dictionary, player_id: String, instance_id: String,
	card_ids: Array, binding_targets: Dictionary = {}
) -> Dictionary:
	var validation: Dictionary = GameStateValidator.validate_game_state(state)
	if not validation["ok"]:
		return _failure(state, validation["error"])
	if state["current_phase"] != PhaseIds.MARKET or not FactionRuntime.pending(state).is_empty():
		return _failure(state, ValidationErrors.INVALID_PHASE)
	var instance: Dictionary = CardInstances.find(state, instance_id)
	if instance.is_empty() or instance["owner_id"] != player_id or instance["card_id"] != GameIds.CARD_SHADOW_EXCHANGE:
		return _failure(state, ValidationErrors.INVALID_TARGET)
	var purchased_round: int = _exchange_purchase_round(state, player_id)
	if purchased_round < 1 or purchased_round >= state["round"]:
		return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	if card_ids.size() != 2 or typeof(card_ids[0]) != TYPE_STRING or typeof(card_ids[1]) != TYPE_STRING:
		return _failure(state, ValidationErrors.INVALID_CARD_ID)
	if card_ids[0] == card_ids[1]:
		return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	var offered: Array = FactionMarket.offered_ids(state, player_id)
	if not offered.has(card_ids[0]) and not offered.has(card_ids[1]):
		return _failure(state, ValidationErrors.CARD_NOT_AVAILABLE_IN_MARKET)
	var total: int = 0
	for card_id: String in card_ids:
		var card: CardDefinition = CardCatalog.get_by_id(card_id)
		if card == null or card.requires_leader_victory():
			return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
		var checked: Dictionary = PurchaseValidator.validate_purchase(
			state, player_id, card_id, str(binding_targets.get(card_id, "")), false, 0, true
		)
		if not checked["ok"]:
			return _failure(state, checked["error"])
		total += checked["price_result"]["scaled_price"]
	if total > 22:
		return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	return {"ok": true, "error": ValidationErrors.OK, "threshold_price": total}


static func exchange(
	state: Dictionary, player_id: String, instance_id: String,
	card_ids: Array, binding_targets: Dictionary = {}
) -> Dictionary:
	var validation: Dictionary = validate_exchange(state, player_id, instance_id, card_ids, binding_targets)
	if not validation["ok"]:
		return validation
	var total: int = validation["threshold_price"]
	var candidate: Dictionary = state.duplicate(true)
	var start: int = candidate["combat_log"].size()
	for card_id: String in card_ids:
		var target: String = str(binding_targets.get(card_id, ""))
		var checked: Dictionary = PurchaseValidator.validate_purchase(candidate, player_id, card_id, target, false, 0, true)
		if not checked["ok"]:
			return _failure(state, checked["error"])
		var bought: Dictionary = PurchaseResolver.resolve_purchase(
			candidate, player_id, checked["definition"], checked["price_result"], target
		)
		if not bought["ok"]:
			return _failure(state, bought["error"])
		candidate = bought["state"]
	CardInstances.remove(candidate, instance_id)
	FactionEffectLog.append(candidate, player_id, GameIds.CARD_SHADOW_EXCHANGE,
		"exchange_pair", {"card_ids": card_ids, "threshold_price": total})
	return _validated(state, candidate, start)


## Buys the remembered destroyed economy card during its single next-market window.
static func buy_holding_copy(
	state: Dictionary, player_id: String, target_instance_id: String = ""
) -> Dictionary:
	var validation: Dictionary = GameStateValidator.validate_game_state(state)
	if not validation["ok"]:
		return _failure(state, validation["error"])
	var holding: Dictionary = state.get("faction_effects", {}).get("players", {}).get(player_id, {}).get("holding", {})
	if holding.is_empty() or holding["market_round"] != state["round"]:
		return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	if CardInstances.owned(state, player_id, GameIds.CARD_SHELL_HOLDING).is_empty():
		return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	var card_id: String = holding["card_id"]
	var checked: Dictionary = PurchaseValidator.validate_purchase(
		state, player_id, card_id, target_instance_id, false, 4
	)
	if not checked["ok"]:
		return _failure(state, checked["error"])
	var candidate: Dictionary = state.duplicate(true)
	var start: int = candidate["combat_log"].size()
	candidate["faction_effects"]["players"][player_id]["holding"] = {}
	var bought: Dictionary = PurchaseResolver.resolve_purchase(
		candidate, player_id, checked["definition"], checked["price_result"], target_instance_id
	)
	if not bought["ok"]:
		return _failure(state, bought["error"])
	candidate = bought["state"]
	FactionEffectLog.append(candidate, player_id, GameIds.CARD_SHELL_HOLDING,
		"holding_copy", {"card_id": card_id, "price": checked["price_result"]["final_price"]})
	return _validated(state, candidate, start)


static func view(
	state: Dictionary, player_id: String, exchange_id: String = "",
	card_ids: Array = [], binding_targets: Dictionary = {}
) -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	if player.is_empty():
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	var ids: Array = CampaignMatchContext.common_card_ids()
	if state.has("campaign_context"):
		ids = state["campaign_context"]["participants"][player_id]["available_card_ids"]
	var cards: Array[Dictionary] = []
	for card_id: String in ids:
		var card: CardDefinition = CardCatalog.get_by_id(card_id)
		if not card.requires_leader_victory():
			cards.append(PresentationViewBuilder.card(card))
	var result := {
		"ok": true, "error": ValidationErrors.OK, "cards": cards,
		"exchanges": CardInstances.owned(state, player_id, GameIds.CARD_SHADOW_EXCHANGE).duplicate(true),
		"economic_targets": CardInstances.economic_targets(state, player_id).duplicate(true),
		"holding": {}, "preview": {},
	}
	var holding: Dictionary = state.get("faction_effects", {}).get("players", {}).get(player_id, {}).get("holding", {})
	if not holding.is_empty() and holding["market_round"] == state["round"]:
		var checked: Dictionary = PurchaseValidator.validate_purchase(state, player_id, holding["card_id"], "", false, 4)
		if CardInstances.owned(state, player_id, GameIds.CARD_SHELL_HOLDING).is_empty():
			checked["error"] = ValidationErrors.REQUIREMENT_NOT_MET
		result["holding"] = {
			"card_id": holding["card_id"], "error": checked["error"],
			"price": checked["price_result"].get("final_price", 0),
		}
	if not exchange_id.is_empty() and card_ids.size() == 2:
		var checked: Dictionary = validate_exchange(state, player_id, exchange_id, card_ids, binding_targets)
		result["preview"] = {
			"ok": checked["ok"], "error": checked["error"],
			"threshold_price": checked.get("threshold_price", 0),
		}
	return result


static func _exchange_purchase_round(state: Dictionary, player_id: String) -> int:
	for index: int in range(state["combat_log"].size() - 1, -1, -1):
		var entry: Dictionary = state["combat_log"][index]
		if entry["event_type"] == LogEventTypes.CARD_PURCHASED and entry["actor_id"] == player_id:
			if entry["card_id"] == GameIds.CARD_SHADOW_EXCHANGE:
				return entry["round"]
	return 0


static func _validated(original: Dictionary, candidate: Dictionary, start: int) -> Dictionary:
	var validation: Dictionary = GameStateValidator.validate_game_state(candidate)
	if not validation["ok"]:
		return _failure(original, validation["error"])
	return {"ok": true, "error": ValidationErrors.OK, "state": candidate, "log_entries": candidate["combat_log"].slice(start)}


static func _failure(state: Dictionary, error: String) -> Dictionary:
	return {"ok": false, "error": error, "state": state, "log_entries": []}
