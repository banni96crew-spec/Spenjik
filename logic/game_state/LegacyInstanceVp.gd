class_name LegacyInstanceVp


## Recovers the purchase-time Authority bonus from the old match journal.
static func contribution(state: Dictionary, player: Dictionary, card_id: String) -> int:
	var vp: int = int(FactionPurchaseRules.STATUS_VP.get(card_id, 0))
	if card_id != GameIds.CARD_DISTRICT_AUTHORITY:
		return vp
	var holdings := {"stash": 0, "workshop": 0, "lookout": 0, "cartel": false}
	for entry: Dictionary in state.get("combat_log", []):
		if entry["event_type"] == LogEventTypes.CARD_PURCHASED and entry["actor_id"] == player["id"]:
			if entry["card_id"] == card_id:
				return vp + int(_protected_count(holdings) >= 2)
			_add_purchase(holdings, entry["card_id"])
		elif entry["target_id"] == player["id"]:
			if entry["event_type"] == LogEventTypes.ATTACK_BLOCKED:
				if entry["card_id"] == GameIds.CARD_CLEANER and entry["details"].get("block_source") == GameIds.CARD_CARTEL:
					holdings["cartel"] = false
			elif entry["event_type"] == LogEventTypes.ATTACK_EXECUTED:
				if entry["details"].get("mode") == AttackModes.DESTROY_STASH:
					holdings["stash"] = maxi(0, holdings["stash"] - 1)
				elif entry["details"].get("mode") == AttackModes.DESTROY_WORKSHOP:
					holdings["workshop"] = maxi(0, holdings["workshop"] - 1)
	# Authored legacy positions may have no journal. Use their explicit holdings.
	holdings["stash"] = player["status_buildings"]["stash"]
	holdings["workshop"] = player["status_buildings"]["workshop"]
	holdings["cartel"] = player["defense"]["cartel_state"] == DefenseStates.ACTIVE
	holdings["lookout"] = 0
	for owned_id: String in FactionMarket.owner(state, player["id"]).get("table", {}):
		if owned_id != card_id:
			_add_purchase(holdings, owned_id)
	return vp + int(_protected_count(holdings) >= 2)


static func _add_purchase(holdings: Dictionary, card_id: String) -> void:
	if card_id in InstanceCombat.STASH_IDS:
		holdings["stash"] += 1
	elif card_id in InstanceCombat.WORKSHOP_IDS:
		holdings["workshop"] += 1
	elif card_id == GameIds.CARD_LOOKOUT:
		holdings["lookout"] += 1
	elif card_id == GameIds.CARD_CARTEL:
		holdings["cartel"] = true


static func _protected_count(holdings: Dictionary) -> int:
	if holdings["cartel"]:
		return holdings["stash"] + holdings["workshop"]
	return mini(holdings["stash"], holdings["lookout"])
