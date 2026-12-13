class_name CombatEngine


## Validates an attack without mutating state or payload.
static func validate_attack(
	state: Dictionary,
	payload: Dictionary
) -> Dictionary:
	if payload.get("card_id") == GameIds.CARD_GRAND_HEIST and payload.has("targets"):
		return GrandHeistLogic.validate(state, payload)
	return AttackValidator.validate_attack(state, payload)


## Resolves one attack on a deep candidate state.
static func resolve_attack(
	state: Dictionary,
	payload: Dictionary
) -> Dictionary:
	if not FactionRuntime.pending(state).is_empty():
		return CombatResult.failure(state, ValidationErrors.PHASE_NOT_READY)
	if payload.get("card_id") == GameIds.CARD_GRAND_HEIST:
		return GrandHeistLogic.resolve(state, payload)
	var checked: Dictionary = validate_attack(state, payload)
	if not checked["ok"]:
		return CombatResult.failure(state, checked["error"])
	var normalized: Dictionary = checked["payload"]
	var options: Array[Dictionary] = FactionDefense.options(state, normalized)
	if normalized["target_id"] == GameIds.PLAYER_HUMAN and not options.is_empty():
		return FactionDecision.open(state, normalized, options)
	return resolve_immediate(state, normalized)


## Resolves an already-declared attack after its optional defense decision.
static func resolve_immediate(
	state: Dictionary, payload: Dictionary, choice: Dictionary = {}, consume_cards: bool = true
) -> Dictionary:
	var validation: Dictionary = AttackValidator.validate_attack(state, payload, consume_cards)
	if not validation["ok"]:
		return CombatResult.failure(state, validation["error"])
	var normalized: Dictionary = validation["payload"]
	var candidate: Dictionary = state.duplicate(true)
	var log_start: int = candidate["combat_log"].size()
	var attacker: Dictionary = AttackValidator.find_player(
		candidate, normalized["attacker_id"]
	)
	var target: Dictionary = AttackValidator.find_player(
		candidate, normalized["target_id"]
	)
	var defense: Dictionary = DefenseResolver.resolve_defense_preview(
		candidate, normalized
	)
	if choice.is_empty():
		choice = AIDefenseLogic.choose(candidate, normalized)
	var reduction: int = 0
	var defense_bonus: int = 0
	if not defense["blocked"] and not str(choice.get("instance_id", "")).is_empty():
		var chosen: Dictionary = FactionDefense.apply(
			candidate, normalized, choice["instance_id"], str(choice.get("discard_card_id", ""))
		)
		if not chosen["ok"]:
			return CombatResult.failure(state, chosen["error"])
		reduction = chosen["reduction"]
		defense_bonus = chosen["nal_bonus"]
		if AIFactionPolicy.enabled(candidate, normalized["target_id"]):
			FactionEffectLog.append(candidate, normalized["target_id"], chosen["blocker"], "defense_choice", {
				"instance_id": choice["instance_id"], "discard_card_id": str(choice.get("discard_card_id", "")),
			})
		if chosen["blocked"]:
			defense.merge({"blocked": true, "blocker": chosen["blocker"]}, true)
	var effect: Dictionary = CombatEffectResolver.preview_effect(
		candidate, normalized, true
	)
	if defense["blocked"]:
		DefenseResolver.apply_block_side_effects(
			candidate, normalized, defense
		)
	else:
		effect = CombatEffectResolver.resolve_effect(candidate, normalized, reduction)
		FactionMarket.record_attack(candidate, attacker["id"], effect)
		FactionCombatRewards.apply(candidate, normalized, effect)
		if effect["stolen_nal"] > 0 or not effect["destroyed_status_card_id"].is_empty() or not effect["destroyed_engine_card_id"].is_empty():
			FactionRuntime.ensure(candidate)
			candidate["faction_effects"]["players"][attacker["id"]]["last_success_round"] = candidate["round"]
	ProvocationLogic.after_attack(candidate, normalized, defense["blocked"])
	target["nal"] += defense_bonus
	var cards: Array[String] = []
	if consume_cards:
		cards = CombatHandMutator.cards_for_attack(normalized)
	CombatHandMutator.consume_cards(attacker, cards)
	FactionAuthority.refresh(candidate)
	target["last_attacked_by"] = attacker["id"]
	var result: Dictionary = _result(
		candidate, normalized, defense, effect, cards
	)
	result["resolved_attack_event"] = (
		CombatHookBuilder.build_resolved_attack_event(
			candidate, normalized, effect, defense["blocked"]
		)
	)
	var contract_result: Dictionary = ContractLogic.on_attack_resolved(
		candidate, result["resolved_attack_event"]
	)
	if not contract_result["ok"]:
		return CombatResult.failure(state, contract_result["error"])
	candidate = contract_result["state"]
	result["contract_results"] = [contract_result]
	result["contract_hook_events"] = [
		result["resolved_attack_event"].duplicate(true)
	]
	if not defense["blocked"]:
		result["contact_hook_events"] = [
			CombatHookBuilder.build_contact_event(
				candidate, normalized, effect
			)
		]
		var contact_result: Dictionary = ContactLogic.on_attack_resolved(
			candidate, result["resolved_attack_event"]
		)
		if not contact_result["ok"]:
			return CombatResult.failure(state, contact_result["error"])
		candidate = contact_result["state"]
		result["contact_results"] = (
			[contact_result]
			if contact_result["contact_offer_ids"].size() > 0
			else []
		)
	result["state"] = candidate
	candidate["combat_log"].append(
		CombatLogBuilder.build_attack_log(result)
	)
	result["log_entries"] = candidate["combat_log"].slice(log_start)
	RitualDecision.offer(candidate, normalized, effect, defense["blocked"])
	HoldingDecision.offer(candidate, normalized, effect, defense["blocked"])
	var followup: Dictionary = AIFollowupLogic.resolve(candidate, normalized, effect, defense["blocked"])
	if not followup["ok"]: return CombatResult.failure(state, followup["error"])
	candidate = followup["state"]
	result["state"] = candidate
	result["log_entries"] = candidate["combat_log"].slice(log_start)
	var final_validation: Dictionary = GameStateValidator.validate_game_state(
		candidate
	)
	if not final_validation["ok"]:
		return CombatResult.failure(state, final_validation["error"])
	return result


