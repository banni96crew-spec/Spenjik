class_name FactionAttackEffects

const SIMPLE_STEALS := [
	GameIds.CARD_THUG, GameIds.CARD_RAIDER, GameIds.CARD_GARAGE_TALK,
	GameIds.CARD_FAKE_INVOICE, GameIds.CARD_ACCUSER,
]


static func is_steal(payload: Dictionary) -> bool:
	return payload["card_id"] in SIMPLE_STEALS or (
		payload["card_id"] in [GameIds.CARD_BRUISER, GameIds.CARD_CLEANER, GameIds.CARD_GRAND_HEIST]
		and payload["mode"] == AttackModes.STEAL_NAL
	)


static func preview(state: Dictionary, payload: Dictionary) -> Dictionary:
	var result: Dictionary = CombatEffectResolver.empty_result()
	var target: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	var attacker: Dictionary = AttackValidator.find_player(state, payload["attacker_id"])
	var limit: int = _limit(state, attacker, target, payload["card_id"])
	result["max_steal"] = limit
	result["protected_nal"] = PriceLogic.get_protected_nal(target["engine"]["accountants"])
	var amount: int = mini(limit, maxi(0, int(target["nal"]) - int(result["protected_nal"])))
	if amount > 0 and not _barricade(state, target["id"]).is_empty():
		amount = maxi(0, amount - 3)
	result["stolen_nal"] = amount
	result["nal_gain"] = amount
	if payload["card_id"] == GameIds.CARD_RAIDER and amount > 0 and target["nal"] == amount:
		result["nal_gain"] += 2
	return result


static func resolve(state: Dictionary, payload: Dictionary, reduction: int) -> Dictionary:
	var result: Dictionary = preview(state, payload)
	var target: Dictionary = AttackValidator.find_player(state, payload["target_id"])
	var attacker: Dictionary = AttackValidator.find_player(state, payload["attacker_id"])
	var barricade: Dictionary = _barricade(state, target["id"])
	if not barricade.is_empty() and target["nal"] > result["protected_nal"]:
		FactionRuntime.ensure(state)
		FactionRuntime.instance_state(state, barricade["instance_id"])["used_round"] = state["round"]
	var amount: int = maxi(0, int(result["stolen_nal"]) - reduction)
	result["stolen_nal"] = amount
	result["nal_gain"] = amount
	target["nal"] -= amount
	if payload["card_id"] == GameIds.CARD_RAIDER and amount > 0 and target["nal"] == 0:
		result["nal_gain"] += 2
	attacker["nal"] += result["nal_gain"]
	return result


static func _barricade(state: Dictionary, player_id: String) -> Dictionary:
	for instance: Dictionary in CardInstances.owned(state, player_id, GameIds.CARD_BARRICADE):
		if FactionRuntime.instance_state(state, instance["instance_id"]).get("used_round", 0) != state["round"]:
			return instance
	return {}


static func _limit(state: Dictionary, attacker: Dictionary, target: Dictionary, card_id: String) -> int:
	match card_id:
		GameIds.CARD_THUG:
			return 6
		GameIds.CARD_BRUISER:
			return 8
		GameIds.CARD_GRAND_HEIST:
			return 8
		GameIds.CARD_CLEANER:
			return 14
		GameIds.CARD_RAIDER:
			return 3
		GameIds.CARD_FAKE_INVOICE:
			var other_buys: int = attacker["purchased_this_round"].size() - int(attacker["purchased_this_round"].has(card_id))
			return mini(4, 2 + other_buys)
		GameIds.CARD_GARAGE_TALK:
			for entry: Dictionary in state["combat_log"]:
				if entry["round"] < state["round"] - 1:
					continue
				if entry["event_type"] in [LogEventTypes.ATTACK_EXECUTED, LogEventTypes.ATTACK_BLOCKED]:
					if entry["actor_id"] == target["id"] and entry["target_id"] == attacker["id"]:
						return 4
	return 2
