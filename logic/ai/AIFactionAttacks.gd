class_name AIFactionAttacks


## Enumerates every legal exact target, including complete two-opponent declarations.
static func build(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Dictionary:
	var options: Array[Dictionary] = []
	var blocked: Array[Dictionary] = []
	var seen: Array[String] = []
	for id: String in AIActionLogic.war_cards_in_hand(state, player_id):
		if seen.has(id) or id == GameIds.CARD_INSIDER or not FactionMarket.can_access(state, player_id, id): continue
		seen.append(id)
		var payloads: Array[Dictionary] = _heists(state, player_id) if id == GameIds.CARD_GRAND_HEIST else _single_payloads(state, player_id, id)
		for payload: Dictionary in payloads:
			var preview: Dictionary = CombatEngine.get_combat_preview(state, payload)
			if not preview["ok"]: continue
			var legs: Array = preview.get("legs", [preview])
			var vp: int = 0
			var nal: int = 0
			var useful: bool = false
			var is_blocked: bool = false
			for index: int in legs.size():
				var leg_payload: Dictionary = payload["targets"][index] if payload.has("targets") else payload
				var leg: Dictionary = legs[index] if payload.has("targets") else AIDefenseLogic.expected(state, leg_payload, legs[index])
				vp += int(leg["vp_loss"]) + AIFollowupLogic.expected_ritual_vp(state, leg_payload, leg)
				nal += int(leg["nal_gain"])
				useful = useful or leg["stealable_nal"] > 0 or not str(leg["would_destroy"]).is_empty()
				is_blocked = is_blocked or leg["would_be_blocked"]
			var key: String = var_to_str(payload)
			var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "attack", id, 0, vp, nal, key)
			item.merge({"payload": payload, "attacker_id": player_id, "target_id": payload.get("target_id", payload.get("targets", [{}])[0].get("target_id", "")),
				"mode": payload.get("mode", ""), "modifiers": payload.get("modifiers", []), "engine_target_card_id": payload.get("engine_target_card_id", ""),
				"blocked": not useful, "card_preference_score": item["base_score"], "target_score": 0.0})
			var target_score: float = 0.0
			for leg: Dictionary in payload.get("targets", [payload]):
				target_score += float(AITargetLogic.score_target(state, player_id, leg["target_id"], profile)["score"])
			item["target_score"] = target_score
			item["final_score"] += target_score
			if useful: options.append(item)
			elif is_blocked: blocked.append(item)
	return {"ok": true, "options": options, "blocked_options": blocked}


static func _single_payloads(state: Dictionary, player_id: String, card_id: String) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var modes: Array[String] = [""]
	match card_id:
		GameIds.CARD_BRUISER: modes = [AttackModes.STEAL_NAL, AttackModes.DESTROY_STASH]
		GameIds.CARD_CLEANER: modes = [AttackModes.STEAL_NAL, AttackModes.DESTROY_WORKSHOP]
		GameIds.CARD_FEDERAL_RAID: modes = [AttackModes.DESTROY_DISTRICT]
		GameIds.CARD_EXCOMMUNICATION: modes = [AttackModes.DESTROY_STASH]
		GameIds.CARD_GRAND_HEIST: modes = [AttackModes.STEAL_NAL, AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP]
	for target_id: String in GameIds.PLAYER_IDS:
		if target_id == player_id: continue
		for mode: String in modes:
			var payload := {"attacker_id": player_id, "card_id": card_id, "target_id": target_id, "mode": mode, "modifiers": [], "engine_target_card_id": "", "target_instance_id": ""}
			var variants: Array[Dictionary] = []
			if InstanceCombat.needs_target(payload):
				for instance: Dictionary in InstanceCombat.targets(state, payload):
					var exact: Dictionary = payload.duplicate(true)
					exact["target_instance_id"] = instance["instance_id"]
					variants.append(exact)
			else: variants.append(payload)
			for candidate: Dictionary in variants:
				if card_id == GameIds.CARD_GRAND_HEIST or CombatEngine.validate_attack(state, candidate)["ok"]:
					results.append(candidate)
				if card_id == GameIds.CARD_THUG and AttackValidator.find_player(state, player_id)["hand"].has(GameIds.CARD_INSIDER):
					var modified: Dictionary = candidate.duplicate(true)
					modified["modifiers"] = [GameIds.CARD_INSIDER]
					if CombatEngine.validate_attack(state, modified)["ok"]: results.append(modified)
	return results


static func _heists(state: Dictionary, player_id: String) -> Array[Dictionary]:
	var legs: Array[Dictionary] = _single_payloads(state, player_id, GameIds.CARD_GRAND_HEIST)
	var results: Array[Dictionary] = []
	for first: Dictionary in legs:
		for second: Dictionary in legs:
			if first["target_id"] == second["target_id"]: continue
			if first["mode"] != AttackModes.STEAL_NAL and second["mode"] != AttackModes.STEAL_NAL: continue
			var declaration := {"attacker_id": player_id, "card_id": GameIds.CARD_GRAND_HEIST, "targets": [first, second]}
			if CombatEngine.validate_attack(state, declaration)["ok"]: results.append(declaration)
	return results
