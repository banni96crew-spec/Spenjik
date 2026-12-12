extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func test_federal_raid_removes_every_day_contribution_without_rebuild_right() -> void:
	for count: int in range(3):
		var state: Dictionary = TestGameStateFactory.market_state("day_%d" % count)
		CardInstances.migrate(state)
		var day: String = CardInstances.add(state, HUMAN, GameIds.CARD_APPARITION_DAY, 2)
		TestPlayers.find(state, HUMAN)["nal"] = 10
		TestPlayers.find(state, HUMAN)["vp"] = 2 + count
		FactionRuntime.ensure(state)
		for _index: int in range(count):
			var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT, 1)
			FactionRuntime.instance_state(state, portrait)["consecrated"] = true
		var ritual: Dictionary = RitualLogic.perform(state, HUMAN, day)
		assert_true(ritual["ok"], str(ritual.get("error")))
		assert_eq(CardInstances.find(ritual["state"], day)["vp"], 3 + count)
		state = ritual["state"]
		state["current_phase"] = PhaseIds.ACTION
		state["action_order"] = GameIds.PLAYER_IDS.duplicate()
		state["active_action_player_id"] = BOT
		TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_FEDERAL_RAID]
		var raided: Dictionary = CombatEngine.resolve_attack(state, {
			"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_FEDERAL_RAID,
			"mode": AttackModes.DESTROY_DISTRICT, "target_instance_id": day,
		})
		assert_true(raided["ok"], str(raided.get("error")))
		assert_eq(TestPlayers.find(raided["state"], HUMAN)["vp"], count)
		assert_false(TestPlayers.find(raided["state"], HUMAN)["status_buildings"]["can_rebuild_district_for_8"])
		assert_true(CardInstances.find(raided["state"], day).is_empty())


func test_ritual_rejects_wrong_phase_repeat_unaffordable_copy_and_purchase_round_day() -> void:
	var state: Dictionary = TestGameStateFactory.market_state("ritual_boundaries")
	CardInstances.migrate(state)
	var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	var day: String = CardInstances.add(state, HUMAN, GameIds.CARD_APPARITION_DAY, 2)
	TestPlayers.find(state, HUMAN)["purchased_this_round"] = [GameIds.CARD_APPARITION_DAY]
	TestPlayers.find(state, HUMAN)["nal"] = 10
	var before: Dictionary = state.duplicate(true)
	assert_false(RitualLogic.perform(state, HUMAN, day)["ok"])
	assert_eq(state, before)
	state["current_phase"] = PhaseIds.INCOME
	assert_false(RitualLogic.perform(state, HUMAN, portrait)["ok"])
	state["current_phase"] = PhaseIds.MARKET
	TestPlayers.find(state, HUMAN)["nal"] = 1
	before = state.duplicate(true)
	assert_false(RitualLogic.perform(state, HUMAN, portrait)["ok"])
	assert_eq(state, before)
	TestPlayers.find(state, HUMAN)["nal"] = 2
	var performed: Dictionary = RitualLogic.perform(state, HUMAN, portrait)
	assert_true(performed["ok"])
	state = performed["state"]
	state["round"] = 2
	state["market"]["round"] = 2
	TestPlayers.find(state, HUMAN)["nal"] = 10
	before = state.duplicate(true)
	assert_false(RitualLogic.perform(state, HUMAN, portrait)["ok"])
	assert_eq(state, before)


func test_destroying_a_full_cup_discards_its_balance_without_wallet_income() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("destroy_cup")
	CardInstances.migrate(state)
	var cup: String = CardInstances.add(state, HUMAN, GameIds.CARD_DONATION_CUP)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, cup)["cup_nal"] = 2
	state["active_action_player_id"] = BOT
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_SABOTEUR]
	var wallet: int = TestPlayers.find(state, HUMAN)["nal"]
	var destroyed: Dictionary = CombatEngine.resolve_attack(state, {
		"attacker_id": BOT, "target_id": HUMAN, "card_id": GameIds.CARD_SABOTEUR,
		"target_instance_id": cup,
	})
	assert_true(destroyed["ok"], str(destroyed.get("error")))
	assert_eq(TestPlayers.find(destroyed["state"], HUMAN)["nal"], wallet)
	assert_false(destroyed["state"]["faction_effects"]["instances"].has(cup))
	assert_true(CardInstances.find(destroyed["state"], cup).is_empty())
