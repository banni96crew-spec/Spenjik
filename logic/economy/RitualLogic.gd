class_name RitualLogic

const COSTS := {
	GameIds.CARD_LEADER_PORTRAIT: 2,
	GameIds.CARD_MEETING_HOUSE: 3,
	GameIds.CARD_APPARITION_DAY: 4,
}


## Returns the legal market rituals and their exact wallet and cup costs.
static func options(state: Dictionary, player_id: String, window: String = PhaseIds.MARKET) -> Dictionary:
	if window not in [PhaseIds.MARKET, GameIds.CARD_ACCUSER, GameIds.CARD_EXCOMMUNICATION]:
		return {"ok": false, "error": ValidationErrors.INVALID_PHASE, "options": []}
	var validation: Dictionary = GameStateValidator.validate_game_state(state)
	if not validation["ok"]:
		return {"ok": false, "error": validation["error"], "options": []}
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	if player.is_empty():
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID, "options": []}
	return {"ok": true, "error": ValidationErrors.OK, "options": available(state, player_id, window)}


static func available(state: Dictionary, player_id: String, window: String = PhaseIds.MARKET) -> Array[Dictionary]:
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	var working: Dictionary = CardInstances.working_copy(state)
	FactionRuntime.ensure(working)
	var choices: Array[Dictionary] = []
	for instance: Dictionary in CardInstances.owned(working, player_id):
		if not COSTS.has(instance["card_id"]):
			continue
		if window == GameIds.CARD_ACCUSER and instance["card_id"] != GameIds.CARD_LEADER_PORTRAIT:
			continue
		if window == GameIds.CARD_EXCOMMUNICATION and instance["card_id"] == GameIds.CARD_APPARITION_DAY:
			continue
		var cost: int = COSTS[instance["card_id"]]
		var cup_cost: int = 0 if window == GameIds.CARD_ACCUSER else mini(cost, _cup_balance(working, player_id))
		var error: String = _requirement_error(working, player, instance, window)
		if error.is_empty() and player["nal"] < cost - cup_cost:
			error = ValidationErrors.NOT_ENOUGH_NAL
		choices.append({
			"instance_id": instance["instance_id"], "card_id": instance["card_id"],
			"cost": cost, "cup_cost": cup_cost, "wallet_cost": cost - cup_cost,
			"vp_gain": _vp_gain(working, player_id, instance["card_id"]),
			"error": error,
			"window": window,
		})
	return choices


## Pays for exactly one building's market ritual as a single transaction.
static func perform(
	state: Dictionary, player_id: String, instance_id: String, window: String = PhaseIds.MARKET
) -> Dictionary:
	var available: Dictionary = options(state, player_id, window)
	if not available["ok"]:
		return _failure(state, available["error"])
	var selected: Dictionary = {}
	for option: Dictionary in available["options"]:
		if option["instance_id"] == instance_id:
			selected = option
	if selected.is_empty():
		return _failure(state, ValidationErrors.INVALID_TARGET)
	if not str(selected["error"]).is_empty():
		return _failure(state, selected["error"])
	var candidate: Dictionary = CardInstances.working_copy(state)
	FactionRuntime.ensure(candidate)
	var player: Dictionary = AttackValidator.find_player(candidate, player_id)
	var instance: Dictionary = CardInstances.find(candidate, instance_id)
	var remaining: int = selected["cup_cost"]
	for cup: Dictionary in CardInstances.owned(candidate, player_id, GameIds.CARD_DONATION_CUP):
		var effects: Dictionary = FactionRuntime.instance_state(candidate, cup["instance_id"])
		var paid: int = mini(remaining, effects["cup_nal"])
		effects["cup_nal"] -= paid
		remaining -= paid
	player["nal"] -= selected["wallet_cost"]
	player["vp"] += selected["vp_gain"]
	instance["vp"] += selected["vp_gain"]
	FactionRuntime.instance_state(candidate, instance_id)["consecrated"] = true
	var flag: String = "market_ritual_round" if window == PhaseIds.MARKET else "action_ritual_round"
	candidate["faction_effects"]["players"][player_id][flag] = candidate["round"]
	FactionAuthority.refresh(candidate)
	FactionEffectLog.append(candidate, player_id, instance["card_id"], "ritual", selected)
	var validation: Dictionary = GameStateValidator.validate_game_state(candidate)
	if not validation["ok"]:
		return _failure(state, validation["error"])
	return {"ok": true, "error": ValidationErrors.OK, "state": candidate, "log_entries": candidate["combat_log"].slice(state["combat_log"].size())}


static func _requirement_error(
	state: Dictionary, player: Dictionary, instance: Dictionary, window: String
) -> String:
	if instance["card_id"] == GameIds.CARD_APPARITION_DAY and player["purchased_this_round"].has(GameIds.CARD_APPARITION_DAY):
		return ValidationErrors.REQUIREMENT_NOT_MET
	var expected_phase: String = PhaseIds.MARKET if window == PhaseIds.MARKET else PhaseIds.ACTION
	if state["current_phase"] != expected_phase:
		return ValidationErrors.INVALID_PHASE
	if window == PhaseIds.MARKET and player["ready_for_action"]:
		return ValidationErrors.PHASE_NOT_READY
	var runtime: Dictionary = state["faction_effects"]
	var flag: String = "market_ritual_round" if window == PhaseIds.MARKET else "action_ritual_round"
	if runtime["players"][player["id"]][flag] == state["round"]:
		return ValidationErrors.REQUIREMENT_NOT_MET
	if runtime["instances"][instance["instance_id"]]["consecrated"]:
		return ValidationErrors.REQUIREMENT_NOT_MET
	return ValidationErrors.OK


static func _cup_balance(state: Dictionary, player_id: String) -> int:
	var total: int = 0
	for cup: Dictionary in CardInstances.owned(state, player_id, GameIds.CARD_DONATION_CUP):
		total += int(FactionRuntime.instance_state(state, cup["instance_id"]).get("cup_nal", 0))
	return total


static func _vp_gain(state: Dictionary, player_id: String, card_id: String) -> int:
	if card_id != GameIds.CARD_APPARITION_DAY:
		return 1
	var consecrated: int = 0
	for instance: Dictionary in CardInstances.owned(state, player_id):
		if instance["card_id"] in [GameIds.CARD_LEADER_PORTRAIT, GameIds.CARD_MEETING_HOUSE]:
			consecrated += int(FactionRuntime.instance_state(state, instance["instance_id"])["consecrated"])
	return 1 + mini(2, consecrated)


static func _failure(state: Dictionary, error: String) -> Dictionary:
	return {"ok": false, "error": error, "state": state, "log_entries": []}
