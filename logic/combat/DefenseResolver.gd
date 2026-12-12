class_name DefenseResolver


## Returns defense outcome without mutating state.
static func resolve_defense_preview(
	state: Dictionary,
	payload: Dictionary
) -> Dictionary:
	var target: Dictionary = AttackValidator.find_player(
		state, payload["target_id"]
	)
	var result: Dictionary = {
		"blocked": false,
		"blocker": "",
		"side_effects": [],
		"description": "",
	}
	var provocation: Dictionary = ProvocationLogic.blocker(state, payload)
	if not provocation.is_empty():
		result.merge({"blocked": true, "blocker": provocation["card_id"], "description": "provocation_block", "side_effects": ["provocation_block"]}, true)
	elif (
		payload["card_id"] in [GameIds.CARD_THUG, GameIds.CARD_RAIDER]
		and target["defense"]["cops_active"]
		and not payload["modifiers"].has(GameIds.CARD_INSIDER)
	):
		result["blocked"] = true
		result["blocker"] = GameIds.CARD_COPS
		result["description"] = "cops_block_thug"
	elif (
		payload["mode"] in [
			AttackModes.DESTROY_STASH,
			AttackModes.DESTROY_WORKSHOP,
		]
		and target["defense"]["cartel_state"] == DefenseStates.ACTIVE
	):
		result["blocked"] = true
		result["blocker"] = GameIds.CARD_CARTEL
		result["description"] = "cartel_blocks_status_destruction"
		if payload["mode"] == AttackModes.DESTROY_WORKSHOP:
			result["side_effects"] = ["deplete_cartel"]
	elif (
		payload["card_id"] == GameIds.CARD_SABOTEUR
		and target["defense"]["judge_state"] == DefenseStates.ACTIVE
	):
		result["blocked"] = true
		result["blocker"] = GameIds.CARD_JUDGE
		result["description"] = "judge_blocks_saboteur"
		result["side_effects"] = ["remove_judge"]
	elif not InstanceCombat.protecting_firm(state, payload).is_empty():
		result["blocked"] = true
		result["blocker"] = GameIds.CARD_FRONT_COMPANY
		result["description"] = "front_company_blocks_saboteur"
		result["side_effects"] = ["remove_front_company"]
	return result


## Applies only the side effects declared by a defense preview.
static func apply_block_side_effects(
	state: Dictionary,
	payload: Dictionary,
	defense_result: Dictionary
) -> Dictionary:
	var target: Dictionary = AttackValidator.find_player(
		state, payload["target_id"]
	)
	for side_effect: String in defense_result["side_effects"]:
		if side_effect == "provocation_block":
			ProvocationLogic.blocker(state, payload)["blocks"] -= 1
		elif side_effect == "deplete_cartel":
			target["defense"]["cartel_state"] = DefenseStates.DEPLETED
		elif side_effect == "remove_judge":
			target["defense"]["judge_state"] = DefenseStates.NONE
			var judges: Array[Dictionary] = CardInstances.owned(state, target["id"], GameIds.CARD_JUDGE)
			if not judges.is_empty():
				CardInstances.remove(state, judges[0]["instance_id"])
		elif side_effect == "remove_front_company":
			var firm: Dictionary = InstanceCombat.protecting_firm(state, payload)
			if not firm.is_empty():
				CardInstances.remove(state, firm["instance_id"])
	if payload["mode"] in [
		AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP, AttackModes.DESTROY_DISTRICT,
	]:
		FactionRuntime.ensure(state)
		state["faction_effects"]["players"][target["id"]]["last_defended_round"] = state["round"]
	return state
