class_name FactionMarket

const SLOT_COUNT := 2
const OWNER_KEYS := [
	"deck", "discard", "slots", "purchased", "round", "table", "last_successful_attack_round",
]


## Creates campaign-only market state at match setup.
static func create(context: Dictionary) -> Dictionary:
	var market: Dictionary = {}
	for player_id: String in GameIds.PLAYER_IDS:
		market[player_id] = {
			"deck": _deck_for(context, player_id),
			"discard": [], "slots": ["", ""], "purchased": [], "round": 0,
			"table": {}, "last_successful_attack_round": 0,
		}
	return market


## Returns the common and personal offers available to the specified buyer.
static func offered_ids(state: Dictionary, player_id: String) -> Array:
	var ids: Array = state.get("market", {}).get("all_available_card_ids", []).duplicate()
	for card_id: String in owner(state, player_id).get("slots", []):
		if not card_id.is_empty():
			ids.append(card_id)
	return ids


static func owner(state: Dictionary, player_id: String) -> Dictionary:
	return state.get("faction_market", {}).get(player_id, {})


static func can_access(state: Dictionary, player_id: String, card_id: String) -> bool:
	if not state.has("campaign_context"):
		return true
	var participant: Dictionary = state["campaign_context"]["participants"].get(player_id, {})
	return participant.get("available_card_ids", []).has(card_id)


## Refreshes once at the Income to Market boundary. Mutates only the working state.
static func refresh(state: Dictionary) -> void:
	for personal: Dictionary in state.get("faction_market", {}).values():
		if personal["round"] == state["round"]:
			continue
		for card_id: String in personal["slots"]:
			if not card_id.is_empty():
				personal["discard"].append(card_id)
		for index: int in range(SLOT_COUNT):
			if personal["deck"].is_empty():
				personal["deck"] = personal["discard"]
				personal["discard"] = []
			personal["slots"][index] = (
				"" if personal["deck"].is_empty() else personal["deck"].pop_front()
			)
		personal["round"] = state["round"]


## Removes a bought offer and records the purchase on the working state.
static func consume(personal: Dictionary, card_id: String) -> void:
	var index: int = personal["slots"].find(card_id)
	if index != -1:
		personal["slots"][index] = ""
	personal["deck"].erase(card_id)
	personal["discard"].erase(card_id)
	if not personal["purchased"].has(card_id):
		personal["purchased"].append(card_id)


static func record_attack(state: Dictionary, player_id: String, effect: Dictionary) -> void:
	var personal: Dictionary = owner(state, player_id)
	if personal.is_empty():
		return
	if (
		effect["stolen_nal"] > 0 or not effect["destroyed_status_card_id"].is_empty()
		or not effect["destroyed_engine_card_id"].is_empty()
	):
		personal["last_successful_attack_round"] = state["round"]


static func is_valid(state: Dictionary) -> bool:
	var market: Variant = state.get("faction_market")
	if typeof(market) != TYPE_DICTIONARY or market.size() != GameIds.PLAYER_IDS.size():
		return false
	var shared: Variant = state.get("market")
	if typeof(shared) != TYPE_DICTIONARY:
		return false
	var shared_ids: Variant = shared.get("all_available_card_ids", [])
	if typeof(shared_ids) != TYPE_ARRAY:
		return false
	var common: Array = CampaignMatchContext.common_card_ids()
	for card_id: Variant in shared_ids:
		if not common.has(card_id):
			return false
	var before_market: bool = state["current_phase"] in [PhaseIds.SETUP, PhaseIds.INCOME]
	var refresh_round: int = state["round"] - int(before_market)
	for player_id: String in GameIds.PLAYER_IDS:
		var personal: Variant = market.get(player_id)
		var allowed: Array = _deck_for(state["campaign_context"], player_id)
		if not _is_valid_owner(personal, player_id, allowed, refresh_round):
			return false
	return true


static func _is_valid_owner(
	personal: Variant, player_id: String, allowed: Array, refresh_round: int
) -> bool:
	if typeof(personal) != TYPE_DICTIONARY or personal.size() != OWNER_KEYS.size():
		return false
	for key: String in OWNER_KEYS:
		if not personal.has(key):
			return false
	if (
		typeof(personal["round"]) != TYPE_INT or personal["round"] != refresh_round
		or typeof(personal["last_successful_attack_round"]) != TYPE_INT
		or personal["last_successful_attack_round"] < 0
		or personal["last_successful_attack_round"] > refresh_round
	):
		return false
	var seen: Dictionary = {}
	for zone: String in ["deck", "discard", "slots", "purchased"]:
		var ids: Variant = personal[zone]
		if typeof(ids) != TYPE_ARRAY or (zone == "slots" and ids.size() != SLOT_COUNT):
			return false
		for card_id: Variant in ids:
			if zone == "slots" and card_id == "":
				continue
			if typeof(card_id) != TYPE_STRING or not allowed.has(card_id) or seen.has(card_id):
				return false
			seen[card_id] = true
	if refresh_round == 0 and (
		personal["deck"] != allowed or not personal["slots"].all(func(id: String) -> bool: return id.is_empty())
	):
		return false
	return seen.size() == allowed.size() and _valid_table(personal, player_id)


static func _valid_table(personal: Dictionary, player_id: String) -> bool:
	var table: Variant = personal["table"]
	if typeof(table) != TYPE_DICTIONARY:
		return false
	for card_id: String in table:
		var instance: Variant = table[card_id]
		if not personal["purchased"].has(card_id):
			return false
		var card: CardDefinition = CardCatalog.get_by_id(card_id)
		if card.destination != "table" or card_id == GameIds.CARD_LAUNDRY:
			return false
		if instance != "%s:%s" % [player_id, card_id]:
			return false
	return true


static func _deck_for(context: Dictionary, player_id: String) -> Array[String]:
	var deck: Array[String] = []
	var allowed: Array = context["participants"][player_id]["available_card_ids"]
	var common: Array = CampaignMatchContext.common_card_ids()
	for card_id: String in GameIds.CARD_IDS:
		if allowed.has(card_id) and not common.has(card_id):
			deck.append(card_id)
	return deck

