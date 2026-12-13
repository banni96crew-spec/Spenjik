extends GutTest

const BOT := GameIds.PLAYER_AI_1
const FIRST := GameIds.PLAYER_HUMAN
const SECOND := GameIds.PLAYER_AI_2


func test_each_lexicographic_level_beats_lower_metrics_without_random() -> void:
	for ranks: Array in [[[3, 0, 0], [2, 4, 7]], [[2, 3, 3], [2, 2, 8]], [[2, 2, 6], [2, 2, 5]]]:
		var state: Dictionary = FactionAITestStates.action(FactionIds.BROTHERS)
		_history(state, FIRST, ranks[0])
		_history(state, SECOND, ranks[1])
		var before: Dictionary = state.duplicate(true)
		assert_eq(AIProvocationLogic.tied_targets(state, BOT, [FIRST, SECOND]), [FIRST])
		var chosen: Dictionary = AIProvocationLogic.choose_target(state, BOT, [FIRST, SECOND])
		assert_true(chosen["ok"])
		assert_eq(chosen["selected"], FIRST)
		assert_eq(chosen["random"], state["random"])
		assert_eq(state, before)


func test_full_tie_randomizes_only_among_legal_equals_and_replays() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.BROTHERS)
	_history(state, FIRST, [2, 2, 5])
	_history(state, SECOND, [2, 2, 5])
	var before: Dictionary = state.duplicate(true)
	assert_eq(AIProvocationLogic.tied_targets(state, BOT, [FIRST, SECOND]), [FIRST, SECOND])
	assert_eq(state, before)
	var a: Dictionary = AIProvocationLogic.choose_target(state, BOT, [FIRST, SECOND])
	var b: Dictionary = AIProvocationLogic.choose_target(state.duplicate(true), BOT, [FIRST, SECOND])
	assert_eq(a, b)
	assert_has([FIRST, SECOND], a["selected"])
	assert_eq(a["random"]["step"], state["random"]["step"] + 1)
	assert_eq(AIProvocationLogic.choose_target(state, BOT, [SECOND])["selected"], SECOND)
	assert_eq(state, before)


func _history(state: Dictionary, actor: String, rank: Array) -> void:
	TestPlayers.find(state, actor)["hand"] = []
	for _copy: int in range(rank[0]): TestPlayers.find(state, actor)["hand"].append(GameIds.CARD_THUG)
	for index: int in range(rank[2]):
		var target: String = BOT if index < rank[1] else GameIds.PLAYER_AI_3
		state["combat_log"].append(GameStateFactory.create_combat_log_entry(LogEventTypes.ATTACK_BLOCKED, {
			"id": "log_%06d" % (state["combat_log"].size() + 1), "round": 1, "phase": PhaseIds.ACTION,
			"actor_id": actor, "target_id": target, "card_id": GameIds.CARD_THUG,
			"summary": "attack_blocked", "details": {"attacker_id": actor, "target_id": target, "card_id": GameIds.CARD_THUG,
				"mode": "", "modifiers": [], "engine_target_card_id": "", "cards_consumed": [GameIds.CARD_THUG], "block_source": GameIds.CARD_COPS},
		}))
