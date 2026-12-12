class_name FactionAuthority


## Reconciles each Authority's live protection bonus without accumulating VP.
static func refresh(state: Dictionary) -> void:
	for player_id: String in GameIds.PLAYER_IDS:
		var authorities: Array[Dictionary] = CardInstances.owned(
			state, player_id, GameIds.CARD_DISTRICT_AUTHORITY
		)
		if authorities.is_empty():
			continue
		var player: Dictionary = AttackValidator.find_player(state, player_id)
		var protected: Array[String] = BuildingProtection.protected_ids(state, player_id)
		for authority: Dictionary in authorities:
			var expected: int = 2 + int(protected.size() - int(protected.has(authority["instance_id"])) >= 2)
			var delta: int = expected - int(authority["vp"])
			if delta == 0:
				continue
			authority["vp"] = expected
			player["vp"] = maxi(0, int(player["vp"]) + delta)
			FactionEffectLog.append(state, player_id, GameIds.CARD_DISTRICT_AUTHORITY,
				"authority_bonus", {"instance_id": authority["instance_id"], "vp_delta": delta})
