class_name CardInstances

const ENGINE_KEYS := {
	GameIds.CARD_INFORMANT: "informers",
	GameIds.CARD_LAUNDRY: "laundries",
	GameIds.CARD_ACCOUNTANT: "accountants",
	GameIds.CARD_BROTHEL: "brothel",
}
const STATUS_KEYS := {
	GameIds.CARD_STASH: "stash",
	GameIds.CARD_WORKSHOP: "workshop",
	GameIds.CARD_DISTRICT_CONTROL: "district_control",
}
const BASE_VP := {
	GameIds.CARD_STASH: 1,
	GameIds.CARD_WORKSHOP: 2,
	GameIds.CARD_DISTRICT_CONTROL: 3,
}

## Returns an isolated snapshot with the legacy representation converted.
static func working_copy(state: Dictionary) -> Dictionary:
	var working: Dictionary = state.duplicate(true)
	migrate(working)
	return working


static func remove_first(state: Dictionary, player_id: String, card_id: String) -> void:
	var instances: Array[Dictionary] = owned(state, player_id, card_id)
	if not instances.is_empty():
		remove(state, instances[0]["instance_id"])


## Converts the previous campaign representation on an isolated working state.
static func migrate(state: Dictionary) -> void:
	if state.has("card_instances") or typeof(state.get("players")) != TYPE_ARRAY:
		return
	state["card_instances"] = {"next_id": 1, "items": []}
	for player: Dictionary in state["players"]:
		var player_id: String = player["id"]
		for card_id: String in GameIds.CARD_IDS:
			var count: int = _base_count(player, card_id)
			for _index: int in range(count):
				add(state, player_id, card_id, int(BASE_VP.get(card_id, 0)))
		var table: Dictionary = FactionMarket.owner(state, player_id).get("table", {})
		for card_id: String in GameIds.CARD_IDS:
			if table.has(card_id):
				add(state, player_id, card_id, LegacyInstanceVp.contribution(state, player, card_id))
		table.clear()


## Adds an instance without reusing an identifier removed earlier in the match.
static func add(state: Dictionary, player_id: String, card_id: String, vp: int = 0) -> String:
	if not state.has("card_instances"):
		return ""
	var storage: Dictionary = state["card_instances"]
	var instance_id: String = "card_%06d" % storage["next_id"]
	storage["next_id"] += 1
	storage["items"].append({
		"instance_id": instance_id, "card_id": card_id,
		"owner_id": player_id, "vp": vp, "attached_to": "",
	})
	if state.has("faction_effects"):
		FactionRuntime.ensure(state)
	return instance_id


static func find(state: Dictionary, instance_id: String) -> Dictionary:
	for instance: Dictionary in state.get("card_instances", {}).get("items", []):
		if instance["instance_id"] == instance_id:
			return instance
	return {}


static func owned(state: Dictionary, player_id: String, card_id: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for instance: Dictionary in state.get("card_instances", {}).get("items", []):
		if instance["owner_id"] == player_id and (card_id.is_empty() or instance["card_id"] == card_id):
			result.append(instance)
	return result


## Returns the owner's economic cards in stable creation order.
static func economic_targets(state: Dictionary, player_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for instance: Dictionary in owned(state, player_id):
		var definition: CardDefinition = CardCatalog.get_by_id(instance["card_id"])
		if definition != null and definition.type == CardTypes.ENGINE:
			result.append(instance)
	return result


static func purchase_target(state: Dictionary, player_id: String, card_id: String) -> String:
	if card_id != GameIds.CARD_FRONT_COMPANY:
		return ""
	var targets: Array[Dictionary] = economic_targets(state, player_id)
	return "" if targets.is_empty() else targets[0]["instance_id"]


static func remove(state: Dictionary, instance_id: String) -> void:
	var items: Array = state["card_instances"]["items"]
	for index: int in range(items.size() - 1, -1, -1):
		if items[index]["instance_id"] == instance_id:
			items.remove_at(index)
	for instance: Dictionary in items:
		if instance["attached_to"] == instance_id:
			instance["attached_to"] = ""
	if state.has("faction_effects"):
		FactionRuntime.ensure(state)


static func is_valid(state: Dictionary) -> bool:
	var storage: Variant = state.get("card_instances")
	if typeof(storage) != TYPE_DICTIONARY or storage.size() != 2:
		return false
	if typeof(storage.get("next_id")) != TYPE_INT or storage["next_id"] < 1:
		return false
	if typeof(storage.get("items")) != TYPE_ARRAY:
		return false
	var seen: Dictionary = {}
	for instance: Variant in storage["items"]:
		if not _valid_instance(instance, storage["next_id"], seen):
			return false
		seen[instance["instance_id"]] = instance
	for instance: Dictionary in storage["items"]:
		var target_id: String = instance["attached_to"]
		if target_id.is_empty():
			continue
		if instance["card_id"] != GameIds.CARD_FRONT_COMPANY or not seen.has(target_id):
			return false
		var target: Dictionary = seen[target_id]
		var definition: CardDefinition = CardCatalog.get_by_id(target["card_id"])
		if target["owner_id"] != instance["owner_id"] or definition.type != CardTypes.ENGINE:
			return false
	return true


static func _valid_instance(instance: Variant, next_id: int, seen: Dictionary) -> bool:
	if typeof(instance) != TYPE_DICTIONARY or instance.size() != 5:
		return false
	for key: String in ["instance_id", "card_id", "owner_id", "vp", "attached_to"]:
		if not instance.has(key):
			return false
	if (
		typeof(instance["instance_id"]) != TYPE_STRING
		or typeof(instance["card_id"]) != TYPE_STRING
		or typeof(instance["owner_id"]) != TYPE_STRING
		or typeof(instance["attached_to"]) != TYPE_STRING
		or typeof(instance["vp"]) != TYPE_INT or instance["vp"] < 0
	):
		return false
	var id: String = instance["instance_id"]
	if not id.begins_with("card_") or not id.substr(5).is_valid_int():
		return false
	var number: int = int(id.substr(5))
	if number < 1 or number >= next_id or id != "card_%06d" % number or seen.has(id):
		return false
	var definition: CardDefinition = CardCatalog.get_by_id(instance["card_id"])
	return (
		definition != null and definition.destination == "table"
		and GameIds.PLAYER_IDS.has(instance["owner_id"])
	)


static func _base_count(player: Dictionary, card_id: String) -> int:
	if ENGINE_KEYS.has(card_id):
		return int(player["engine"][ENGINE_KEYS[card_id]])
	if STATUS_KEYS.has(card_id):
		return int(player["status_buildings"][STATUS_KEYS[card_id]])
	if card_id == GameIds.CARD_COPS:
		return int(player["defense"]["cops_active"])
	if card_id == GameIds.CARD_CARTEL:
		return int(player["defense"]["cartel_state"] != DefenseStates.NONE)
	if card_id == GameIds.CARD_JUDGE:
		return int(player["defense"]["judge_state"] == DefenseStates.ACTIVE)
	return 0
