extends GutTest

const ReplayScenarios = preload("res://tests/fixtures/ReplayScenarios.gd")
const HERO := "hero"
const RAIDERS := FactionIds.RAIDERS

var _original_campaign: CampaignSession
var _store_path: String


func before_each() -> void:
	_original_campaign = GameStateManager.campaign
	GameStateManager.reset_game()
	_store_path = ProjectSettings.globalize_path(
		"res://.godot/campaign-flow-%d-%d.dat" % [get_instance_id(), Time.get_ticks_usec()]
	)
	_reload_campaign()
	assert_true(GameStateManager.campaign.register_character(HERO)["ok"])


func after_each() -> void:
	GameStateManager.reset_game()
	GameStateManager.campaign = _original_campaign
	if FileAccess.file_exists(_store_path):
		DirAccess.remove_absolute(_store_path)


func test_raider_table_quest_unlocks_a_card_for_the_next_match() -> void:
	var started: Dictionary = GameStateManager.start_new_game(_config("first-match"))
	assert_true(started["ok"], str(started))
	if not started["ok"]:
		return
	var participants: Dictionary = started["state"]["campaign_context"]["participants"]
	assert_does_not_have(participants[GameIds.PLAYER_HUMAN]["available_card_ids"], GameIds.CARD_RAIDER)
	for bot_id: String in GameIds.AI_PLAYER_IDS:
		assert_eq(participants[bot_id]["faction_id"], RAIDERS)
		assert_eq(participants[bot_id]["available_card_ids"].size(), 22)
	assert_true(GameStateManager.advance_phase()["ok"])
	var before_denial: Dictionary = GameStateManager.get_state_snapshot()
	assert_false(GameStateManager.buy_card(GameIds.PLAYER_HUMAN, GameIds.CARD_RAIDER)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), before_denial)
	var final: Dictionary = _play_full_match()
	assert_true(final["ok"], str(final.get("error")))
	if not final["ok"]:
		return
	var result: Dictionary = final.get("campaign_result", {})
	assert_eq(GameStateManager.get_current_phase(), PhaseIds.GAME_OVER)
	assert_eq(GameStateManager.get_round(), 15)
	assert_true(result.get("ok", false), str(result))
	if not result.get("ok", false):
		return
	assert_eq(result["outcome"]["quest_number"], 1, str(result["outcome"]))
	var reward: Dictionary = GameStateManager.campaign.confirm_quest("story-1", HERO, RAIDERS, 1)
	assert_true(reward["ok"], str(reward))
	if not reward["ok"]:
		return
	assert_eq(reward["outcome"]["card_id"], GameIds.CARD_RAIDER)
	_reload_campaign()
	var next: Dictionary = GameStateManager.start_new_game(_config("second-match"))
	assert_true(next["ok"], str(next.get("error")))
	if next["ok"]:
		assert_has(
			next["state"]["campaign_context"]["participants"][GameIds.PLAYER_HUMAN]["available_card_ids"],
			GameIds.CARD_RAIDER
		)
		_assert_raider_purchase()


func _assert_raider_purchase() -> void:
	var human: String = GameIds.PLAYER_HUMAN
	assert_true(GameStateManager.advance_phase()["ok"])
	var view: Dictionary = GameStateManager.get_market_view(human)["view"]
	assert_eq(view["faction_slots"], [GameIds.CARD_RAIDER, ""])
	var price: Dictionary = GameStateManager.get_card_price_preview(human, GameIds.CARD_RAIDER)
	assert_true(price["ok"])
	var before: Dictionary = GameStateManager.get_state_snapshot()
	var bought: Dictionary = GameStateManager.buy_card(human, GameIds.CARD_RAIDER)
	assert_true(bought["ok"], str(bought.get("error")))
	var after: Dictionary = GameStateManager.get_state_snapshot()
	var player: Dictionary = TestPlayers.find(after, human)
	assert_eq(player["nal"], view["nal"] - price["final_price"])
	assert_has(player["hand"], GameIds.CARD_RAIDER)
	assert_eq(GameStateManager.get_market_view(human)["view"]["faction_slots"], ["", ""])
	assert_eq(after["random"], before["random"])


