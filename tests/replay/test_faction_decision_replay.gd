extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1


func after_each() -> void:
	GameStateManager.reset_game()


func test_accepted_and_declined_ai_defenses_replay_from_the_same_saved_snapshot() -> void:
	for accepted: bool in [true, false]:
		var fixture: GutTest = load("res://tests/integration/test_voluntary_defense.gd").new()
		var initial: Dictionary = fixture._attack_state()
		fixture.free()
		var traces: Array = []
		for _run: int in range(2):
			GameStateManager.state = bytes_to_var(var_to_bytes(initial))
			var attacked: Dictionary = GameStateManager.run_action_for_ai(BOT)
			assert_true(attacked["ok"])
			var waiting: Dictionary = GameStateManager.get_state_snapshot()
			GameStateManager.state = bytes_to_var(var_to_bytes(waiting))
			var ambush: String = CardInstances.owned(waiting, HUMAN, GameIds.CARD_GARAGE_AMBUSH)[0]["instance_id"]
			var responded: Dictionary = ReplayScriptRunner._dispatch("", {
				"operation": "resolve_pending_decision", "payload": {
					"player_id": HUMAN, "instance_id": ambush if accepted else "",
				},
			})
			assert_true(responded["ok"], str(responded.get("error")))
			traces.append(GameStateManager.get_state_snapshot())
		assert_eq(traces[0], traces[1])
		assert_eq(traces[0]["combat_log"], traces[1]["combat_log"])
		assert_eq(traces[0]["random"]["step"], 1)


func test_ritual_decision_replays_with_no_additional_random_steps() -> void:
	var initial: Dictionary = TestGameStateFactory.action_state("ritual_replay")
	TestPlayers.find(initial, HUMAN)["hand"] = [GameIds.CARD_ACCUSER]
	TestPlayers.find(initial, BOT)["vp"] = 1
	TestPlayers.find(initial, BOT)["nal"] = 2
	CardInstances.migrate(initial)
	var portrait: String = CardInstances.add(initial, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	for choice: String in ["", portrait]:
		var traces: Array = []
		for _run: int in range(2):
			GameStateManager.state = bytes_to_var(var_to_bytes(initial))
			assert_true(GameStateManager.execute_attack({
				"attacker_id": HUMAN, "target_id": BOT, "card_id": GameIds.CARD_ACCUSER,
			})["ok"])
			assert_true(GameStateManager.resolve_pending_decision(HUMAN, choice)["ok"])
			traces.append(GameStateManager.get_state_snapshot())
		assert_eq(traces[0], traces[1])
		assert_eq(traces[0]["random"], initial["random"])
