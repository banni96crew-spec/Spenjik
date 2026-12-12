class_name ProvocationLogic

const CARDS := [GameIds.CARD_UNDER_OUR_PROTECTION, GameIds.CARD_STAND_FOR_THE_BLOCK]


## Activates a concrete defense with prevalidated marks and opponent choices.
static func activate(state: Dictionary, player_id: String, source_id: String, marks: Array, opponent_id: String = "") -> Dictionary:
	var validation: Dictionary = GameStateValidator.validate_game_state(state)
	if not validation["ok"]:
		return _failure(state, validation["error"])
	if state["current_phase"] != PhaseIds.ACTION or state["active_action_player_id"] != player_id:
		return _failure(state, ValidationErrors.INVALID_PHASE)
	if not FactionRuntime.pending(state).is_empty():
		return _failure(state, ValidationErrors.PHASE_NOT_READY)
	var source: Dictionary = CardInstances.find(state, source_id)
	if source.is_empty() or source["owner_id"] != player_id or source["card_id"] not in CARDS:
		return _failure(state, ValidationErrors.INVALID_TARGET)
	var senior: bool = source["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK
	if marks.is_empty() or marks.size() > (2 if senior else 1):
		return _failure(state, ValidationErrors.INVALID_TARGET)
	var unique: Array = []
	for id: Variant in marks:
		if typeof(id) != TYPE_STRING or unique.has(id):
			return _failure(state, ValidationErrors.INVALID_TARGET)
		var instance: Dictionary = CardInstances.find(state, id)
		if instance.is_empty() or instance["owner_id"] != player_id or not _markable(instance):
			return _failure(state, ValidationErrors.INVALID_TARGET)
		unique.append(id)
	var opponents: Array = GameIds.PLAYER_IDS.duplicate()
	opponents.erase(player_id)
	if not senior:
		if not opponents.has(opponent_id):
			return _failure(state, ValidationErrors.INVALID_TARGET)
		opponents = [opponent_id]
	var candidate: Dictionary = state.duplicate(true)
	FactionRuntime.ensure(candidate)
	for effect: Dictionary in effects(candidate):
		if effect["source_instance_id"] == source_id:
			return _failure(state, ValidationErrors.REQUIREMENT_NOT_MET)
	effects(candidate).append({
		"source_instance_id": source_id, "card_id": source["card_id"], "owner_id": player_id,
		"marks": unique, "opponents": opponents, "triggered": [],
		"round": state["round"], "blocks": 2 if senior else 0, "rewarded": false,
	})
	FactionEffectLog.append(candidate, player_id, source["card_id"], "provocation_activated", {
		"source_instance_id": source_id, "marks": unique, "opponents": opponents,
	})
	FactionAuthority.refresh(candidate)
	return _validated(state, candidate)


static func effects(state: Dictionary) -> Array:
	return state.get("faction_effects", {}).get("provocations", [])


## Returns the required targets for this card in stable activation order.
static func required(state: Dictionary, attacker_id: String, card_id: String) -> Array[Dictionary]:
	for effect: Dictionary in effects(state):
		if not effect["opponents"].has(attacker_id) or effect["triggered"].has(attacker_id):
			continue
		var targets: Array[Dictionary] = []
		for id: String in effect["marks"]:
			var instance: Dictionary = CardInstances.find(state, id)
			if instance.is_empty():
				continue
			var mode: String = _mode(card_id, instance["card_id"])
			if not mode.is_empty():
				targets.append({"target_id": effect["owner_id"], "mode": mode, "target_instance_id": id})
		if not targets.is_empty():
			return targets
	return []


static func permits(state: Dictionary, payload: Dictionary) -> bool:
	var targets: Array[Dictionary] = required(state, payload["attacker_id"], payload["card_id"])
	if targets.is_empty():
		return true
	for target: Dictionary in targets:
		if target["target_id"] == payload["target_id"] and target["mode"] == payload["mode"]:
			if payload.get("target_instance_id", "").is_empty() or target["target_instance_id"] == payload["target_instance_id"]:
				return true
	return false


static func blocker(state: Dictionary, payload: Dictionary) -> Dictionary:
	for effect: Dictionary in effects(state):
		if effect["blocks"] > 0 and _matches(effect, payload):
			return effect
	return {}


## Applies one attack's trigger and at most one shared reward for its owner this round.
static func after_attack(state: Dictionary, payload: Dictionary, blocked: bool) -> void:
	for effect: Dictionary in effects(state).duplicate():
		if not _matches(effect, payload):
			continue
		effect["triggered"].append(payload["attacker_id"])
		var senior: bool = effect["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK
		if blocked and (not senior or not effect["rewarded"]):
			var already: bool = state["combat_log"].any(func(entry: Dictionary) -> bool:
				return entry["round"] == state["round"] and entry["actor_id"] == effect["owner_id"] and entry["details"].get("effect_id") == "provocation_reward")
			if not already:
				AttackValidator.find_player(state, effect["owner_id"])["vp"] += 1
				FactionEffectLog.append(state, effect["owner_id"], effect["card_id"], "provocation_reward", {})
			effect["rewarded"] = true
		if not senior:
			_expire(state, effect)


static func turn_started(state: Dictionary, player_id: String) -> void:
	for effect: Dictionary in effects(state).duplicate():
		if effect["owner_id"] == player_id and effect["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK:
			_expire(state, effect)
	FactionAuthority.refresh(state)


static func turn_ended(state: Dictionary, player_id: String) -> void:
	for effect: Dictionary in effects(state).duplicate():
		if effect["card_id"] == GameIds.CARD_UNDER_OUR_PROTECTION and effect["opponents"].has(player_id):
			_expire(state, effect)
	FactionAuthority.refresh(state)


static func clear(state: Dictionary) -> void:
	for effect: Dictionary in effects(state).duplicate():
		_expire(state, effect)
	FactionAuthority.refresh(state)


static func _expire(state: Dictionary, effect: Dictionary) -> void:
	effects(state).erase(effect)
	CardInstances.remove(state, effect["source_instance_id"])
	FactionEffectLog.append(state, effect["owner_id"], effect["card_id"], "provocation_expired", {})


static func _matches(effect: Dictionary, payload: Dictionary) -> bool:
	return (
		effect["opponents"].has(payload["attacker_id"])
		and not effect["triggered"].has(payload["attacker_id"])
		and effect["marks"].has(payload.get("target_instance_id", ""))
		and effect["owner_id"] == payload["target_id"]
		and payload["mode"] in [AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP]
	)


static func _markable(instance: Dictionary) -> bool:
	return instance["card_id"] in InstanceCombat.STASH_IDS or instance["card_id"] in InstanceCombat.WORKSHOP_IDS


static func _mode(card_id: String, building_id: String) -> String:
	if card_id in [GameIds.CARD_BRUISER, GameIds.CARD_EXCOMMUNICATION, GameIds.CARD_GRAND_HEIST] and building_id in InstanceCombat.STASH_IDS:
		return AttackModes.DESTROY_STASH
	if card_id in [GameIds.CARD_CLEANER, GameIds.CARD_GRAND_HEIST] and building_id in InstanceCombat.WORKSHOP_IDS:
		return AttackModes.DESTROY_WORKSHOP
	return ""


static func _validated(original: Dictionary, candidate: Dictionary) -> Dictionary:
	var result: Dictionary = GameStateValidator.validate_game_state(candidate)
	return {"ok": true, "error": ValidationErrors.OK, "state": candidate, "log_entries": candidate["combat_log"].slice(original["combat_log"].size())} if result["ok"] else _failure(original, result["error"])


static func _failure(state: Dictionary, error: String) -> Dictionary:
	return {"ok": false, "error": error, "state": state, "log_entries": []}
