extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
const SECOND := GameIds.PLAYER_AI_2


func test_forced_grand_heist_resolves_the_mark_then_a_different_opponent() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("forced_heist")
	TestPlayers.find(state, HUMAN)["status_buildings"]["stash"] = 1
	TestPlayers.find(state, HUMAN)["vp"] = 1
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_GRAND_HEIST]
	TestPlayers.find(state, SECOND)["nal"] = 20
	CardInstances.migrate(state)
	var mark: String = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH)[0]["instance_id"]
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_UNDER_OUR_PROTECTION)
	state = ProvocationLogic.activate(state, HUMAN, source, [mark], BOT)["state"]
	state["active_action_player_id"] = BOT
	var payload := {"attacker_id": BOT, "card_id": GameIds.CARD_GRAND_HEIST, "targets": [
		{"target_id": HUMAN, "mode": AttackModes.DESTROY_STASH, "target_instance_id": mark},
		{"target_id": SECOND, "mode": AttackModes.STEAL_NAL},
	]}
	var before: Dictionary = state.duplicate(true)
	var preview: Dictionary = CombatEngine.get_combat_preview(state, payload)
	assert_true(preview["ok"], str(preview.get("error")))
	assert_eq(state, before)
	var resolved: Dictionary = CombatEngine.resolve_attack(state, payload)
	assert_true(resolved["ok"], str(resolved.get("error")))
	assert_true(CardInstances.find(resolved["state"], mark).is_empty())
	assert_eq(TestPlayers.find(resolved["state"], SECOND)["nal"], 12)
	assert_true(ProvocationLogic.effects(resolved["state"]).is_empty())
	assert_eq(resolved["state"]["random"], state["random"])


func test_game_over_expires_provocation_before_recording_final_authority_vp() -> void:
	var state: Dictionary = TestGameStateFactory.action_state("terminal_provocation", 15)
	TestPlayers.find(state, HUMAN)["status_buildings"]["stash"] = 2
	TestPlayers.find(state, HUMAN)["vp"] = 4
	CardInstances.migrate(state)
	var authority: String = CardInstances.add(state, HUMAN, GameIds.CARD_DISTRICT_AUTHORITY, 2)
	var source: String = CardInstances.add(state, HUMAN, GameIds.CARD_STAND_FOR_THE_BLOCK)
	var marks: Array = CardInstances.owned(state, HUMAN, GameIds.CARD_STASH).map(func(item: Dictionary) -> String: return item["instance_id"])
	state = ProvocationLogic.activate(state, HUMAN, source, marks)["state"]
	assert_eq(CardInstances.find(state, authority)["vp"], 3)
	for player: Dictionary in state["players"]:
		player["action_done"] = true
	state["active_action_player_id"] = ""
	var ended: Dictionary = GamePhaseController.enter_game_over_phase(state)
	assert_true(ended["ok"], str(ended.get("error")))
	assert_true(ProvocationLogic.effects(ended["state"]).is_empty())
	assert_eq(TestPlayers.find(ended["state"], HUMAN)["vp"], 4)
	assert_eq(ended["state"]["game_result"]["final_scores"][0]["vp"], 4)
	assert_eq(CardInstances.find(ended["state"], authority)["vp"], 2)
