class_name UIAttackTargets


static func populate(
	options: OptionButton, payload: Dictionary, definitions: Dictionary,
	instanced: bool, selected_id: String
) -> void:
	options.clear()
	options.add_item("Choose target card")
	var visible: bool = payload["card_id"] == GameIds.CARD_SABOTEUR or (
		instanced and payload["mode"] in [
			AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP, AttackModes.DESTROY_DISTRICT,
		]
	)
	options.get_parent().visible = visible
	options.visible = visible
	if not visible or str(payload["target_id"]).is_empty():
		return
	if instanced:
		var targets: Dictionary = GameStateManager.get_valid_instance_targets(payload)
		for target: Dictionary in targets.get("targets", []):
			options.add_item(str(target["title"]))
			options.set_item_metadata(options.item_count - 1, target["instance_id"])
	else:
		var targets: Dictionary = GameStateManager.get_valid_engine_targets(
			GameIds.PLAYER_HUMAN, payload["target_id"]
		)
		for card_id: String in targets.get("engine_target_card_ids", []):
			options.add_item(str(definitions.get(card_id, {}).get("title", card_id)))
			options.set_item_metadata(options.item_count - 1, card_id)
	for index: int in range(1, options.item_count):
		if str(options.get_item_metadata(index)) == selected_id:
			options.select(index)
			return
