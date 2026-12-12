class_name FactionRuntime

const ROOT_KEYS: Array[String] = ["players", "instances", "pending", "provocations"]


## Initializes faction effect bookkeeping on an isolated working snapshot.
static func ensure(state: Dictionary) -> void:
	if not state.has("faction_effects"):
		var players: Dictionary = {}
		for player_id: String in GameIds.PLAYER_IDS:
			players[player_id] = {
				"market_ritual_round": 0, "action_ritual_round": 0, "last_defended_round": 0,
				"last_success_round": 0,
				"salvage_round": 0, "salvage_discount": 0,
				"holding": {}, "holding_selected_round": 0,
			}
		state["faction_effects"] = {"players": players, "instances": {}, "pending": {}, "provocations": []}
	var runtime: Dictionary = state["faction_effects"]
	if not runtime.has("provocations"):
		runtime["provocations"] = []
	var live: Dictionary = {}
	for instance: Dictionary in state.get("card_instances", {}).get("items", []):
		var id: String = instance["instance_id"]
		live[id] = true
		if not runtime["instances"].has(id):
			runtime["instances"][id] = {
				"consecrated": false, "cup_nal": 0, "home_free_used": false, "used_round": 0,
			}
	for id: String in runtime["instances"].keys():
		if not live.has(id):
			runtime["instances"].erase(id)


static func instance_state(state: Dictionary, instance_id: String) -> Dictionary:
	return state.get("faction_effects", {}).get("instances", {}).get(instance_id, {})


static func pending(state: Dictionary) -> Dictionary:
	return state.get("faction_effects", {}).get("pending", {})


static func is_valid(state: Dictionary) -> bool:
	var runtime: Variant = state.get("faction_effects")
	if typeof(runtime) != TYPE_DICTIONARY:
		return false
	if not StateShapeValidator.exact_keys(runtime, ROOT_KEYS, "faction_effects")["ok"]:
		return false
	if typeof(runtime["players"]) != TYPE_DICTIONARY or typeof(runtime["instances"]) != TYPE_DICTIONARY:
		return false
	if not ProvocationState.is_valid(state, runtime["provocations"]):
		return false
	if typeof(runtime["pending"]) != TYPE_DICTIONARY:
		return false
	if not StateShapeValidator.exact_keys(runtime["players"], GameIds.PLAYER_IDS, "effect_players")["ok"]:
		return false
	for player_id: String in GameIds.PLAYER_IDS:
		var player: Variant = runtime["players"][player_id]
		if typeof(player) != TYPE_DICTIONARY or player.size() != 8:
			return false
		for key: String in ["market_ritual_round", "action_ritual_round", "last_defended_round", "last_success_round", "holding_selected_round"]:
			if typeof(player.get(key)) != TYPE_INT or player[key] < 0 or player[key] > state["round"]:
				return false
		if typeof(player.get("salvage_round")) != TYPE_INT or player["salvage_round"] < 0 or player["salvage_round"] > 16:
			return false
		if typeof(player.get("salvage_discount")) != TYPE_INT or player["salvage_discount"] not in [0, 2, 4]:
			return false
		var holding: Variant = player.get("holding")
		if typeof(holding) != TYPE_DICTIONARY:
			return false
		if not holding.is_empty():
			var card: CardDefinition = CardCatalog.get_by_id(str(holding.get("card_id", "")))
			if holding.size() != 2 or card == null or card.type != CardTypes.ENGINE:
				return false
			if typeof(holding.get("market_round")) != TYPE_INT or holding["market_round"] < 1 or holding["market_round"] > 16:
				return false
	if runtime["instances"].size() != state.get("card_instances", {}).get("items", []).size():
		return false
	for id: String in runtime["instances"]:
		var instance: Dictionary = CardInstances.find(state, id)
		var effects: Variant = runtime["instances"][id]
		if instance.is_empty() or typeof(effects) != TYPE_DICTIONARY or effects.size() != 4:
			return false
		if typeof(effects.get("consecrated")) != TYPE_BOOL or typeof(effects.get("cup_nal")) != TYPE_INT:
			return false
		if typeof(effects.get("home_free_used")) != TYPE_BOOL:
			return false
		if typeof(effects.get("used_round")) != TYPE_INT or effects["used_round"] < 0 or effects["used_round"] > state["round"]:
			return false
		if effects["cup_nal"] < 0 or effects["cup_nal"] > 2:
			return false
		if instance["card_id"] != GameIds.CARD_DONATION_CUP and effects["cup_nal"] != 0:
			return false
	if not runtime["pending"].is_empty() and not FactionDecision.is_valid(state, runtime["pending"]):
		return false
	return true
