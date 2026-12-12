extends GutTest


func test_card_catalog_has_exact_owner_membership() -> void:
	CatalogTestHelper.assert_exact_ids(
		self, CardCatalog.get_all_ids(), GameIds.CARD_IDS
	)
	assert_eq(CardCatalog.get_all().size(), 46)


func test_card_definitions_match_owner_data() -> void:
	var expected: Dictionary = {
		"informant": ["engine", 5, "table"],
		"laundry": ["engine", 8, "table"],
		"accountant": ["engine", 4, "table"],
		"brothel": ["engine", 6, "table"],
		"stash": ["status", 8, "table"],
		"workshop": ["status", 12, "table"],
		"district_control": ["status", 15, "table"],
		"cops": ["defense", 2, "table"],
		"cartel": ["defense", 6, "table"],
		"judge": ["defense", 3, "table"],
		"thug": ["war", 2, "hand"],
		"bruiser": ["war", 5, "hand"],
		"cleaner": ["war", 9, "hand"],
		"insider": ["war", 3, "hand"],
		"saboteur": ["war", 6, "hand"],
		"federal_raid": ["war", 14, "hand"],
		"raider": ["war", 2, "hand", "Raider"],
		"barricade": ["defense", 4, "table", "Barricade"],
		"stolen_goods_fence": ["engine", 7, "table", "Stolen Goods Fence"],
		"seized_warehouse": ["status", 10, "table", "Seized Warehouse"],
		"garage_ambush": ["defense", 5, "table", "Garage Ambush"],
		"trophy_salvage": ["engine", 7, "table", "Trophy Salvage"],
		"grand_heist": ["war", 14, "hand", "Grand Heist"],
		"lookout": ["defense", 3, "table", "Lookout"],
		"protection_racket": ["engine", 4, "table", "Protection Racket"],
		"home_courtyard": ["status", 8, "table", "Home Courtyard"],
		"garage_talk": ["war", 2, "hand", "Garage Talk"],
		"under_our_protection": ["defense", 3, "table", "Under Our Protection"],
		"common_fund": ["engine", 7, "table", "Common Fund"],
		"district_authority": ["status", 12, "table", "District Authority"],
		"stand_for_the_block": ["defense", 8, "table", "Stand for the Block"],
		"money_changer": ["engine", 4, "table", "Money Changer"],
		"fund_sign": ["status", 9, "table", "Fund Sign"],
		"fake_invoice": ["war", 2, "hand", "Fake Invoice"],
		"front_company": ["defense", 2, "table", "Front Company"],
		"controlling_stake": ["status", 12, "table", "Controlling Stake"],
		"shell_holding": ["defense", 5, "table", "Shell Holding"],
		"shadow_exchange": ["engine", 14, "table", "Shadow Exchange"],
		"leader_portrait": ["status", 5, "table", "Leader Portrait"],
		"accuser": ["war", 2, "hand", "Accuser"],
		"human_chain": ["defense", 2, "table", "Human Chain"],
		"donation_cup": ["engine", 3, "table", "Donation Cup"],
		"meeting_house": ["status", 12, "table", "Meeting House"],
		"excommunication": ["war", 5, "hand", "Excommunication"],
		"tithe": ["engine", 7, "table", "Tithe"],
		"apparition_day": ["status", 13, "table", "Apparition Day"],
	}
	for card_id: String in GameIds.CARD_IDS:
		var definition: CardDefinition = CardCatalog.get_by_id(card_id)
		assert_not_null(definition)
		assert_eq(
			[definition.type, definition.base_price, definition.destination],
			expected[card_id].slice(0, 3)
		)
		if expected[card_id].size() == 4:
			assert_eq(definition.title, expected[card_id][3], card_id)
		CatalogTestHelper.assert_display_text(
			self, definition.title, definition.effect_summary
		)


func test_faction_rewards_and_limits_match_owner_prd() -> void:
	var rewards: Dictionary = {
		"raiders": [
			"raider", "barricade", "stolen_goods_fence",
			"seized_warehouse", "cleaner", "garage_ambush",
			"trophy_salvage", "grand_heist",
		],
		"brothers": [
			"lookout", "protection_racket", "home_courtyard",
			"garage_talk", "under_our_protection", "common_fund",
			"district_authority", "stand_for_the_block",
		],
		"economists": [
			"money_changer", "fund_sign", "fake_invoice",
			"front_company", "laundry", "controlling_stake",
			"shell_holding", "shadow_exchange",
		],
		"fanatics": [
			"leader_portrait", "accuser", "human_chain",
			"donation_cup", "meeting_house", "excommunication",
			"tithe", "apparition_day",
		],
	}
	var limited_on_table := [
		"barricade", "stolen_goods_fence", "trophy_salvage", "protection_racket",
		"common_fund", "district_authority", "money_changer", "shell_holding",
		"donation_cup", "tithe",
	]
	var reward_ids: Array[String] = []
	for faction_id: String in rewards:
		var faction_rewards: Array = rewards[faction_id]
		var types: Array[String] = []
		for index: int in range(faction_rewards.size()):
			var card_id: String = faction_rewards[index]
			var definition: CardDefinition = CardCatalog.get_by_id(card_id)
			var is_leader: bool = index == 7
			reward_ids.append(card_id)
			if not types.has(definition.type):
				types.append(definition.type)
			assert_eq(definition.faction_id, faction_id, card_id)
			assert_eq(definition.quest_number, index + 1, card_id)
			assert_eq(definition.tier, 1 if index < 4 else 2, card_id)
			assert_eq(definition.requires_leader_victory(), is_leader, card_id)
			assert_eq(definition.max_purchases_per_match, 1 if is_leader else 0, card_id)
			assert_eq(
				definition.requires_faction_membership,
				is_leader or card_id == "under_our_protection", card_id
			)
			assert_eq(definition.max_per_player, 1 if card_id in limited_on_table else 0, card_id)
		assert_eq(types.size(), 4, faction_id)
	assert_eq(reward_ids.size(), 32)
	for definition: CardDefinition in CardCatalog.get_all():
		if definition.id not in reward_ids:
			assert_eq(definition.faction_id, "", definition.id)
			assert_eq(definition.tier, 0, definition.id)
			assert_eq(definition.quest_number, 0, definition.id)
			assert_eq(definition.max_per_player, 0, definition.id)
			assert_eq(definition.max_purchases_per_match, 0, definition.id)
			assert_false(definition.requires_faction_membership, definition.id)
			assert_false(definition.requires_leader_victory(), definition.id)


func test_unknown_card_id_is_safe_and_access_is_read_only() -> void:
	assert_false(CardCatalog.has_id("unknown_card"))
	assert_null(CardCatalog.get_by_id("unknown_card"))
	CatalogTestHelper.assert_catalog_access_is_read_only(
		self, CardCatalog.get_all, CardCatalog.get_all_ids
	)
