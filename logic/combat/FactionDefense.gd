class_name FactionDefense


## Lists voluntary defenses after compulsory defenses have been checked.
static func options(state: Dictionary, payload: Dictionary) -> Array[Dictionary]:
	if DefenseResolver.resolve_defense_preview(state, payload)["blocked"]:
		return []
	var target: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	var result: Array[Dictionary] = []
	var effect: Dictionary = CombatEffectResolver.preview_effect(state, payload, false)
	if effect["stolen_nal"] > 0:
		for instance: Dictionary in CardInstances.owned(state, target["id"], GameIds.CARD_GARAGE_AMBUSH):
			result.append(_option(instance, 0, false))
	if not InstanceCombat.needs_target(payload) or payload["card_id"] == GameIds.CARD_SABOTEUR:
		return result
	var building: Dictionary = CardInstances.find(state, str(payload.get("target_instance_id", "")))
	if building.is_empty():
		return result
	if building["card_id"] in InstanceCombat.STASH_IDS:
		var free: bool = building["card_id"] == GameIds.CARD_HOME_COURTYARD and not bool(
			FactionRuntime.instance_state(state, building["instance_id"]).get("home_free_used", false)
		)
		for instance: Dictionary in CardInstances.owned(state, target["id"], GameIds.CARD_LOOKOUT):
			if free or target["nal"] >= 1:
				result.append(_option(instance, 0 if free else 1, false))
	var definition: CardDefinition = CardCatalog.get_by_id(building["card_id"])
	if definition.faction_id == FactionIds.FANATICS and not target["hand"].is_empty():
		for instance: Dictionary in CardInstances.owned(state, target["id"], GameIds.CARD_HUMAN_CHAIN):
			result.append(_option(instance, 0, true))
	return result


## Applies the selected voluntary defense on a working snapshot.
static func apply(
	state: Dictionary, payload: Dictionary, instance_id: String, discard_card_id: String
) -> Dictionary:
	var selected: Dictionary = {}
	for option: Dictionary in options(state, payload):
		if option["instance_id"] == instance_id:
			selected = option
	if selected.is_empty():
		return {"ok": false, "error": ValidationErrors.INVALID_TARGET}
	var target: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	if selected["discard_required"]:
		var card: CardDefinition = CardCatalog.get_by_id(discard_card_id)
		if card == null or card.type != CardTypes.WAR or not target["hand"].has(discard_card_id):
			return {"ok": false, "error": ValidationErrors.REQUIREMENT_NOT_MET}
	FactionRuntime.ensure(state)
	target["nal"] -= selected["cost"]
	if selected["discard_required"]:
		CombatHandMutator.consume_one(target, discard_card_id)
	var card_id: String = selected["card_id"]
	var nal_bonus: int = 0
	if card_id == GameIds.CARD_LOOKOUT:
		var building: Dictionary = CardInstances.find(state, payload["target_instance_id"])
		if building["card_id"] == GameIds.CARD_HOME_COURTYARD:
			FactionRuntime.instance_state(state, building["instance_id"])["home_free_used"] = true
	if card_id == GameIds.CARD_GARAGE_AMBUSH:
		var last_success: int = int(FactionMarket.owner(state, target["id"]).get("last_successful_attack_round", 0))
		last_success = maxi(last_success, state["faction_effects"]["players"][target["id"]]["last_success_round"])
		if last_success > 0 and last_success >= state["round"] - 1:
			nal_bonus = 2
	CardInstances.remove(state, instance_id)
	return {
		"ok": true, "error": ValidationErrors.OK, "blocker": card_id,
		"blocked": card_id != GameIds.CARD_GARAGE_AMBUSH,
		"reduction": 6 if card_id == GameIds.CARD_GARAGE_AMBUSH else 0,
		"nal_bonus": nal_bonus,
	}


static func _option(instance: Dictionary, cost: int, discard: bool) -> Dictionary:
	return {
		"instance_id": instance["instance_id"], "card_id": instance["card_id"],
		"cost": cost, "discard_required": discard,
	}
