extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_ai_waits_for_ambush_and_resumes_without_a_second_probability_draw() -> void:
	var state: Dictionary = _attack_state()
	var ambush: String = CardInstances.owned(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)[0]["instance_id"]
	GameStateManager.state = state
	var waiting: Dictionary = GameStateManager.run_action_for_ai(BOT)
	assert_true(waiting["ok"], str(waiting.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_false(FactionRuntime.pending(state).is_empty())
	assert_has(TestPlayers.find(state, BOT)["hand"], GameIds.CARD_THUG)
	assert_eq(state["random"]["step"], 1)
	var before: Dictionary = state.duplicate(true)
	assert_false(GameStateManager.advance_phase()["ok"])
	assert_false(GameStateManager.end_action_for_player(BOT)["ok"])
	assert_false(GameStateManager.discard_war_card(BOT, GameIds.CARD_THUG)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before)
	var defended: Dictionary = GameStateManager.resolve_pending_decision(HUMAN, ambush)
	assert_true(defended["ok"], str(defended.get("error")))
	state = GameStateManager.get_state_snapshot()
	assert_true(FactionRuntime.pending(state).is_empty())
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 10)
	assert_true(CardInstances.find(state, ambush).is_empty())
	assert_eq(TestPlayers.find(state, BOT)["hand"], [])
	assert_eq(state["random"]["step"], 1)
	assert_eq(state["active_action_player_id"], GameIds.PLAYER_AI_2)


func test_refusal_preserves_the_defense_and_resolves_the_same_attack_once() -> void:
	GameStateManager.state = _attack_state()
	assert_true(GameStateManager.run_action_for_ai(BOT)["ok"])
	var waiting: Dictionary = GameStateManager.get_state_snapshot()
	assert_false(GameStateManager.resolve_pending_decision(HUMAN, "card_999999")["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), waiting)
	var declined: Dictionary = GameStateManager.resolve_pending_decision(HUMAN)
	assert_true(declined["ok"], str(declined.get("error")))
	var state: Dictionary = GameStateManager.get_state_snapshot()
	assert_eq(TestPlayers.find(state, HUMAN)["nal"], 4)
	assert_eq(TestPlayers.find(state, BOT)["nal"], 6)
	assert_eq(CardInstances.owned(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH).size(), 1)
	assert_eq(state["random"]["step"], waiting["random"]["step"])
	assert_eq(TestPlayers.find(state, BOT)["hand"], [])


func test_normal_end_action_pauses_all_ai_and_finishes_the_phase_after_the_answer() -> void:
	var initial: Dictionary = _attack_state()
	initial["active_action_player_id"] = HUMAN
	GameStateManager.state = initial
	var ended: Dictionary = GameStateManager.end_action_for_player(HUMAN)
	assert_true(ended["ok"], str(ended.get("error")))
	var waiting: Dictionary = GameStateManager.get_state_snapshot()
	assert_true(FactionRuntime.pending(waiting)["ai_turn"]["auto_complete"])
	assert_eq(waiting["random"]["step"], 1)
	assert_false(GameStateManager.advance_phase()["ok"])
	var answered: Dictionary = GameStateManager.resolve_pending_decision(HUMAN)
	assert_true(answered["ok"], str(answered.get("error")))
	var state: Dictionary = GameStateManager.get_state_snapshot()
	assert_eq(state["current_phase"], PhaseIds.INCOME)
	assert_eq(state["round"], 2)
	assert_eq(state["random"]["step"], 1)
	assert_eq(TestPlayers.find(state, BOT)["hand"], [])
	assert_true(FactionRuntime.pending(state).is_empty())
	assert_true(GameStateValidator.validate_game_state(state)["ok"])


func _attack_state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.action_state("ambush_wait")
	for player: Dictionary in state["players"]:
		player["nal"] = 0
	TestPlayers.find(state, HUMAN)["nal"] = 10
	TestPlayers.find(state, BOT)["hand"].append(GameIds.CARD_THUG)
	state["active_action_player_id"] = BOT
	CardInstances.migrate(state)
	CardInstances.add(state, HUMAN, GameIds.CARD_GARAGE_AMBUSH)
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIProfileIds.BUILDER)
	for index: int in range(50):
		var seed_value: String = "ambush_wait_%d" % index
		var random_state: Dictionary = SeededRandom.create_random_state(seed_value)
		var draw: Dictionary = SeededRandom.next(random_state, "ai_%s_attack_probability_round_1" % BOT)
		if draw["value"] <= profile.attack_probability:
			state["game_seed"] = seed_value
			state["random"] = random_state
			break
	return state
