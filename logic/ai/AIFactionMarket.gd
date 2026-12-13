class_name AIFactionMarket


static func purchases(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for card_id: String in FactionMarket.offered_ids(state, player_id):
		var targets: Array[String] = [""]
		if card_id == GameIds.CARD_FRONT_COMPANY:
			targets = []
			for instance: Dictionary in CardInstances.economic_targets(state, player_id): targets.append(instance["instance_id"])
		for target_id: String in targets:
			var checked: Dictionary = MarketLogic.can_buy_card(state, player_id, card_id, target_id)
			if not checked["ok"]: continue
			var price: int = checked["price_result"]["final_price"]
			var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "buy", card_id, price, AIFactionPolicy.purchase_vp(card_id), FactionPurchaseRules.purchase_income_bonus(state, player_id, card_id, price), target_id)
			item["reserve_after_purchase"] += item["expected_nal"]
			if item["reserve_after_purchase"] < profile.minimum_reserve_nal: continue
			if card_id == GameIds.CARD_ACCOUNTANT:
				var count: int = AttackValidator.find_player(state, player_id)["engine"]["accountants"]
				var wallet: int = item["reserve_after_purchase"]
				item["expected_nal"] += maxi(0, mini(wallet, PriceLogic.get_protected_nal(count + 1)) - mini(wallet, PriceLogic.get_protected_nal(count)))
			item["target_instance_id"] = target_id
			if card_id == GameIds.CARD_DISTRICT_AUTHORITY and FactionPurchaseRules.protected_buildings(state, AttackValidator.find_player(state, player_id)) >= 2:
				item["expected_vp"] += 1
			candidates.append(item)
	return candidates


## Every action consumes a purchase kind, one source, or a once-per-phase right.
static func run(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Dictionary:
	var working: Dictionary = state
	var purchases_done: Array[Dictionary] = []
	var actions: Array[Dictionary] = []
	var limit: int = GameIds.CARD_IDS.size() + CardInstances.owned(state, player_id, GameIds.CARD_SHADOW_EXCHANGE).size() + 2
	for _iteration: int in limit:
		var choices: Array[Dictionary] = purchases(working, player_id, profile)
		choices.append_array(AIFactionSpecialMarket.candidates(working, player_id, profile))
		var selected: Dictionary = AIFactionPolicy.best(choices)
		if selected.is_empty(): break
		var result: Dictionary = execute(working, selected)
		if not result["ok"]:
			return {"ok": false, "error": result["error"], "state": state, "purchases": [], "log_entries": [], "fallback_used": ""}
		working = result["state"]
		actions.append(selected.duplicate(true))
		for entry: Dictionary in result["log_entries"]:
			if entry["event_type"] == LogEventTypes.CARD_PURCHASED:
				purchases_done.append({"card_id": entry["card_id"], "price": entry["details"]["final_price"], "score": int(profile.purchase_scores.get(entry["card_id"], 0))})
	return {"ok": true, "error": ValidationErrors.OK, "state": working, "purchases": purchases_done,
		"actions": actions, "fallback_used": "", "log_entries": working["combat_log"].slice(state["combat_log"].size())}


static func execute(state: Dictionary, candidate: Dictionary) -> Dictionary:
	var player_id: String = candidate["player_id"]
	match candidate["operation"]:
		"buy": return MarketLogic.buy_card(state, player_id, candidate["card_id"], candidate["target_instance_id"])
		"ritual": return RitualLogic.perform(state, player_id, candidate["instance_id"])
		"holding": return FactionSpecialPurchase.buy_holding_copy(state, player_id)
		"exchange": return FactionSpecialPurchase.exchange(state, player_id, candidate["instance_id"], candidate["card_ids"], candidate["bindings"])
	return {"ok": false, "error": ValidationErrors.NO_VALID_AI_PURCHASE, "state": state}
