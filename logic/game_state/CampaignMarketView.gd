class_name CampaignMarketView

const HIDDEN_ENGINE_PREFIX := "hidden_engine:"
const HIDDEN_INSTANCE_PREFIX := "hidden_instance:"
const HIDDEN_CARD := "Hidden card"


## Projects a match snapshot for the human participant.
static func snapshot(state: Dictionary) -> Dictionary:
	var view: Dictionary = state.duplicate(true)
	if not state.has("campaign_context"):
		return view
	var human: String = GameIds.PLAYER_HUMAN
	var context: Dictionary = view["campaign_context"]
	context["participants"] = {human: context["participants"][human]}
	view["faction_market"] = {human: {"slots": FactionMarket.owner(state, human)["slots"].duplicate()}}
	for player: Dictionary in view["players"]:
		var visible: Array = []
		for instance: Dictionary in CardInstances.owned(state, player["id"]):
			var card_id: String = instance["card_id"]
			if not CardInstances.ENGINE_KEYS.has(card_id) and not CardInstances.STATUS_KEYS.has(card_id):
				if FactionMarket.can_access(state, human, card_id):
					visible.append(card_id)
		player["faction_cards"] = visible
		player["hand"] = _visible_ids(state, player["hand"])
		player["purchased_this_round"] = _visible_ids(state, player["purchased_this_round"])
		if not FactionMarket.can_access(state, human, GameIds.CARD_LAUNDRY):
			player["engine"].erase("laundries")
	view["combat_log"] = _logs(state, state["combat_log"])
	view.erase("card_instances")
	view.erase("faction_effects")
	return view


## Projects command results, including nested rule hook results.
static func command_result(state: Dictionary, result: Dictionary) -> Dictionary:
	if not state.has("campaign_context"):
		var copy: Dictionary = result.duplicate(true)
		copy["state"] = state.duplicate(true)
		return copy
	var safe: Dictionary = _redact(state, result)
	safe["state"] = snapshot(state)
	return safe


static func can_query_buyer(state: Dictionary, player_id: String) -> bool:
	return not state.has("campaign_context") or player_id == GameIds.PLAYER_HUMAN


static func income_preview(state: Dictionary, player_id: String) -> Dictionary:
	if not can_query_buyer(state, player_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	return IncomePreviewBuilder.get_income_preview(state, player_id)


static func price_preview(state: Dictionary, player_id: String, card_id: String) -> Dictionary:
	if not state.has("campaign_context"):
		return PriceLogic.get_card_price(state, player_id, card_id)
	if not can_query_buyer(state, player_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID}
	var validation: Dictionary = MarketLogic.can_buy_card(state, player_id, card_id)
	var price: Dictionary = validation["price_result"]
	return price if not price.is_empty() else {"ok": false, "error": validation["error"]}


## Returns the legal engine targets without identifying locked cards.
static func engine_targets(state: Dictionary, attacker_id: String, target_id: String) -> Dictionary:
	if not can_query_buyer(state, attacker_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID, "engine_target_card_ids": []}
	var result: Dictionary = CombatEngine.get_valid_engine_targets(state, attacker_id, target_id)
	var targets: Array = result["engine_target_card_ids"]
	for index: int in range(targets.size()):
		var instance: Dictionary = CardInstances.find(state, targets[index])
		if not instance.is_empty() and _is_hidden(state, instance["card_id"]):
			targets[index] = HIDDEN_INSTANCE_PREFIX + targets[index]
		elif _is_hidden(state, targets[index]):
			targets[index] = _engine_reference(target_id, index)
	return result


## Projects exact targets without disclosing locked card definitions.
static func instance_targets(state: Dictionary, payload: Dictionary) -> Dictionary:
	if not can_query_buyer(state, str(payload.get("attacker_id", ""))):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID, "targets": []}
	var result: Dictionary = CombatSelector.get_valid_instance_targets(state, payload)
	var projected: Array[Dictionary] = []
	var counts: Dictionary = {}
	for instance: Dictionary in result["targets"]:
		var hidden: bool = _is_hidden(state, instance["card_id"])
		var definition: CardDefinition = CardCatalog.get_by_id(instance["card_id"])
		var title: String = HIDDEN_CARD if hidden else definition.title
		counts[title] = int(counts.get(title, 0)) + 1
		projected.append({
			"instance_id": HIDDEN_INSTANCE_PREFIX + instance["instance_id"] if hidden else instance["instance_id"],
			"title": "%s · %d" % [title, counts[title]],
		})
	result["targets"] = projected
	return result


