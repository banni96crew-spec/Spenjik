class_name InstanceCombat

const STASH_IDS := [
	GameIds.CARD_STASH, GameIds.CARD_HOME_COURTYARD, GameIds.CARD_FUND_SIGN,
	GameIds.CARD_LEADER_PORTRAIT,
]
const WORKSHOP_IDS := [
	GameIds.CARD_WORKSHOP, GameIds.CARD_SEIZED_WAREHOUSE,
	GameIds.CARD_DISTRICT_AUTHORITY, GameIds.CARD_CONTROLLING_STAKE,
	GameIds.CARD_MEETING_HOUSE,
]
const DISTRICT_IDS := [GameIds.CARD_DISTRICT_CONTROL, GameIds.CARD_APPARITION_DAY]


## Lists targets in stable instance order without consuming randomness.
static func targets(state: Dictionary, payload: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var player_id: String = str(payload.get("target_id", ""))
	for instance: Dictionary in CardInstances.owned(state, player_id):
		var card: CardDefinition = CardCatalog.get_by_id(instance["card_id"])
		if card == null:
			continue
		match str(payload.get("card_id", "")):
			GameIds.CARD_GRAND_HEIST:
				if payload.get("mode") == AttackModes.DESTROY_STASH and card.id in STASH_IDS:
					result.append(instance)
				elif payload.get("mode") == AttackModes.DESTROY_WORKSHOP and card.id in WORKSHOP_IDS:
					result.append(instance)
			GameIds.CARD_SABOTEUR:
				if card.type == CardTypes.ENGINE:
					result.append(instance)
			GameIds.CARD_BRUISER, GameIds.CARD_EXCOMMUNICATION:
				if payload.get("mode") == AttackModes.DESTROY_STASH and card.id in STASH_IDS:
					result.append(instance)
			GameIds.CARD_CLEANER:
				if payload.get("mode") == AttackModes.DESTROY_WORKSHOP and card.id in WORKSHOP_IDS:
					result.append(instance)
			GameIds.CARD_FEDERAL_RAID:
				if card.id in DISTRICT_IDS:
					result.append(instance)
	return result


static func needs_target(payload: Dictionary) -> bool:
	return (
		payload["card_id"] == GameIds.CARD_SABOTEUR
		or payload["mode"] in [
			AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP,
			AttackModes.DESTROY_DISTRICT,
		]
	)


## Resolves the old card-kind form only when it identifies exactly one target.
static func resolve_target(state: Dictionary, payload: Dictionary) -> String:
	var candidates: Array[Dictionary] = targets(state, payload)
	var requested: String = str(payload.get("target_instance_id", ""))
	if not requested.is_empty():
		for instance: Dictionary in candidates:
			if instance["instance_id"] == requested:
				return requested
		return ""
	var kind: String = str(payload.get("engine_target_card_id", ""))
	if payload["card_id"] == GameIds.CARD_SABOTEUR and not kind.is_empty():
		candidates = candidates.filter(func(item: Dictionary) -> bool: return item["card_id"] == kind)
	return candidates[0]["instance_id"] if candidates.size() == 1 else ""


static func protecting_firm(state: Dictionary, payload: Dictionary) -> Dictionary:
	if payload["card_id"] != GameIds.CARD_SABOTEUR:
		return {}
	for firm: Dictionary in CardInstances.owned(state, payload["target_id"], GameIds.CARD_FRONT_COMPANY):
		if firm["attached_to"] == payload.get("target_instance_id", ""):
			return firm
	return {}


## Applies or previews the destruction of the exact selected instance.
static func effect(state: Dictionary, payload: Dictionary, apply: bool) -> Dictionary:
	var instance: Dictionary = CardInstances.find(state, payload["target_instance_id"])
	var card_id: String = instance["card_id"]
	var target: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	var result := {
		"stolen_nal": 0, "protected_nal": 0, "max_steal": 0,
		"vp_loss": mini(int(instance["vp"]), int(target["vp"])), "nal_gain": 0,
		"destroyed_status_card_id": "", "destroyed_engine_card_id": "",
		"skip_next_action_set": false, "district_rebuild_enabled": false,
	}
	var definition: CardDefinition = CardCatalog.get_by_id(card_id)
	if definition.type == CardTypes.ENGINE:
		result["destroyed_engine_card_id"] = card_id
	else:
		result["destroyed_status_card_id"] = card_id
		if payload["card_id"] == GameIds.CARD_BRUISER:
			result["nal_gain"] = 3
		elif payload["card_id"] == GameIds.CARD_CLEANER:
			result["nal_gain"] = 5
			result["skip_next_action_set"] = true
		elif card_id == GameIds.CARD_DISTRICT_CONTROL:
			result["district_rebuild_enabled"] = true
	if apply:
		_remove_counter(target, card_id)
		target["vp"] -= result["vp_loss"]
		if result["skip_next_action_set"]:
			target["skip_next_action"] = true
		if result["district_rebuild_enabled"]:
			target["status_buildings"]["can_rebuild_district_for_8"] = true
		AttackValidator.find_player(state, payload["attacker_id"])["nal"] += result["nal_gain"]
		CardInstances.remove(state, instance["instance_id"])
	return result


static func _remove_counter(player: Dictionary, card_id: String) -> void:
	if CardInstances.ENGINE_KEYS.has(card_id):
		var key: String = CardInstances.ENGINE_KEYS[card_id]
		if typeof(player["engine"][key]) == TYPE_BOOL:
			player["engine"][key] = false
		else:
			player["engine"][key] -= 1
	elif CardInstances.STATUS_KEYS.has(card_id):
		player["status_buildings"][CardInstances.STATUS_KEYS[card_id]] -= 1
