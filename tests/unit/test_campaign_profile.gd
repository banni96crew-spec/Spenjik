extends GutTest

const HERO := "hero"
const OTHER := "other"
const RAIDERS := FactionIds.RAIDERS

var _store_path: String
var _session: CampaignSession
var _next_match := 0


func before_each() -> void:
	_store_path = ProjectSettings.globalize_path(
		"res://.godot/campaign-test-%d-%d.dat" % [get_instance_id(), Time.get_ticks_usec()]
	)
	_session = CampaignSession.new(CampaignProfileStore.new(_store_path))
	assert_true(_session.register_character(HERO)["ok"])
	_next_match = 0


func after_each() -> void:
	if FileAccess.file_exists(_store_path):
		DirAccess.remove_absolute(_store_path)


func test_loyalty_carries_half_points_and_ignores_duplicate_matches_after_reload() -> void:
	var first: Dictionary = _award(3)
	assert_eq(first["outcome"]["loyalty_halves_remaining"], 1)
	assert_eq(first["outcome"]["quest_number"], 0)
	var second: Dictionary = _award(2)
	assert_eq(second["outcome"]["quest_number"], 1)
	assert_eq(second["outcome"]["loyalty_halves_remaining"], 1)
	var fourth_place: Dictionary = _award(4)
	assert_eq(fourth_place["outcome"]["loyalty_halves_remaining"], 1)
	var third: Dictionary = _award(3)
	assert_eq(third["outcome"]["quest_number"], 2)
	assert_eq(third["outcome"]["loyalty_halves_remaining"], 0)
	_session = CampaignSession.new(CampaignProfileStore.new(_store_path))
	var repeated: Dictionary = _session.apply_match_result(_event(4, 3, RAIDERS, HERO))
	assert_true(repeated["duplicate"])
	assert_eq(repeated["outcome"], third["outcome"])
	assert_eq(_branch(RAIDERS)["active"], [1, 2])
	assert_eq(_branch(RAIDERS)["loyalty_halves"], 0)


func test_unfinished_quests_do_not_prevent_issuing_the_next_quest() -> void:
	for place: int in [1, 2, 2]:
		assert_true(_award(place)["ok"])
	assert_eq(_branch(RAIDERS)["active"], [1, 2, 3])
	assert_eq(_session.get_profile(HERO)["profile"]["unlocked_card_ids"], [])
	var completed: Dictionary = _session.confirm_quest("quest-1", HERO, RAIDERS, 1)
	assert_eq(completed["outcome"]["card_id"], "raider")
	_session = CampaignSession.new(CampaignProfileStore.new(_store_path))
	assert_true(_session.confirm_quest("quest-1", HERO, RAIDERS, 1)["duplicate"])
	assert_false(_session.confirm_quest("another-event", HERO, RAIDERS, 1)["ok"])
	assert_false(_session.confirm_quest("quest-1", HERO, RAIDERS, 2)["ok"])
	assert_eq(_session.get_profile(HERO)["profile"]["unlocked_card_ids"], ["raider"])


func test_profiles_membership_and_common_table_do_not_share_rewards() -> void:
	assert_true(_session.register_character(OTHER)["ok"])
	assert_true(_award(3)["ok"])
	assert_true(_award(3, FactionIds.FANATICS)["ok"])
	assert_eq(_branch(RAIDERS)["loyalty_halves"], 1)
	assert_eq(_branch(FactionIds.FANATICS)["loyalty_halves"], 1)
	assert_eq(_award(1, CampaignMatchContext.COMMON_TABLE)["outcome"]["quest_number"], 0)
	assert_eq(_award(1, RAIDERS, OTHER)["outcome"]["quest_number"], 1)
	assert_false(_session.confirm_quest("wrong-owner", HERO, RAIDERS, 1)["ok"])
	assert_true(_session.confirm_quest("other-quest", OTHER, RAIDERS, 1)["ok"])
	assert_eq(_session.get_profile(HERO)["profile"]["unlocked_card_ids"], [])
	assert_true(_session.register_character(HERO, FactionIds.BROTHERS)["ok"])
	assert_false(_session.register_character(HERO, FactionIds.FANATICS)["ok"])
	assert_eq(_award(1)["outcome"]["quest_number"], 0)
	assert_eq(_branch(RAIDERS)["loyalty_halves"], 1)
	assert_false(_session.apply_match_result(_event(4, 1, RAIDERS, HERO))["ok"])


