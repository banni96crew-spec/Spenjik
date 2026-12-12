extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN


func after_each() -> void:
	GameStateManager.reset_game()


func test_market_ritual_belongs_to_one_copy_and_one_building_per_phase() -> void:
	var state: Dictionary = TestGameStateFactory.market_state("ritual_copies")
	CardInstances.migrate(state)
	var first: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 2)
	var second: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 2)
	var human: Dictionary = TestPlayers.find(state, HUMAN)
	human["vp"] = 4
	human["nal"] = 10
	GameStateManager.state = state
	var before: Dictionary = GameStateManager.get_state_snapshot()
	assert_true(GameStateManager.get_ritual_options(HUMAN)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)
	assert_true(GameStateManager.perform_ritual(HUMAN, first)["ok"])
	state = GameStateManager.get_state_snapshot()
	assert_eq(CardInstances.find(state, first)["vp"], 3)
	assert_eq(CardInstances.find(state, second)["vp"], 2)
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 7)
	before = state.duplicate(true)
	assert_false(GameStateManager.perform_ritual(HUMAN, second)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)
	state["round"] += 1
	state["market"]["round"] = state["round"]
	GameStateManager.state = state
	assert_true(GameStateManager.perform_ritual(HUMAN, second)["ok"])
	assert_eq(TestPlayers.find(GameStateManager.get_state_snapshot(), HUMAN)["vp"], 6)


func test_day_ceremony_uses_cup_and_attaches_vp_to_the_day() -> void:
	var state: Dictionary = TestGameStateFactory.market_state("day_ceremony")
	CardInstances.migrate(state)
	var portrait: String = CardInstances.add(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT, 1)
	var house: String = CardInstances.add(state, HUMAN, GameIds.CARD_MEETING_HOUSE, 3)
	var day: String = CardInstances.add(state, HUMAN, GameIds.CARD_APPARITION_DAY, 2)
	var cup: String = CardInstances.add(state, HUMAN, GameIds.CARD_DONATION_CUP)
	FactionRuntime.ensure(state)
	FactionRuntime.instance_state(state, portrait)["consecrated"] = true
	FactionRuntime.instance_state(state, house)["consecrated"] = true
	FactionRuntime.instance_state(state, cup)["cup_nal"] = 2
	TestPlayers.find(state, HUMAN)["nal"] = 2
	TestPlayers.find(state, HUMAN)["vp"] = 6
	var result: Dictionary = RitualLogic.perform(state, HUMAN, day)
	assert_true(result["ok"], str(result.get("error")))
	assert_eq(CardInstances.find(result["state"], day)["vp"], 5)
	assert_eq(TestPlayers.find(result["state"], HUMAN)["nal"], 0)
	assert_eq(FactionRuntime.instance_state(result["state"], cup)["cup_nal"], 0)
	assert_eq(result["state"]["random"], state["random"])
	assert_eq(result, RitualLogic.perform(state.duplicate(true), HUMAN, day))