## Resolves a neutral reference against the current legal targets before combat validation.
static func attack_payload(state: Dictionary, payload: Dictionary) -> Dictionary:
	var copy: Dictionary = payload.duplicate(true)
	var attacker_id: String = str(payload.get("attacker_id", ""))
	if not can_query_buyer(state, attacker_id):
		copy["attacker_id"] = ""
		return copy
	var target_ref: Variant = payload.get("target_instance_id", "")
	if typeof(target_ref) == TYPE_STRING and not target_ref.is_empty():
		var raw_id: String = target_ref
		var opaque: bool = raw_id.begins_with(HIDDEN_INSTANCE_PREFIX)
		if opaque:
			raw_id = raw_id.substr(HIDDEN_INSTANCE_PREFIX.length())
		var instance: Dictionary = CardInstances.find(state, raw_id)
		if instance.is_empty() or opaque != _is_hidden(state, instance.get("card_id", "")):
			copy["target_instance_id"] = "invalid"
		else:
			copy["target_instance_id"] = raw_id
	var engine_id: Variant = payload.get("engine_target_card_id", "")
	if typeof(engine_id) != TYPE_STRING:
		return copy
	if state.has("card_instances") and str(copy.get("target_instance_id", "")).is_empty():
		var raw_id: String = engine_id
		var opaque: bool = raw_id.begins_with(HIDDEN_INSTANCE_PREFIX)
		if opaque:
			raw_id = raw_id.substr(HIDDEN_INSTANCE_PREFIX.length())
		var instance: Dictionary = CardInstances.find(state, raw_id)
		if not instance.is_empty():
			copy["target_instance_id"] = (
				raw_id if opaque == _is_hidden(state, instance["card_id"]) else "invalid"
			)
			copy["engine_target_card_id"] = ""
			return copy
	if engine_id.begins_with(HIDDEN_ENGINE_PREFIX):
		var target_id: String = str(payload.get("target_id", ""))
		var targets: Array = CombatEngine.get_valid_engine_targets(
			state, attacker_id, target_id
		)["engine_target_card_ids"]
		for index: int in range(targets.size()):
			if engine_id == _engine_reference(target_id, index) and _is_hidden(state, targets[index]):
				copy["engine_target_card_id"] = targets[index]
				return copy
	if _is_hidden(state, engine_id):
		copy["engine_target_card_id"] = HIDDEN_CARD
	return copy


static func valid_targets(state: Dictionary, payload: Dictionary) -> Dictionary:
	var translated: Dictionary = attack_payload(state, payload)
	translated["target_instance_id"] = ""
	if state.has("campaign_context") and str(payload.get("engine_target_card_id", "")).begins_with(HIDDEN_ENGINE_PREFIX):
		translated["engine_target_card_id"] = ""
	return CombatEngine.get_valid_targets(state, translated)


static func combat_preview(state: Dictionary, payload: Dictionary) -> Dictionary:
	var preview: Dictionary = CombatEngine.get_combat_preview(state, _complete_attack_payload(state, payload))
	return _redact(state, preview) if state.has("campaign_context") else preview


static func execute_attack(state: Dictionary, payload: Dictionary) -> Dictionary:
	return CombatEngine.resolve_attack(state, _complete_attack_payload(state, payload))


static func action_disabled_reason(state: Dictionary, payload: Dictionary) -> String:
	if payload.get("card_id") == GameIds.CARD_GRAND_HEIST and payload.has("targets"):
		return str(GrandHeistLogic.validate(state, _complete_attack_payload(state, payload))["error"])
	return str(CombatEngine.validate_attack(state, attack_payload(state, payload))["error"])


static func _complete_attack_payload(state: Dictionary, payload: Dictionary) -> Dictionary:
	if payload.get("card_id") != GameIds.CARD_GRAND_HEIST or typeof(payload.get("targets")) != TYPE_ARRAY:
		return attack_payload(state, payload)
	var complete: Dictionary = payload.duplicate(true)
	var targets: Array = []
	for target: Variant in payload["targets"]:
		if typeof(target) != TYPE_DICTIONARY:
			return complete
		var leg: Dictionary = target.duplicate(true)
		leg["attacker_id"] = payload.get("attacker_id", "")
		leg["card_id"] = GameIds.CARD_GRAND_HEIST
		targets.append(attack_payload(state, leg))
	complete["targets"] = targets
	return complete


static func _engine_reference(target_id: String, index: int) -> String:
	return "%s%s:%d" % [HIDDEN_ENGINE_PREFIX, target_id, index]


static func _visible_ids(state: Dictionary, ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return not _is_hidden(state, id))


static func _is_hidden(state: Dictionary, value: Variant) -> bool:
	return (
		typeof(value) == TYPE_STRING and GameIds.CARD_IDS.has(value)
		and not FactionMarket.can_access(state, GameIds.PLAYER_HUMAN, value)
	)


static func _logs(state: Dictionary, entries: Array) -> Array:
	var projected: Array = []
	for entry: Dictionary in entries:
		projected.append(_redact(state, entry))
	return projected


static func _redact(state: Dictionary, value: Variant) -> Variant:
	if _is_hidden(state, value):
		return HIDDEN_CARD
	if typeof(value) == TYPE_ARRAY:
		return value.map(func(item: Variant) -> Variant: return _redact(state, item))
	if typeof(value) != TYPE_DICTIONARY:
		return value
	var projected: Dictionary = {}
	var hidden_card: bool = _is_hidden(state, value.get("card_id"))
	for key: Variant in value:
		if hidden_card and key in ["details", "price", "base_price", "final_price", "modifiers"]:
			continue
		if key == "laundry_income" and _is_hidden(state, GameIds.CARD_LAUNDRY):
			continue
		if key == "state":
			continue
		projected[key] = _redact(state, value[key])
	if hidden_card and value.has("details"):
		projected["details"] = {"card": HIDDEN_CARD}
	return projected