## Discards exactly one owned War card during the active player's turn.
static func discard_war_card(
	state: Dictionary,
	player_id: String,
	card_id: String
) -> Dictionary:
	var validation: Dictionary = CombatDiscardValidator.validate(
		state, player_id, card_id
	)
	if not validation["ok"]:
		return CombatResult.failure(state, validation["error"])
	var candidate: Dictionary = state.duplicate(true)
	var player: Dictionary = AttackValidator.find_player(
		candidate, player_id
	)
	CombatHandMutator.consume_one(player, card_id)
	FactionAuthority.refresh(candidate)
	var log_entry: Dictionary = CombatLogBuilder.build_discard_log(
		candidate, player_id, card_id
	)
	candidate["combat_log"].append(log_entry)
	var final_validation: Dictionary = GameStateValidator.validate_game_state(
		candidate
	)
	if not final_validation["ok"]:
		return CombatResult.failure(state, final_validation["error"])
	return {
		"ok": true,
		"error": ValidationErrors.OK,
		"player_id": player_id,
		"card_id": card_id,
		"cards_consumed": [card_id],
		"contract_results": [],
		"contact_results": [],
		"contract_hook_events": [],
		"contact_hook_events": [],
		"resolved_attack_event": {},
		"log_entries": [log_entry],
		"state": candidate,
	}


## Returns an immutable combat preview.
static func get_combat_preview(
	state: Dictionary,
	payload: Dictionary
) -> Dictionary:
	if payload.get("card_id") == GameIds.CARD_GRAND_HEIST and payload.has("targets"):
		return GrandHeistLogic.preview(state, payload)
	return CombatPreviewBuilder.build(state, payload)


## Returns opponents that satisfy the selected card and mode requirements.
static func get_valid_targets(
	state: Dictionary,
	payload: Dictionary
) -> Dictionary:
	return CombatSelector.get_valid_targets(state, payload)


## Returns owned Engine cards available to Saboteur.
static func get_valid_engine_targets(
	state: Dictionary,
	attacker_id: String,
	target_id: String
) -> Dictionary:
	return CombatSelector.get_valid_engine_targets(
		state, attacker_id, target_id
	)


static func _result(
	state: Dictionary,
	payload: Dictionary,
	defense: Dictionary,
	effect: Dictionary,
	cards: Array[String]
) -> Dictionary:
	return {
		"ok": true,
		"error": ValidationErrors.OK,
		"attacker_id": payload["attacker_id"],
		"target_id": payload["target_id"],
		"card_id": payload["card_id"],
		"mode": payload["mode"],
		"modifiers": payload["modifiers"].duplicate(),
		"engine_target_card_id": payload["engine_target_card_id"],
		"target_instance_id": payload.get("target_instance_id", ""),
		"blocked": defense["blocked"],
		"blocker": defense["blocker"],
		"success": not defense["blocked"],
		"effect_result": effect,
		"cards_consumed": cards,
		"contract_results": [],
		"contact_results": [],
		"contract_hook_events": [],
		"contact_hook_events": [],
		"resolved_attack_event": {},
		"log_entries": [],
		"state": state,
	}
