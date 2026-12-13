extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const BOT := GameIds.PLAYER_AI_1
var _campaign: CampaignSession
var _path: String


func before_each() -> void:
	_campaign = GameStateManager.campaign
	_path = ProjectSettings.globalize_path("res://.godot/faction-ai-replay-%d.dat" % get_instance_id())
	GameStateManager.campaign = CampaignSession.new(CampaignProfileStore.new(_path))
	assert_true(GameStateManager.campaign.register_character("hero", FactionIds.FANATICS)["ok"])


func after_each() -> void:
	GameStateManager.reset_game()
	GameStateManager.campaign = _campaign
	if FileAccess.file_exists(_path): DirAccess.remove_absolute(_path)


func test_fifteen_rounds_replay_markets_instances_scores_logs_and_saved_human_answers() -> void:
	var initial: Dictionary = _initial()
	assert_true(GameStateValidator.validate_game_state(initial)["ok"])
	var first: Dictionary = FactionAIReplayDriver.play(initial)
	assert_true(first["ok"], str(first.get("error")) + str(first.get("command")))
	if not first["ok"]: return
	var event := {"match_id": "profile-change", "character_id": "hero", "table_id": FactionIds.FANATICS, "place": 1, "reward_eligible": true}
	# Profile changes after the recorded initial rights must not affect replay.
	assert_true(GameStateManager.campaign.apply_match_result(event)["ok"])
	assert_true(GameStateManager.campaign.confirm_quest("profile-change-quest", "hero", FactionIds.FANATICS, 1)["ok"])
	var profile_before: Dictionary = GameStateManager.campaign.get_profile("hero").duplicate(true)
	var second: Dictionary = FactionAIReplayDriver.play(initial, true)
	assert_true(second["ok"], str(second.get("error")) + str(second.get("command")))
	if not second["ok"]: return
	assert_true(first["last_result"].has("campaign_result"))
	assert_false(second["last_result"].has("campaign_result"))
	assert_eq(first["commands"], second["commands"])
	assert_eq(first["checkpoints"], second["checkpoints"])
	assert_eq(FactionAIReplayDriver.comparable(first["state"]), FactionAIReplayDriver.comparable(second["state"]))
	assert_eq(GameStateManager.campaign.get_profile("hero"), profile_before)
	var state: Dictionary = second["state"]
	assert_eq(state["current_phase"], PhaseIds.GAME_OVER)
	assert_eq(state["round"], 15)
	assert_eq(state["game_result"]["placement_ids"].size(), 4)
	assert_true(first["commands"].any(func(command: Dictionary) -> bool: return command["operation"] == "resolve_pending_decision"))
	assert_true(first["commands"].any(func(command: Dictionary) -> bool: return command["operation"] == "perform_ritual"))
	var heists: Array = state["combat_log"].filter(func(entry: Dictionary) -> bool: return entry["details"].get("effect_id") == "grand_heist_declared")
	assert_gt(heists.size(), 0)
	var consumed: int = 0
	for entry: Dictionary in state["combat_log"]:
		if entry["round"] == 1 and entry["actor_id"] == BOT and entry["event_type"] in [LogEventTypes.ATTACK_EXECUTED, LogEventTypes.ATTACK_BLOCKED]:
			consumed += entry["details"]["cards_consumed"].count(GameIds.CARD_GRAND_HEIST)
	assert_eq(consumed, 1)


func _initial() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.base_state("faction_full")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "full-faction-match", "character_id": "hero", "table_id": CampaignMatchContext.COMMON_TABLE,
		"bot_factions": {BOT: FactionIds.RAIDERS, GameIds.PLAYER_AI_2: FactionIds.BROTHERS, GameIds.PLAYER_AI_3: FactionIds.ECONOMISTS},
	}, {"faction_id": FactionIds.FANATICS, "unlocked_card_ids": CampaignMatchContext.faction_card_ids(FactionIds.FANATICS)})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	CardInstances.migrate(state)
	FactionAITestStates.give(state, HUMAN, GameIds.CARD_LEADER_PORTRAIT)
	FactionAITestStates.give(state, HUMAN, GameIds.CARD_MEETING_HOUSE)
	FactionAITestStates.give(state, HUMAN, GameIds.CARD_HUMAN_CHAIN)
	TestPlayers.find(state, HUMAN)["hand"] = [GameIds.CARD_THUG]
	TestPlayers.find(state, BOT)["hand"] = [GameIds.CARD_GRAND_HEIST, GameIds.CARD_CLEANER]
	for index: int in range(1000):
		var seed_value: String = "faction_full_%d" % index
		state["game_seed"] = seed_value
		state["random"] = SeededRandom.create_random_state(seed_value)
		var market: Dictionary = MarketLogic.resolve_income_and_enter_market(state)
		if market["ok"] and SeededRandom.next(market["state"]["random"])["value"] <= AIProfileCatalog.get_by_id(AIProfileIds.BUILDER).attack_probability:
			break
	return state
