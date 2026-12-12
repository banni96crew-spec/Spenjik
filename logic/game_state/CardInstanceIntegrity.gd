class_name CardInstanceIntegrity


## Verifies that the existing counter-based consumers match the live instances.
static func is_consistent(state: Dictionary) -> bool:
	for player: Dictionary in state["players"]:
		var player_id: String = player["id"]
		for card_id: String in CardInstances.ENGINE_KEYS:
			var key: String = CardInstances.ENGINE_KEYS[card_id]
			if CardInstances.owned(state, player_id, card_id).size() != int(player["engine"][key]):
				return false
		for card_id: String in CardInstances.STATUS_KEYS:
			var key: String = CardInstances.STATUS_KEYS[card_id]
			if CardInstances.owned(state, player_id, card_id).size() != int(player["status_buildings"][key]):
				return false
		if not _defenses_match(state, player):
			return false
		if not FactionMarket.owner(state, player_id).get("table", {}).is_empty():
			return false
	return true


static func _defenses_match(state: Dictionary, player: Dictionary) -> bool:
	var player_id: String = player["id"]
	var defense: Dictionary = player["defense"]
	var expected := {
		GameIds.CARD_COPS: int(defense["cops_active"]),
		GameIds.CARD_JUDGE: int(defense["judge_state"] == DefenseStates.ACTIVE),
		GameIds.CARD_CARTEL: int(defense["cartel_state"] != DefenseStates.NONE),
	}
	for card_id: String in expected:
		if CardInstances.owned(state, player_id, card_id).size() != expected[card_id]:
			return false
	return true
