class_name AIInstanceTargets


## Chooses the first target of the highest-priority economic kind without random draws.
static func saboteur(state: Dictionary, payload: Dictionary, priorities: Array[String]) -> Array[Dictionary]:
	var instances: Array[Dictionary] = InstanceCombat.targets(state, payload)
	for card_id: String in priorities:
		for instance: Dictionary in instances:
			if instance["card_id"] == card_id:
				payload["target_instance_id"] = instance["instance_id"]
				return [payload]
	if not instances.is_empty():
		payload["target_instance_id"] = instances[0]["instance_id"]
		return [payload]
	return []


static func add_first(state: Dictionary, payload: Dictionary) -> void:
	if not state.has("card_instances"):
		return
	var instances: Array[Dictionary] = CombatSelector.get_valid_instance_targets(state, payload)["targets"]
	if not instances.is_empty():
		payload["target_instance_id"] = instances[0]["instance_id"]
