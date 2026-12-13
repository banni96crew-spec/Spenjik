class_name FactionAITestStates

const BOT := GameIds.PLAYER_AI_1


static func market(faction: String, round_number: int = 1) -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("faction_ai", round_number)
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "faction_ai", "character_id": "hero", "table_id": faction,
	}, {"faction_id": "", "unlocked_card_ids": []})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	CardInstances.migrate(state)
	return state


static func action(faction: String, hand: Array = []) -> Dictionary:
	var state: Dictionary = market(faction)
	state["current_phase"] = PhaseIds.ACTION
	state["action_order"] = GameIds.PLAYER_IDS.duplicate()
	state["active_action_player_id"] = BOT
	TestPlayers.find(state, BOT)["hand"] = hand.duplicate()
	TestPlayers.find(state, GameIds.PLAYER_HUMAN)["action_done"] = true
	return state


static func give(state: Dictionary, owner: String, card_id: String, vp: int = -1) -> String:
	var player: Dictionary = TestPlayers.find(state, owner)
	var contribution: int = AIFactionPolicy.purchase_vp(card_id) if vp < 0 else vp
	if CardInstances.ENGINE_KEYS.has(card_id):
		var key: String = CardInstances.ENGINE_KEYS[card_id]
		if typeof(player["engine"][key]) == TYPE_BOOL: player["engine"][key] = true
		else: player["engine"][key] += 1
	if CardInstances.STATUS_KEYS.has(card_id): player["status_buildings"][CardInstances.STATUS_KEYS[card_id]] += 1
	match card_id:
		GameIds.CARD_CARTEL: player["defense"]["cartel_state"] = DefenseStates.ACTIVE
		GameIds.CARD_COPS: player["defense"]["cops_active"] = true
		GameIds.CARD_JUDGE: player["defense"]["judge_state"] = DefenseStates.ACTIVE
	player["vp"] += contribution
	return CardInstances.add(state, owner, card_id, contribution)


static func offer(state: Dictionary, owner: String, card_id: String) -> void:
	var personal: Dictionary = FactionMarket.owner(state, owner)
	var pool: Array = personal["slots"] + personal["deck"] + personal["discard"]
	pool = pool.filter(func(id: String) -> bool: return not id.is_empty() and id != card_id)
	personal["slots"] = [card_id, ""]
	personal["deck"] = pool
	personal["discard"] = []


static func passing_roll(state: Dictionary, player_id: String = BOT) -> void:
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIBotController.get_ai_boss_state(state, player_id)["profile_id"])
	for index: int in range(1000):
		var seed_value: String = "faction_pass_%d" % index
		var random_state: Dictionary = SeededRandom.create_random_state(seed_value)
		if SeededRandom.next(random_state)["value"] <= profile.attack_probability:
			state["game_seed"] = seed_value
			state["random"] = random_state
			return