func test_match_write_failure_remains_retryable_after_reset_and_switch() -> void:
	assert_true(GameStateManager.campaign.register_character("other")["ok"])
	var started: Dictionary = GameStateManager.start_new_game(_config("retry-match"))
	assert_true(started["ok"], str(started))
	if not started["ok"]:
		return
	var pending_path: String = _store_path + ".tmp"
	assert_eq(DirAccess.make_dir_absolute(pending_path), OK)
	_stage_winning_final_turn(started["state"])
	var ended: Dictionary = GameStateManager.advance_phase()
	assert_eq(DirAccess.remove_absolute(pending_path), OK)
	assert_true(ended["ok"])
	assert_false(ended["campaign_result"]["ok"])
	assert_eq(GameStateManager.get_current_phase(), PhaseIds.GAME_OVER)
	assert_eq(_hero_branch()["active"], [])
	GameStateManager.reset_game()
	assert_true(GameStateManager.start_new_game(_config("other-match", "other"))["ok"])
	var retry: Dictionary = GameStateManager.campaign.retry_match_result("retry-match")
	assert_true(retry["ok"], str(retry))
	assert_eq(_hero_branch()["active"], [1])
	assert_eq(GameStateManager.campaign.get_pending_results(), {})
	assert_eq(GameStateManager.campaign.get_profile("other")["profile"]["branches"][RAIDERS]["active"], [])
	_reload_campaign()
	assert_eq(_hero_branch()["active"], [1])


func test_bad_context_preserves_current_game_and_play_permission_is_separate() -> void:
	assert_true(GameStateManager.campaign.register_character(HERO, FactionIds.FANATICS)["ok"])
	var started: Dictionary = GameStateManager.start_new_game(_config("foreign-table"))
	assert_true(started["ok"], str(started))
	if not started["ok"]:
		return
	assert_false(started["state"]["campaign_context"]["reward_eligible"])
	var invalid: Dictionary = _config("invalid")
	invalid["campaign"]["bot_factions"] = {GameIds.PLAYER_AI_1: FactionIds.BROTHERS}
	assert_false(GameStateManager.start_new_game(invalid)["ok"])
	assert_eq(GameStateManager.get_state_snapshot(), started["state"])
	_stage_winning_final_turn(started["state"])
	assert_true(GameStateManager.advance_phase()["ok"])
	assert_eq(_hero_branch()["active"], [])
	var public_table: Dictionary = _config("public")
	public_table["campaign"]["table_id"] = CampaignMatchContext.COMMON_TABLE
	public_table["campaign"]["bot_factions"] = {
		GameIds.PLAYER_AI_1: RAIDERS, GameIds.PLAYER_AI_2: FactionIds.FANATICS,
		GameIds.PLAYER_AI_3: FactionIds.ECONOMISTS,
	}
	var public_match: Dictionary = GameStateManager.start_new_game(public_table)
	assert_true(public_match["ok"], str(public_match))
	if public_match["ok"]:
		var participants: Dictionary = public_match["state"]["campaign_context"]["participants"]
		assert_eq(participants[GameIds.PLAYER_AI_3]["faction_id"], FactionIds.ECONOMISTS)


func test_replay_uses_original_access_and_never_awards_progress() -> void:
	var config: Dictionary = _config("original")
	var original: Dictionary = GameStateManager.start_new_game(config)
	assert_true(original["ok"], str(original))
	if not original["ok"]:
		return
	var context: Dictionary = original["state"]["campaign_context"]
	assert_true(GameStateManager.campaign.register_character(HERO, FactionIds.FANATICS)["ok"])
	var replay_config: Dictionary = config.duplicate(true)
	replay_config.erase("campaign")
	replay_config["campaign_replay"] = context
	var replay: Dictionary = GameStateManager.start_new_game(replay_config)
	assert_true(replay["ok"], str(replay))
	if not replay["ok"]:
		return
	assert_eq(replay["state"], original["state"])
	_stage_winning_final_turn(replay["state"])
	var ended: Dictionary = GameStateManager.advance_phase()
	assert_true(ended["ok"])
	assert_false(ended.has("campaign_result"))
	assert_eq(GameStateManager.campaign.get_pending_results(), {})
	assert_eq(_hero_branch()["active"], [])


