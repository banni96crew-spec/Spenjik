class_name CampaignProfile

const BRANCH_KEYS: Array[String] = ["loyalty_halves", "issued", "active", "completed"]
const PROFILE_KEYS: Array[String] = [
	"faction_id", "branches", "completion_order", "leader_victories", "unlocked_card_ids",
]
const LOYALTY_BY_PLACE := [2, 2, 1, 0]


static func create(faction_id: String) -> Dictionary:
	var branches := {}
	for faction: String in FactionIds.ALL:
		branches[faction] = {"loyalty_halves": 0, "issued": 0, "active": [], "completed": []}
	return {
		"faction_id": faction_id, "branches": branches, "completion_order": [],
		"leader_victories": [], "unlocked_card_ids": [],
	}


## Applies one result to a working profile. The store commits the receipt alongside it.
static func award_loyalty(profile: Dictionary, table: String, place: int, eligible: bool) -> Dictionary:
	var outcome := {"loyalty_halves_added": 0, "loyalty_halves_remaining": 0, "quest_number": 0}
	if table == CampaignMatchContext.COMMON_TABLE:
		return outcome
	var branch: Dictionary = profile["branches"][table]
	if eligible and CampaignMatchContext.can_earn_reward(profile["faction_id"], table):
		var earned: int = LOYALTY_BY_PLACE[place - 1]
		branch["loyalty_halves"] += earned
		outcome["loyalty_halves_added"] = earned
		if (
			earned > 0 and branch["loyalty_halves"] >= 2
			and branch["issued"] < quest_limits(profile)[table]
		):
			branch["issued"] += 1
			branch["active"].append(branch["issued"])
			branch["loyalty_halves"] -= 2
			outcome["quest_number"] = branch["issued"]
	outcome["loyalty_halves_remaining"] = branch["loyalty_halves"]
	return outcome


## Returns the stable limits from the order in which completion milestones were reached.
static func quest_limits(profile: Dictionary) -> Dictionary:
	var limits := {}
	for faction: String in FactionIds.ALL:
		limits[faction] = 8
	var selected: Array[String] = []
	for threshold: int in [4, 3, 2]:
		var counts := {}
		for faction: String in profile["completion_order"]:
			if faction in selected:
				continue
			counts[faction] = counts.get(faction, 0) + 1
			if counts[faction] == threshold:
				selected.append(faction)
				for other: String in FactionIds.ALL:
					if other not in selected:
						limits[other] = threshold - 1
				break
		if selected.size() != 5 - threshold:
			break
	return limits


## Validates and applies a trusted story completion to a working profile.
static func complete_quest(
	profile: Dictionary, faction: String, number: int, leader_defeated: bool
) -> String:
	var branch: Dictionary = profile["branches"][faction]
	var reward: CardDefinition = CardCatalog.get_quest_reward(faction, number)
	if (
		reward == null or number not in branch["active"]
		or branch["completed"].size() >= quest_limits(profile)[faction]
		or (reward.requires_leader_victory() and not leader_defeated)
	):
		return ""
	branch["active"].erase(number)
	branch["completed"].append(number)
	profile["completion_order"].append(faction)
	profile["unlocked_card_ids"].append(reward.id)
	if reward.requires_leader_victory():
		profile["leader_victories"].append(faction)
	_prune_active_quests(profile)
	return reward.id


static func _prune_active_quests(profile: Dictionary) -> void:
	var limits: Dictionary = quest_limits(profile)
	for faction: String in FactionIds.ALL:
		var branch: Dictionary = profile["branches"][faction]
		var remaining: int = limits[faction] - branch["completed"].size()
		var kept: Array = []
		for number: int in branch["active"]:
			if number <= limits[faction] and kept.size() < remaining:
				kept.append(number)
		branch["active"] = kept


static func is_valid(value: Variant) -> bool:
	if (
		typeof(value) != TYPE_DICTIONARY
		or not StateShapeValidator.exact_keys(value, PROFILE_KEYS, "profile")["ok"]
		or typeof(value["faction_id"]) != TYPE_STRING
		or (value["faction_id"] != "" and value["faction_id"] not in FactionIds.ALL)
		or typeof(value["branches"]) != TYPE_DICTIONARY
		or typeof(value["completion_order"]) != TYPE_ARRAY
		or typeof(value["leader_victories"]) != TYPE_ARRAY
		or typeof(value["unlocked_card_ids"]) != TYPE_ARRAY
		or not StateShapeValidator.exact_keys(value["branches"], FactionIds.ALL, "branches")["ok"]
	):
		return false
	var rewards: Array[String] = []
	var leaders: Array[String] = []
	var completions := {}
	for faction: String in FactionIds.ALL:
		var branch: Variant = value["branches"][faction]
		if not _valid_branch(branch):
			return false
		completions[faction] = branch["completed"].size()
		for number: int in branch["completed"]:
			var reward: CardDefinition = CardCatalog.get_quest_reward(faction, number)
			if reward == null:
				return false
			rewards.append(reward.id)
			if reward.requires_leader_victory():
				leaders.append(faction)
	for faction: Variant in value["completion_order"]:
		if faction not in FactionIds.ALL or completions[faction] <= 0:
			return false
		completions[faction] -= 1
	return (
		value["completion_order"].size() == rewards.size()
		and _same_members(value["unlocked_card_ids"], rewards)
		and _same_members(value["leader_victories"], leaders)
	)


static func _valid_branch(value: Variant) -> bool:
	if (
		typeof(value) != TYPE_DICTIONARY
		or not StateShapeValidator.exact_keys(value, BRANCH_KEYS, "branch")["ok"]
		or typeof(value["loyalty_halves"]) != TYPE_INT or value["loyalty_halves"] < 0
		or typeof(value["issued"]) != TYPE_INT or value["issued"] < 0 or value["issued"] > 8
		or typeof(value["completed"]) != TYPE_ARRAY or typeof(value["active"]) != TYPE_ARRAY
	):
		return false
	var seen: Array[int] = []
	for number: Variant in value["completed"] + value["active"]:
		if typeof(number) != TYPE_INT or number < 1 or number > value["issued"] or number in seen:
			return false
		seen.append(number)
	return true


static func _same_members(actual: Array, expected: Array) -> bool:
	if actual.size() != expected.size():
		return false
	for id: String in expected:
		if id not in actual:
			return false
	return true
