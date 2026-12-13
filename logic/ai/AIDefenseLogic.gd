class_name AIDefenseLogic


## Uses legal optional defenses only for an actual loss, with minimal resource cost.
static func choose(state: Dictionary, payload: Dictionary) -> Dictionary:
	if not AIFactionPolicy.enabled(state, payload["target_id"]): return {}
	var preview: Dictionary = CombatPreviewBuilder.build(state, payload, false)
	if not preview["ok"] or preview["would_be_blocked"]:
		return {}
	if preview["stealable_nal"] == 0 and str(preview["would_destroy"]).is_empty():
		return {}
	var choices: Array[Dictionary] = []
	var player: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	for option: Dictionary in FactionDefense.options(state, payload):
		if not FactionMarket.can_access(state, payload["target_id"], option["card_id"]): continue
		var discarded: String = ""
		if option["discard_required"]:
			for id: String in player["hand"]:
				var card: CardDefinition = CardCatalog.get_by_id(id)
				if card.type == CardTypes.WAR and FactionMarket.can_access(state, payload["target_id"], id) and (discarded.is_empty() or _cheaper(id, discarded)):
					discarded = id
			if discarded.is_empty(): continue
		var cost: int = option["cost"] + CardCatalog.get_by_id(option["card_id"]).base_price
		if not discarded.is_empty(): cost += CardCatalog.get_by_id(discarded).base_price
		choices.append({"instance_id": option["instance_id"], "discard_card_id": discarded,
			"resource_cost": cost, "cards": 1 + int(option["discard_required"]), "cost": option["cost"]})
	choices.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		for key: String in ["resource_cost", "cards", "cost"]:
			if a[key] != b[key]: return a[key] < b[key]
		return a["instance_id"] < b["instance_id"])
	return choices[0] if not choices.is_empty() else {}


## Adjusts an attack estimate for a bot's deterministic optional defense.
static func expected(state: Dictionary, payload: Dictionary, preview: Dictionary) -> Dictionary:
	var result: Dictionary = preview.duplicate(true)
	var choice: Dictionary = choose(state, payload)
	if choice.is_empty(): return result
	var candidate: Dictionary = state.duplicate(true)
	var applied: Dictionary = FactionDefense.apply(candidate, payload, choice["instance_id"], choice["discard_card_id"])
	if not applied["ok"]: return result
	if applied["blocked"]:
		result.merge({"would_be_blocked": true, "stealable_nal": 0, "nal_gain": 0, "vp_loss": 0, "would_destroy": ""}, true)
	else:
		result["stealable_nal"] = maxi(0, int(result["stealable_nal"]) - int(applied["reduction"]))
		result["nal_gain"] = result["stealable_nal"] + FactionCombatRewards.preview_bonus(state, payload, {"stolen_nal": result["stealable_nal"], "destroyed_status_card_id": "", "destroyed_engine_card_id": ""})
	return result


static func _cheaper(first: String, second: String) -> bool:
	var a: int = CardCatalog.get_by_id(first).base_price
	var b: int = CardCatalog.get_by_id(second).base_price
	return a < b or (a == b and first < second)