func _play_full_match() -> Dictionary:
	var result: Dictionary = {}
	for _round_number: int in range(1, 16):
		if GameStateManager.get_current_phase() == PhaseIds.INCOME:
			result = GameStateManager.advance_phase()
			if not result["ok"]:
				return result
		for card_id: String in [GameIds.CARD_STASH, GameIds.CARD_ACCOUNTANT, GameIds.CARD_WORKSHOP, GameIds.CARD_DISTRICT_CONTROL]:
			if GameStateManager.get_purchase_disabled_reason(GameIds.PLAYER_HUMAN, card_id) == "":
				assert_true(GameStateManager.buy_card(GameIds.PLAYER_HUMAN, card_id)["ok"])
		result = GameStateManager.end_market_for_player(GameIds.PLAYER_HUMAN)
		if not result["ok"]:
			return result
		if GameStateManager.get_current_phase() == PhaseIds.ACTION:
			result = GameStateManager.end_action_for_player(GameIds.PLAYER_HUMAN)
			if not result["ok"]:
				return result
		if GameStateManager.get_current_phase() == PhaseIds.STREET_DEAL:
			result = _resolve_street_deal()
			if not result["ok"]:
				return result
	return result


func _resolve_street_deal() -> Dictionary:
	var human_id: String = GameIds.PLAYER_HUMAN
	var deal: Dictionary = GameStateManager.get_street_deal_view(human_id)["view"]["street_deal"]
	var result := {"ok": false, "error": ValidationErrors.STREET_DEAL_CHOICE_UNAVAILABLE}
	for option: String in [StreetDealOptionIds.OPTION_B, StreetDealOptionIds.OPTION_A]:
		if deal["option_availability"].get(option) != ValidationErrors.OK:
			continue
		result = GameStateManager.select_street_deal({
			"player_id": human_id, "deal_id": deal["current_deal_id"], "option_id": option,
		})
		break
	if not result["ok"]:
		return result
	var offer: Dictionary = result["contact_offer"]
	if not offer.is_empty():
		var chosen: Dictionary = GameStateManager.select_contact({
			"player_id": human_id, "contact_id": offer["contact_offer_ids"][0],
		})
		if not chosen["ok"] or GameStateManager.get_current_phase() != PhaseIds.STREET_DEAL:
			return chosen
	return GameStateManager.advance_phase()


func _stage_winning_final_turn(started: Dictionary) -> void:
	var state: Dictionary = TestGameStateFactory.completed_action_state(15, started["game_seed"])
	state["campaign_context"] = started["campaign_context"].duplicate(true)
	state["faction_market"] = started["faction_market"].duplicate(true)
	FactionMarket.refresh(state)
	TestPlayers.find(state, GameIds.PLAYER_HUMAN)["vp"] = 20
	GameStateManager.state = state


func _config(match_id: String, character_id: String = HERO) -> Dictionary:
	var config: Dictionary = ReplayScenarios.setup_command()["payload"]
	config["game_seed"] = ReplayScenarios.REPLAY_SEED
	config["campaign"] = {"match_id": match_id, "character_id": character_id, "table_id": RAIDERS}
	return config


func _hero_branch() -> Dictionary:
	return GameStateManager.campaign.get_profile(HERO)["profile"]["branches"][RAIDERS]


func _reload_campaign() -> void:
	GameStateManager.campaign = CampaignSession.new(CampaignProfileStore.new(_store_path))
