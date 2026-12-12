class_name FactionIncome

const INCOME_IDS := [
	GameIds.CARD_PROTECTION_RACKET, GameIds.CARD_COMMON_FUND,
	GameIds.CARD_DONATION_CUP, GameIds.CARD_TITHE,
]


## Produces the income working snapshot, including start-of-income faction effects.
static func working_state(state: Dictionary, player_id: String) -> Dictionary:
	var candidate: Dictionary = state.duplicate(true)
	var owned: Array[Dictionary] = CardInstances.owned(candidate, player_id)
	if not owned.any(func(item: Dictionary) -> bool: return item["card_id"] in INCOME_IDS):
		return candidate
	FactionRuntime.ensure(candidate)
	var effect: Dictionary = preview(candidate, player_id)
	var player: Dictionary = AttackValidator.find_player(candidate, player_id)
	player["nal"] += effect["wallet_income"]
	for cup: Dictionary in CardInstances.owned(candidate, player_id, GameIds.CARD_DONATION_CUP):
		var cup_state: Dictionary = FactionRuntime.instance_state(candidate, cup["instance_id"])
		cup_state["cup_nal"] = mini(2, cup_state["cup_nal"] + 1)
	FactionEffectLog.append(candidate, player_id, "", "faction_income", effect)
	return candidate


## Calculates faction income without changing balances or consuming random steps.
static func preview(state: Dictionary, player_id: String) -> Dictionary:
	var player: Dictionary = AttackValidator.find_player(state, player_id)
	if player.is_empty():
		return {"wallet_income": 0, "cup_income": 0}
	var owned: Array[Dictionary] = CardInstances.owned(state, player_id)
	var protected: int = FactionPurchaseRules.protected_buildings(state, player)
	var stashes: int = owned.filter(func(item: Dictionary) -> bool:
		return item["card_id"] in InstanceCombat.STASH_IDS
	).size()
	var has_stash_protection: bool = stashes > 0 and (
		player["defense"]["cartel_state"] == DefenseStates.ACTIVE
		or not CardInstances.owned(state, player_id, GameIds.CARD_LOOKOUT).is_empty()
	)
	var consecrated: int = 0
	for instance: Dictionary in owned:
		if instance["card_id"] in [GameIds.CARD_LEADER_PORTRAIT, GameIds.CARD_MEETING_HOUSE]:
			consecrated += int(FactionRuntime.instance_state(state, instance["instance_id"]).get("consecrated", false))
	var wallet: int = 0
	var cup_income: int = 0
	for instance: Dictionary in owned:
		match instance["card_id"]:
			GameIds.CARD_PROTECTION_RACKET:
				wallet += int(has_stash_protection)
			GameIds.CARD_COMMON_FUND:
				var defended: int = state.get("faction_effects", {}).get("players", {}).get(
					player_id, {}
				).get("last_defended_round", 0)
				wallet += 1 + int(protected > 0) + int(defended > 0 and defended == state["round"] - 1)
			GameIds.CARD_TITHE:
				wallet += mini(3, 1 + consecrated)
			GameIds.CARD_DONATION_CUP:
				cup_income += int(FactionRuntime.instance_state(state, instance["instance_id"]).get("cup_nal", 0) < 2)
	return {"wallet_income": wallet, "cup_income": cup_income}
