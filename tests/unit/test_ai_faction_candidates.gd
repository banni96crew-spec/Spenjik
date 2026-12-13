extends GutTest

const BOT := GameIds.PLAYER_AI_1
const HUMAN := GameIds.PLAYER_HUMAN


func test_each_faction_includes_legal_unscored_cards_and_preserves_reserve() -> void:
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIProfileIds.BUILDER)
	for faction: String in FactionIds.ALL:
		var state: Dictionary = FactionAITestStates.market(faction)
		TestPlayers.find(state, BOT)["nal"] = 30
		var before: Dictionary = state.duplicate(true)
		var built: Dictionary = AIPurchaseLogic.build_purchase_candidates(state, BOT, profile)
		assert_false(built["candidates"].is_empty(), faction)
		for item: Dictionary in built["candidates"]:
			assert_true(FactionMarket.can_access(state, BOT, item["card_id"]))
			assert_true(MarketLogic.can_buy_card(state, BOT, item["card_id"], item["target_instance_id"])["ok"])
			assert_gte(item["reserve_after_purchase"], profile.minimum_reserve_nal)
		assert_eq(state, before)
		TestPlayers.find(state, BOT)["nal"] = 0
		assert_true(AIPurchaseLogic.build_purchase_candidates(state, BOT, profile)["candidates"].is_empty())


func test_attack_candidates_require_access_target_damage_and_exact_limits() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.RAIDERS, [GameIds.CARD_RAIDER, GameIds.CARD_ACCUSER])
	for player: Dictionary in state["players"]: player["nal"] = 0
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIProfileIds.BUILDER)
	var before: Dictionary = state.duplicate(true)
	assert_true(AIActionLogic.build_attack_options(state, BOT, profile)["options"].is_empty())
	assert_eq(state, before)
	TestPlayers.find(state, HUMAN)["nal"] = 3
	var options: Array = AIActionLogic.build_attack_options(state, BOT, profile)["options"]
	assert_eq(options.size(), 1)
	assert_eq(options[0]["card_id"], GameIds.CARD_RAIDER)
	assert_eq(options[0]["target_id"], HUMAN)
	var chosen: Dictionary = AIActionLogic.choose_attack_option(state, options)
	assert_eq(chosen["random"], state["random"])
	assert_true(CombatEngine.validate_attack(state, AIActionLogic.build_payload_from_option(chosen["option"]))["ok"])


func test_personal_offer_missing_targets_and_match_limits_exclude_purchases() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.ECONOMISTS)
	TestPlayers.find(state, BOT)["nal"] = 100
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIProfileIds.BUILDER)
	FactionAITestStates.offer(state, BOT, GameIds.CARD_FRONT_COMPANY)
	assert_false(_ids(AIFactionMarket.purchases(state, BOT, profile)).has(GameIds.CARD_FRONT_COMPANY))
	FactionAITestStates.give(state, BOT, GameIds.CARD_INFORMANT)
	assert_has(_ids(AIFactionMarket.purchases(state, BOT, profile)), GameIds.CARD_FRONT_COMPANY)
	FactionAITestStates.offer(state, BOT, GameIds.CARD_SHADOW_EXCHANGE)
	FactionMarket.owner(state, BOT)["purchased"] = [GameIds.CARD_SHADOW_EXCHANGE]
	FactionMarket.owner(state, BOT)["slots"] = ["", ""]
	assert_false(_ids(AIFactionMarket.purchases(state, BOT, profile)).has(GameIds.CARD_SHADOW_EXCHANGE))
	assert_false(_ids(AIFactionMarket.purchases(state, BOT, profile)).has(GameIds.CARD_RAIDER))


func test_faction_ties_use_vp_then_nal_price_profile_and_stable_ids_without_random() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.ECONOMISTS)
	var profile: AIProfileDefinition = AIProfileCatalog.get_by_id(AIProfileIds.BUILDER)
	var a: Dictionary = AIFactionPolicy.candidate(state, BOT, profile, "buy", GameIds.CARD_INFORMANT, 5)
	var b: Dictionary = a.duplicate(true)
	b["stable_key"] = "zz"
	for field: String in ["expected_vp", "expected_nal", "price", "final_score"]:
		var higher: Dictionary = b.duplicate(true)
		higher[field] += -1 if field == "price" else 1
		assert_eq(AIFactionPolicy.best([a, higher]), higher, field)
	assert_eq(AIFactionPolicy.best([b, a]), a)
	assert_eq(AIPurchaseLogic.choose_purchase_candidate(state, [a, b])["random"], state["random"])


func test_another_bots_offer_is_not_available_even_with_the_same_faction() -> void:
	var state: Dictionary = FactionAITestStates.market(FactionIds.RAIDERS)
	TestPlayers.find(state, BOT)["nal"] = 100
	FactionAITestStates.offer(state, BOT, GameIds.CARD_RAIDER)
	FactionAITestStates.offer(state, GameIds.PLAYER_AI_2, GameIds.CARD_BARRICADE)
	var before: Dictionary = state.duplicate(true)
	var candidates: Array[Dictionary] = AIFactionMarket.purchases(state, BOT, AIProfileCatalog.get_by_id(AIProfileIds.BUILDER))
	assert_has(_ids(candidates), GameIds.CARD_RAIDER)
	assert_does_not_have(_ids(candidates), GameIds.CARD_BARRICADE)
	assert_eq(state, before)
	state = FactionAITestStates.action(FactionIds.FANATICS, [GameIds.CARD_ACCUSER])
	assert_true(AIActionLogic.build_attack_options(state, BOT, AIProfileCatalog.get_by_id(AIProfileIds.BUILDER))["options"].is_empty())


func test_estimates_include_an_affordable_immediate_ritual_without_spending_its_money() -> void:
	var state: Dictionary = FactionAITestStates.action(FactionIds.FANATICS, [GameIds.CARD_ACCUSER])
	FactionAITestStates.give(state, BOT, GameIds.CARD_LEADER_PORTRAIT)
	TestPlayers.find(state, BOT)["nal"] = 0
	TestPlayers.find(state, HUMAN)["vp"] = 1
	TestPlayers.find(state, HUMAN)["nal"] = 2
	var before: Dictionary = state.duplicate(true)
	var candidates: Array = AIActionLogic.build_attack_options(state, BOT, AIProfileCatalog.get_by_id(AIProfileIds.BUILDER))["options"]
	assert_eq(candidates.size(), 1)
	assert_eq(candidates[0]["expected_vp"], 1)
	assert_eq(state, before)


func _ids(candidates: Array[Dictionary]) -> Array:
	return candidates.map(func(item: Dictionary) -> String: return item["card_id"])
