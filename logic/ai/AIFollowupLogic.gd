class_name AIFollowupLogic


## Selects an affordable concrete ritual by VP, cost, and stable instance ID.
static func ritual_choice(state: Dictionary, player_id: String, choices: Array[Dictionary]) -> Dictionary:
	var legal: Array[Dictionary] = []
	for option: Dictionary in choices:
		if option["error"] == ValidationErrors.OK and FactionMarket.can_access(state, player_id, option["card_id"]):
			legal.append(option)
	legal.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["vp_gain"] != b["vp_gain"]: return a["vp_gain"] > b["vp_gain"]
		if a["wallet_cost"] != b["wallet_cost"]: return a["wallet_cost"] < b["wallet_cost"]
		return a["instance_id"] < b["instance_id"])
	return legal[0] if not legal.is_empty() else {}


## Applies optional bot choices through the same domain owners as human decisions.
static func resolve(state: Dictionary, payload: Dictionary, effect: Dictionary, blocked: bool) -> Dictionary:
	if blocked or not FactionRuntime.pending(state).is_empty(): return {"ok": true, "error": ValidationErrors.OK, "state": state}
	var working: Dictionary = state
	var attacker: String = payload["attacker_id"]
	if AIFactionPolicy.enabled(state, attacker):
		var choices: Array[Dictionary] = RitualDecision.eligible_options(state, payload, effect, blocked)
		var choice: Dictionary = ritual_choice(state, attacker, choices)
		if not choice.is_empty():
			var ritual: Dictionary = RitualLogic.perform(working, attacker, choice["instance_id"], payload["card_id"])
			if not ritual["ok"]: return ritual
			working = ritual["state"]
	var owner: String = payload["target_id"]
	if AIFactionPolicy.enabled(working, owner) and not str(effect["destroyed_engine_card_id"]).is_empty():
		var card: CardDefinition = CardCatalog.get_by_id(effect["destroyed_engine_card_id"])
		if FactionMarket.can_access(working, owner, card.id) and not FactionPurchaseRules.match_limit_reached(working, owner, card):
			working = HoldingDecision.remember_destroyed(working, payload, effect)
	return {"ok": true, "error": ValidationErrors.OK, "state": working}


## Adds the affordable immediate ritual's own VP to an attack estimate.
static func expected_ritual_vp(state: Dictionary, payload: Dictionary, preview: Dictionary) -> int:
	if preview["would_be_blocked"]: return 0
	var source: String = payload["card_id"]
	if source == GameIds.CARD_ACCUSER:
		if preview["stealable_nal"] != 2: return 0
	elif source == GameIds.CARD_EXCOMMUNICATION:
		if str(preview["would_destroy"]).is_empty(): return 0
	else: return 0
	var player: Dictionary = AttackValidator.find_player(state, payload["attacker_id"])
	var best: int = 0
	for option: Dictionary in RitualLogic.available(state, payload["attacker_id"], source):
		if option["error"] not in [ValidationErrors.OK, ValidationErrors.NOT_ENOUGH_NAL]: continue
		if player["nal"] + preview["nal_gain"] >= option["wallet_cost"]:
			best = maxi(best, option["vp_gain"])
	return best
