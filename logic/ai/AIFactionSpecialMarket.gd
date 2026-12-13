class_name AIFactionSpecialMarket


static func candidates(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var ritual_options: Dictionary = RitualLogic.options(state, player_id)
	for option: Dictionary in ritual_options.get("options", []):
		if option["error"] != ValidationErrors.OK: continue
		var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "ritual", option["card_id"], option["wallet_cost"], option["vp_gain"], 0, option["instance_id"])
		if item["price"] > 0 and item["reserve_after_purchase"] < profile.minimum_reserve_nal: continue
		item["instance_id"] = option["instance_id"]
		results.append(item)
	var holding: Dictionary = state.get("faction_effects", {}).get("players", {}).get(player_id, {}).get("holding", {})
	if not holding.is_empty() and holding["market_round"] == state["round"] and not CardInstances.owned(state, player_id, GameIds.CARD_SHELL_HOLDING).is_empty():
		var checked: Dictionary = PurchaseValidator.validate_purchase(state, player_id, holding["card_id"], "", false, 4)
		if checked["ok"]:
			var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "holding", holding["card_id"], checked["price_result"]["final_price"], 0, FactionPurchaseRules.purchase_income_bonus(state, player_id, holding["card_id"], checked["price_result"]["final_price"]))
			item["reserve_after_purchase"] += item["expected_nal"]
			if item["reserve_after_purchase"] >= profile.minimum_reserve_nal: results.append(item)
	results.append_array(_exchanges(state, player_id, profile))
	return results


static func _exchanges(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var sources: Array[Dictionary] = CardInstances.owned(state, player_id, GameIds.CARD_SHADOW_EXCHANGE)
	if sources.is_empty() or AttackValidator.find_player(state, player_id)["purchased_this_round"].has(GameIds.CARD_SHADOW_EXCHANGE): return results
	var pool: Array = state["campaign_context"]["participants"][player_id]["available_card_ids"]
	var offered: Array = FactionMarket.offered_ids(state, player_id)
	for source: Dictionary in sources:
		for first: String in pool:
			for second: String in pool:
				if first >= second or (not offered.has(first) and not offered.has(second)): continue
				var bindings: Dictionary = {}
				if GameIds.CARD_FRONT_COMPANY in [first, second]:
					var engines: Array[Dictionary] = CardInstances.economic_targets(state, player_id)
					engines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
						var av: int = CardCatalog.get_by_id(a["card_id"]).base_price
						var bv: int = CardCatalog.get_by_id(b["card_id"]).base_price
						return av > bv if av != bv else a["instance_id"] < b["instance_id"])
					if engines.is_empty(): continue
					bindings[GameIds.CARD_FRONT_COMPANY] = engines[0]["instance_id"]
				var checked: Dictionary = FactionSpecialPurchase.validate_exchange(state, player_id, source["instance_id"], [first, second], bindings)
				if not checked["ok"]: continue
				var vp: int = AIFactionPolicy.purchase_vp(first) + AIFactionPolicy.purchase_vp(second)
				var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "exchange", GameIds.CARD_SHADOW_EXCHANGE, 0, vp, 0, first + ":" + second)
				item["final_score"] = float(profile.purchase_scores.get(first, 0)) * TurfLevelLogic.get_ai_war_purchase_weight_multiplier(state, CardCatalog.get_by_id(first)) + float(profile.purchase_scores.get(second, 0)) * TurfLevelLogic.get_ai_war_purchase_weight_multiplier(state, CardCatalog.get_by_id(second))
				item.merge({"instance_id": source["instance_id"], "card_ids": [first, second], "bindings": bindings})
				results.append(item)
	return results
