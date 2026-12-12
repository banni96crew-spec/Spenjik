class_name ProvocationState


## Validates saved active marks, counters and independent opponent triggers.
static func is_valid(state: Dictionary, value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	var sources: Array = []
	for effect: Variant in value:
		if typeof(effect) != TYPE_DICTIONARY or not StateShapeValidator.exact_keys(effect, [
			"source_instance_id", "card_id", "owner_id", "marks", "opponents", "triggered", "round", "blocks", "rewarded",
		], "provocation")["ok"]:
			return false
		var source: Dictionary = CardInstances.find(state, str(effect["source_instance_id"]))
		if source.is_empty() or sources.has(source["instance_id"]) or source["card_id"] not in ProvocationLogic.CARDS:
			return false
		if effect["owner_id"] != source["owner_id"] or effect["card_id"] != source["card_id"]:
			return false
		sources.append(source["instance_id"])
		var senior: bool = effect["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK
		if typeof(effect["round"]) != TYPE_INT or effect["round"] < 1 or effect["round"] > state["round"]:
			return false
		if typeof(effect["blocks"]) != TYPE_INT or effect["blocks"] < 0 or effect["blocks"] > (2 if senior else 0):
			return false
		if typeof(effect["rewarded"]) != TYPE_BOOL:
			return false
		if not _unique_strings(effect["marks"]) or effect["marks"].is_empty() or effect["marks"].size() > (2 if senior else 1):
			return false
		for id: String in effect["marks"]:
			var mark: Dictionary = CardInstances.find(state, id)
			if not mark.is_empty() and (mark["owner_id"] != source["owner_id"] or mark["card_id"] not in InstanceCombat.STASH_IDS + InstanceCombat.WORKSHOP_IDS):
				return false
		if not _unique_strings(effect["opponents"]) or effect["opponents"].size() != (3 if senior else 1):
			return false
		for id: String in effect["opponents"]:
			if not GameIds.PLAYER_IDS.has(id) or id == source["owner_id"]:
				return false
		if not _unique_strings(effect["triggered"]):
			return false
		for id: String in effect["triggered"]:
			if not effect["opponents"].has(id):
				return false
	return true


static func _unique_strings(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	var seen: Array = []
	for item: Variant in value:
		if typeof(item) != TYPE_STRING or item.is_empty() or seen.has(item):
			return false
		seen.append(item)
	return true
