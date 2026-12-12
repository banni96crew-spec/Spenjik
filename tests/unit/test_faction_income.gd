extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN


func test_cup_fills_to_two_and_tithe_uses_live_consecrated_copies() -> void:
	var state: Dictionary = TestGameStateFactory.base_state("faction_income")
	CardInstances.migrate(state)
	var cup: String = CardInstances.add(state, HUMAN, GameIds.CARD_DONATION_CUP)
	CardInstances.add(state, HUMAN, GameIds.CARD_TITHE)
	var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT, 1)
	var house: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 3)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, portrait)["consecrated"] = true
	FactionRuntime.instance_state(state, house)["consecrated"] = true
	var before: Dictionary = state.duplicate(true)
	var preview: Dictionary = FactionIncome.preview(state, HUMAN)
	assert_eq(preview, {"wallet_income": 3, "cup_income": 1})
	assert_eq(state, before)
	var first: Dictionary = IncomeLogic.resolve_player(state, HUMAN)
	assert_true(first["ok"], str(first.get("error")))
	assert_eq(FactionRuntime.instance_state(first["state"], cup)["cup_nal"], 1)
	var second: Dictionary = FactionIncome.working_state(first["state"], HUMAN)
	assert_eq(FactionRuntime.instance_state(second, cup)["cup_nal"], 2)
	var third: Dictionary = FactionIncome.working_state(second, HUMAN)
	assert_eq(FactionRuntime.instance_state(third, cup)["cup_nal"], 2)
	CardInstances.remove(third, house)
	assert_eq(FactionIncome.preview(third, HUMAN)["wallet_income"], 2)
	CardInstances.remove(third, cup)
	assert_false(third["faction_effects"]["instances"].has(cup))


func test_common_fund_and_racket_apply_independent_protection_conditions() -> void:
	var state: Dictionary = TestGameStateFactory.base_state("fund_income")
	TestPlayers.find(state, HUMAN)["status_buildings"]["stash"] = 1
	CardInstances.migrate(state)
	CardInstances.add(state, HUMAN, GameIds.CARD_PROTECTION_RACKET)
	CardInstances.add(state, HUMAN, GameIds.CARD_COMMON_FUND)
	assert_eq(FactionIncome.preview(state, HUMAN)["wallet_income"], 1)
	CardInstances.add(state, HUMAN, GameIds.CARD_LOOKOUT)
	assert_eq(FactionIncome.preview(state, HUMAN)["wallet_income"], 3)
	FactionRuntime.ensure(state)
	state["round"] = 2
	state["faction_effects"]["players"][HUMAN]["last_defended_round"] = 1
	assert_eq(FactionIncome.preview(state, HUMAN)["wallet_income"], 4)
