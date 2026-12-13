class_name GrandHeistLogic


## Validates both declared legs before applying either of them.
static func validate(state: Dictionary, payload: Dictionary) -> Dictionary:
	var targets: Variant = payload.get("targets")
	if typeof(targets) != TYPE_ARRAY or targets.size() != 2:
		return CombatResult.failure(state, ValidationErrors.INVALID_TARGET)
	var legs: Array[Dictionary] = []
	var validation_state: Dictionary = state.duplicate(true)
	for target: Variant in targets:
		if typeof(target) != TYPE_DICTIONARY:
			return CombatResult.failure(state, ValidationErrors.INVALID_TARGET)
		var leg: Dictionary = target.duplicate(true)
		leg["attacker_id"] = payload.get("attacker_id", "")
		leg["card_id"] = GameIds.CARD_GRAND_HEIST
		var checked: Dictionary = AttackValidator.validate_attack(validation_state, leg)
		if not checked["ok"]:
			return CombatResult.failure(state, checked["error"])
		legs.append(checked["payload"])
		ProvocationLogic.after_attack(validation_state, checked["payload"], false)
	if legs.all(func(leg: Dictionary) -> bool: return leg["mode"] != AttackModes.STEAL_NAL):
		return CombatResult.failure(state, ValidationErrors.INVALID_ATTACK_MODE)
	if legs[0]["target_id"] == legs[1]["target_id"]:
		return CombatResult.failure(state, ValidationErrors.INVALID_TARGET)
	return {"ok": true, "error": ValidationErrors.OK, "legs": legs}


static func resolve(state: Dictionary, payload: Dictionary) -> Dictionary:
	var checked: Dictionary = validate(state, payload)
	if not checked["ok"]:
		return checked
	var candidate: Dictionary = state.duplicate(true)
	FactionEffectLog.append(candidate, payload["attacker_id"], GameIds.CARD_GRAND_HEIST,
		"grand_heist_declared", {"targets": checked["legs"]})
	var sequence := {"legs": checked["legs"], "index": 0, "consumed": false}
	var result: Dictionary = _run(candidate, sequence)
	if not result["ok"]:
		return CombatResult.failure(state, result["error"])
	result["log_entries"] = result["state"]["combat_log"].slice(state["combat_log"].size())
	return result


static func continue_after_decision(state: Dictionary, sequence: Dictionary) -> Dictionary:
	var continuation: Dictionary = sequence.duplicate(true)
	continuation["index"] += 1
	continuation["consumed"] = true
	return _run(state, continuation)


static func valid_sequence(state: Dictionary, decision: Dictionary) -> bool:
	var sequence: Variant = decision.get("sequence")
	if typeof(sequence) != TYPE_DICTIONARY or sequence.size() != 3:
		return false
	if typeof(sequence.get("legs")) != TYPE_ARRAY or sequence["legs"].size() != 2:
		return false
	if typeof(sequence.get("index")) != TYPE_INT or sequence["index"] not in [0, 1]:
		return false
	if typeof(sequence.get("consumed")) != TYPE_BOOL or sequence["consumed"] != (sequence["index"] > 0):
		return false
	if sequence["legs"][sequence["index"]] != decision["payload"]:
		return false
	for leg: Variant in sequence["legs"]:
		if typeof(leg) != TYPE_DICTIONARY or not AttackValidator.validate_payload_shape(leg)["ok"]:
			return false
		if leg != AttackValidator.normalize_payload(leg) or leg["card_id"] != GameIds.CARD_GRAND_HEIST or leg["attacker_id"] != decision["payload"]["attacker_id"]:
			return false
	if sequence["legs"].all(func(saved: Dictionary) -> bool: return saved["mode"] != AttackModes.STEAL_NAL):
		return false
	if sequence["legs"][0]["target_id"] == sequence["legs"][1]["target_id"]:
		return false
	var leg: Dictionary = decision["payload"]
	return AttackValidator.validate_attack(state, leg, not sequence["consumed"])["ok"]


static func preview(state: Dictionary, payload: Dictionary) -> Dictionary:
	var checked: Dictionary = validate(state, payload)
	if not checked["ok"]:
		return {"ok": false, "error": checked["error"], "legs": []}
	var previews: Array[Dictionary] = []
	var working: Dictionary = state.duplicate(true)
	for leg: Dictionary in checked["legs"]:
		previews.append(AIDefenseLogic.expected(working, leg, CombatPreviewBuilder.build(working, leg, previews.is_empty())))
		var simulated: Dictionary = CombatEngine.resolve_immediate(working, leg, {}, previews.size() == 1)
		if not simulated["ok"]:
			return {"ok": false, "error": simulated["error"], "legs": []}
		working = simulated["state"]
	return {"ok": true, "error": ValidationErrors.OK, "legs": previews}


static func _run(state: Dictionary, sequence: Dictionary) -> Dictionary:
	var working: Dictionary = state
	var result: Dictionary = {
		"ok": true, "error": ValidationErrors.OK, "state": state, "log_entries": [],
		"card_id": GameIds.CARD_GRAND_HEIST, "cards_consumed": [GameIds.CARD_GRAND_HEIST],
	}
	while sequence["index"] < 2:
		var leg: Dictionary = sequence["legs"][sequence["index"]]
		var options: Array[Dictionary] = FactionDefense.options(working, leg)
		if leg["target_id"] == GameIds.PLAYER_HUMAN and not options.is_empty():
			result = FactionDecision.open(working, leg, options)
			FactionRuntime.pending(result["state"])["sequence"] = sequence.duplicate(true)
			return result
		result = CombatEngine.resolve_immediate(working, leg, {}, not sequence["consumed"])
		if not result["ok"]:
			return result
		working = result["state"]
		sequence["index"] += 1
		sequence["consumed"] = true
	result["state"] = working
	result["cards_consumed"] = [GameIds.CARD_GRAND_HEIST]
	return result