func test_quest_limits_prune_pending_quests_but_preserve_earned_rewards() -> void:
	_issue(RAIDERS, 4)
	_complete_range(RAIDERS, 3)
	assert_eq(CampaignProfile.quest_limits(_session.get_profile(HERO)["profile"]), {
		"raiders": 8, "brothers": 8, "economists": 8, "fanatics": 8,
	})
	assert_true(_session.confirm_quest("raiders-4", HERO, RAIDERS, 4)["ok"])
	_issue(FactionIds.FANATICS, 3)
	_issue(FactionIds.ECONOMISTS, 3)
	# Quest three was completed before the remaining factions' limit dropped to two.
	assert_true(_session.confirm_quest("fanatics-3", HERO, FactionIds.FANATICS, 3)["ok"])
	_issue(FactionIds.BROTHERS, 3)
	_complete_range(FactionIds.BROTHERS, 3)
	assert_eq(_branch(FactionIds.ECONOMISTS)["active"], [1, 2])
	assert_false(_session.confirm_quest("cancelled", HERO, FactionIds.ECONOMISTS, 3)["ok"])
	assert_true(_session.confirm_quest("fanatics-1", HERO, FactionIds.FANATICS, 1)["ok"])
	_session = CampaignSession.new(CampaignProfileStore.new(_store_path))
	var profile: Dictionary = _session.get_profile(HERO)["profile"]
	assert_eq(CampaignProfile.quest_limits(profile), {
		"raiders": 8, "brothers": 3, "economists": 1, "fanatics": 2,
	})
	assert_eq(_branch(FactionIds.ECONOMISTS)["active"], [1])
	assert_has(profile["unlocked_card_ids"], "human_chain")
	assert_eq(_award(1, FactionIds.ECONOMISTS)["outcome"]["quest_number"], 0)


func test_eighth_quest_requires_a_confirmed_victory_and_there_is_no_ninth() -> void:
	_issue(RAIDERS, 8)
	assert_eq(_award(1)["outcome"]["quest_number"], 0)
	assert_false(_session.confirm_quest("unverified", HERO, RAIDERS, 8)["ok"])
	assert_true(_session.confirm_quest("victory", HERO, RAIDERS, 8, true)["ok"])
	var profile: Dictionary = _session.get_profile(HERO)["profile"]
	assert_eq(profile["leader_victories"], [RAIDERS])
	assert_eq(profile["unlocked_card_ids"], ["grand_heist"])


func test_failed_quest_write_keeps_the_quest_active_until_the_event_is_retried() -> void:
	assert_true(_award(1)["ok"])
	var pending_path: String = _store_path + ".tmp"
	assert_eq(DirAccess.make_dir_absolute(pending_path), OK)
	var failed: Dictionary = _session.confirm_quest("story-result", HERO, RAIDERS, 1)
	assert_eq(DirAccess.remove_absolute(pending_path), OK)
	assert_false(failed["ok"])
	assert_eq(_branch(RAIDERS)["active"], [1])
	assert_eq(_session.get_profile(HERO)["profile"]["unlocked_card_ids"], [])
	_session = CampaignSession.new(CampaignProfileStore.new(_store_path))
	var committed: Dictionary = _session.confirm_quest("story-result", HERO, RAIDERS, 1)
	assert_true(committed["ok"])
	assert_false(committed["duplicate"])
	assert_eq(committed["outcome"]["card_id"], "raider")
	assert_eq(_branch(RAIDERS)["completed"], [1])


func _issue(faction: String, count: int) -> void:
	for index: int in range(1, count + 1):
		assert_eq(_award(1, faction)["outcome"]["quest_number"], index)


func _complete_range(faction: String, count: int) -> void:
	for index: int in range(1, count + 1):
		assert_true(_session.confirm_quest("%s-%d" % [faction, index], HERO, faction, index)["ok"])


func _award(place: int, table: String = RAIDERS, character: String = HERO) -> Dictionary:
	_next_match += 1
	return _session.apply_match_result(_event(_next_match, place, table, character))


func _event(id: int, place: int, table: String, character: String) -> Dictionary:
	return {
		"match_id": "match-%d" % id, "place": place, "table_id": table,
		"character_id": character, "reward_eligible": table != CampaignMatchContext.COMMON_TABLE,
	}


func _branch(faction: String) -> Dictionary:
	return _session.get_profile(HERO)["profile"]["branches"][faction]
