class_name CampaignMatchContext

const COMMON_TABLE := "common"
const REQUEST_KEYS: Array[String] = ["match_id", "character_id", "table_id"]
const KEYS: Array[String] = [
	"match_id", "character_id", "table_id", "reward_eligible", "participants",
]
const PARTICIPANT_KEYS: Array[String] = ["faction_id", "available_card_ids"]


## Captures all card eligibility at match start for deterministic replays.
static func build(request: Dictionary, profile: Dictionary) -> Dictionary:
	if not has_identity(request):
		return {}
	var table_id: String = request["table_id"]
	var roster: Variant = request.get("bot_factions", {})
	if typeof(roster) != TYPE_DICTIONARY:
		return {}
	if table_id == COMMON_TABLE or not roster.is_empty():
		if not StateShapeValidator.exact_keys(roster, GameIds.AI_PLAYER_IDS, "roster")["ok"]:
			return {}
	var membership: String = profile["faction_id"]
	var participants := {
		GameIds.PLAYER_HUMAN: {
			"faction_id": membership,
			"available_card_ids": common_card_ids() + profile["unlocked_card_ids"],
		},
	}
	for bot_id: String in GameIds.AI_PLAYER_IDS:
		var faction: Variant = roster.get(bot_id, table_id)
		if faction not in FactionIds.ALL or (table_id != COMMON_TABLE and faction != table_id):
			return {}
		participants[bot_id] = {
			"faction_id": faction,
			"available_card_ids": common_card_ids() + faction_card_ids(faction),
		}
	return {
		"match_id": request["match_id"], "character_id": request["character_id"],
		"table_id": table_id, "reward_eligible": can_earn_reward(membership, table_id),
		"participants": participants,
	}


static func has_identity(value: Dictionary) -> bool:
	for key: String in REQUEST_KEYS:
		if not valid_id(value.get(key)):
			return false
	return value["table_id"] == COMMON_TABLE or value["table_id"] in FactionIds.ALL


static func valid_id(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.strip_edges().is_empty()


static func can_earn_reward(membership: String, table_id: String) -> bool:
	return table_id in FactionIds.ALL and membership in ["", table_id]


static func is_valid(value: Variant) -> bool:
	if (
		typeof(value) != TYPE_DICTIONARY or not has_identity(value)
		or not StateShapeValidator.exact_keys(value, KEYS, "campaign_context")["ok"]
		or typeof(value["reward_eligible"]) != TYPE_BOOL
		or typeof(value["participants"]) != TYPE_DICTIONARY
	):
		return false
	var participants: Dictionary = value["participants"]
	if not StateShapeValidator.exact_keys(participants, GameIds.PLAYER_IDS, "participants")["ok"]:
		return false
	var common: Array = common_card_ids()
	for player_id: String in GameIds.PLAYER_IDS:
		if not _valid_participant(participants[player_id], player_id, value["table_id"], common):
			return false
	return value["reward_eligible"] == can_earn_reward(
		participants[GameIds.PLAYER_HUMAN]["faction_id"], value["table_id"]
	)


static func common_card_ids() -> Array:
	return MarketLogic.ALWAYS_AVAILABLE_CARD_IDS + MarketLogic.ROTATING_MARKET_POOL


static func faction_card_ids(faction_id: String) -> Array[String]:
	var ids: Array[String] = []
	for card: CardDefinition in CardCatalog.get_all():
		if card.faction_id == faction_id:
			ids.append(card.id)
	return ids


static func _valid_participant(value: Variant, player_id: String, table: String, common: Array) -> bool:
	if (
		typeof(value) != TYPE_DICTIONARY
		or not StateShapeValidator.exact_keys(value, PARTICIPANT_KEYS, "participant")["ok"]
		or typeof(value["faction_id"]) != TYPE_STRING
		or typeof(value["available_card_ids"]) != TYPE_ARRAY
	):
		return false
	var faction_id: String = value["faction_id"]
	var ids: Array = value["available_card_ids"]
	if player_id != GameIds.PLAYER_HUMAN:
		return (
			faction_id in FactionIds.ALL and table in [COMMON_TABLE, faction_id]
			and ids == common + faction_card_ids(faction_id)
		)
	return (
		(faction_id.is_empty() or faction_id in FactionIds.ALL)
		and ids.slice(0, common.size()) == common
		and StateShapeValidator.unique_strings(ids, GameIds.CARD_IDS, "card_access")["ok"]
	)
