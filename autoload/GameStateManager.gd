extends Node

signal state_changed(state: Dictionary)
signal action_failed(error: String, result: Dictionary)
signal phase_changed(phase_id: String)
signal game_started(state: Dictionary)
signal game_ended(result: Dictionary)

var state: Dictionary = {}
var campaign := CampaignSession.new()
func has_active_game() -> bool:
	return not state.is_empty()
func get_state_snapshot() -> Dictionary:
	return state.duplicate(true)
func get_view() -> Dictionary:
	if state.is_empty():
		return _view_failure()
	return GameViewBuilder.build_view(_working())
func reset_game() -> Dictionary:
	state = {}
	state_changed.emit({})
	return {"ok": true, "error": ValidationErrors.OK, "state": {}}
func start_new_game(config: Dictionary) -> Dictionary:
	var result: Dictionary = campaign.prepare_match(config)
	if not result["ok"]:
		return _failed(result)
	state = result["state"].duplicate(true)
	game_started.emit(CampaignMarketView.snapshot(state))
	state_changed.emit(CampaignMarketView.snapshot(state))
	return result.duplicate(true)
func get_available_roles() -> Dictionary:
	return GameViewBuilder.get_available_roles()
func get_available_turf_levels() -> Dictionary:
	return GameViewBuilder.get_available_turf_levels()
func generate_contract_offers(config: Dictionary) -> Dictionary:
	var result: Dictionary = GameSetupCoordinator.preview_contract_offers(config).duplicate(true)
	result["contract_offers"] = (
		PresentationViewBuilder.contracts_for_ids(
			result.get("contract_offer_ids", [])
		)
	)
	return result
func get_contract_offers() -> Dictionary:
	return GameViewBuilder.get_contract_offers(state)
func advance_phase() -> Dictionary:
	return _commit(GamePhaseController.advance_phase(_working()), get_current_phase())
func end_market_for_player(player_id: String) -> Dictionary:
	if player_id == GameIds.PLAYER_HUMAN:
		return _commit(AIPhaseCoordinator.complete_human_market(_working()))
	return _commit(GamePhaseController.end_market_for_player(_working(), player_id))
func end_action_for_player(player_id: String) -> Dictionary:
	if player_id == GameIds.PLAYER_HUMAN:
		return _commit(AIPhaseCoordinator.complete_human_action(_working()))
	var result: Dictionary = GamePhaseController.end_action_for_player(
		_working(), player_id
	)
	if result["ok"] and not result["state"]["active_action_player_id"].is_empty():
		result = AIPhaseCoordinator.advance_result(result)
	return _commit(result)
func skip_action_for_player(player_id: String) -> Dictionary:
	var result: Dictionary = PlayerPhaseEndLogic.skip_action_for_player(
		_working(), player_id
	)
	if result["ok"] and not result["state"]["active_action_player_id"].is_empty():
		result = AIPhaseCoordinator.advance_result(result)
	return _commit(result)
func get_current_phase() -> String:
	return str(state.get("current_phase", ""))
func get_round() -> int:
	return int(state.get("round", 0))
func buy_card(player_id: String, card_id: String, target_instance_id: String = "") -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return _failed(_failure(ValidationErrors.INVALID_PLAYER_ID))
	return _commit(MarketLogic.buy_card(_working(), player_id, card_id, target_instance_id))
func rebuild_district_control(player_id: String) -> Dictionary:
	return _commit(MarketLogic.rebuild_district_control(_working(), player_id))
func get_rebuild_district_preview(player_id: String) -> Dictionary:
	if state.is_empty():
		return _selector_failure()
	return GameViewBuilder.rebuild_preview(state, player_id)
func perform_ritual(player_id: String, instance_id: String) -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return _failed(_failure(ValidationErrors.INVALID_PLAYER_ID))
	return _commit(RitualLogic.perform(_working(), player_id, instance_id))
func resolve_pending_decision(player_id: String, instance_id: String = "", discard_card_id: String = "") -> Dictionary:
	return _commit(FactionDecision.respond(_working(), player_id, instance_id, discard_card_id))
func get_pending_decision() -> Dictionary:
	return _select(FactionDecision.view(_working()))
func get_ritual_options(player_id: String) -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return {"ok": false, "error": ValidationErrors.INVALID_PLAYER_ID, "options": []}
	return _select(RitualLogic.options(_working(), player_id))
func get_rebuild_district_disabled_reason(player_id: String) -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	return str(
		MarketLogic.can_rebuild_district_control(state, player_id)["error"]
	)
func get_market_view(player_id: String) -> Dictionary:
	if state.is_empty():
		return _view_failure()
	return GameViewBuilder.get_market_view(_working(), player_id)
func get_card_price_preview(player_id: String, card_id: String) -> Dictionary:
	return _select(CampaignMarketView.price_preview(state, player_id, card_id))
func get_purchase_disabled_reason(player_id: String, card_id: String, target_instance_id: String = "") -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return ValidationErrors.INVALID_PLAYER_ID
	return str(MarketLogic.can_buy_card(state, player_id, card_id, target_instance_id)["error"])
func get_income_preview(player_id: String) -> Dictionary:
	return _select(CampaignMarketView.income_preview(state, player_id))
func get_cops_upkeep_preview(player_id: String) -> Dictionary:
	return _select(IncomePreviewBuilder.get_cops_upkeep_preview(state, player_id))
func get_protected_nal_preview(player_id: String) -> Dictionary:
	return _select(IncomePreviewBuilder.get_protected_nal_preview(state, player_id))
func execute_attack(payload: Dictionary) -> Dictionary:
	return _commit(CampaignMarketView.execute_attack(_working(), payload))
func discard_war_card(player_id: String, card_id: String) -> Dictionary:
	return _commit(CombatEngine.discard_war_card(_working(), player_id, card_id))
func get_combat_preview(payload: Dictionary) -> Dictionary:
	return _select(CampaignMarketView.combat_preview(_working(), payload))
func get_valid_targets(action_payload: Dictionary) -> Dictionary:
	return _select(CampaignMarketView.valid_targets(_working(), action_payload))
func get_valid_engine_targets(attacker_id: String, target_id: String) -> Dictionary:
	return _select(CampaignMarketView.engine_targets(_working(), attacker_id, target_id))
func get_valid_instance_targets(payload: Dictionary) -> Dictionary:
	return _select(CampaignMarketView.instance_targets(_working(), payload))
func get_action_disabled_reason(action_payload: Dictionary) -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	return CampaignMarketView.action_disabled_reason(_working(), action_payload)
func claim_contract(player_id: String, contract_id: String) -> Dictionary:
	return _commit(ContractLogic.claim_contract(_working(), player_id, contract_id))
func get_contract_state(player_id: String) -> Dictionary:
	return GameViewBuilder.get_contract_state(state, player_id)
func get_contract_claim_disabled_reason(player_id: String, contract_id: String) -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	return str(ContractLogic.validate_contract_claim(state, player_id, contract_id)["error"])
func select_street_deal(payload: Dictionary) -> Dictionary:
	return _commit(StreetDealLogic.select_street_deal(_working(), payload))
func complete_human_street_deal(payload: Dictionary) -> Dictionary:
	return _commit(
		AIPhaseCoordinator.complete_human_street_deal(_working(), payload)
	)
func get_street_deal_view(player_id: String) -> Dictionary:
	return GameViewBuilder.get_street_deal_view(state, player_id)
func get_street_deal_disabled_reason(payload: Dictionary) -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	return str(StreetDealLogic.validate_street_deal_choice(state, payload)["error"])
func get_debt_status(player_id: String) -> Dictionary:
	return GameViewBuilder.get_debt_status(state, player_id)
func select_contact(payload: Dictionary) -> Dictionary:
	return _commit(AIPhaseCoordinator.complete_human_contact(_working(), payload))
func activate_contact(payload: Dictionary) -> Dictionary:
	return _commit(ContactLogic.activate_contact(_working(), payload))
func get_contact_offer(player_id: String) -> Dictionary:
	if state.is_empty():
		return _view_failure()
	return GameViewBuilder.get_contact_offer(state, player_id)
func get_contact_state(player_id: String) -> Dictionary:
	return GameViewBuilder.get_contact_state(state, player_id)
func get_contact_disabled_reason(payload: Dictionary) -> String:
	if state.is_empty():
		return ValidationErrors.GAME_NOT_STARTED
	return str(ContactLogic.validate_contact_selection(state, payload)["error"])
func run_market_for_ai(player_id: String) -> Dictionary:
	return _commit(AIBotController.run_market_for_ai(_working(), player_id))
func run_action_for_ai(player_id: String) -> Dictionary:
	return _commit(AIPhaseCoordinator.run_action_and_advance(_working(), player_id))
func run_all_ai_market() -> Dictionary:
	return _commit(AIPhaseCoordinator.run_all_market(_working()))
func run_all_ai_actions() -> Dictionary:
	return _commit(AIPhaseCoordinator.run_all_actions(_working()))
func get_ai_state(player_id: String) -> Dictionary:
	if state.is_empty():
		return _view_failure()
	return GameViewBuilder.get_ai_state(state, player_id)
func get_ai_profiles_view() -> Dictionary:
	return GameViewBuilder.get_ai_profiles_view(state)
func get_turf_level() -> int:
	return TurfLevelIds.BASE if state.is_empty() else int(state["turf_level"])
func get_turf_level_view() -> Dictionary:
	return GameViewBuilder.get_turf_level_view(state)
func activate_exchange(player_id: String, instance_id: String, card_ids: Array, bindings: Dictionary = {}) -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return _failed(_failure(ValidationErrors.INVALID_PLAYER_ID))
	return _commit(FactionSpecialPurchase.exchange(_working(), player_id, instance_id, card_ids, bindings))
func buy_holding_copy(player_id: String, target_instance_id: String = "") -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return _failed(_failure(ValidationErrors.INVALID_PLAYER_ID))
	return _commit(FactionSpecialPurchase.buy_holding_copy(_working(), player_id, target_instance_id))
func get_special_market_view(player_id: String, exchange_id: String = "", card_ids: Array = [], bindings: Dictionary = {}) -> Dictionary:
	return _select(FactionSpecialPurchase.view(_working(), player_id, exchange_id, card_ids, bindings))
func activate_provocation(player_id: String, source_id: String, marks: Array, opponent_id: String = "") -> Dictionary:
	if not CampaignMarketView.can_query_buyer(state, player_id):
		return _failed(_failure(ValidationErrors.INVALID_PLAYER_ID))
	return _commit(ProvocationLogic.activate(_working(), player_id, source_id, marks, opponent_id))
func get_provocation_view(player_id: String) -> Dictionary:
	return _select(ProvocationView.build(_working(), player_id))
func _working() -> Dictionary:
	return CardInstances.working_copy(state)
func _select(result: Dictionary) -> Dictionary:
	if state.is_empty():
		return _selector_failure()
	return result.duplicate(true)
func _commit(result: Dictionary, previous_phase: String = "") -> Dictionary:
	if state.is_empty():
		return _failed(_failure(ValidationErrors.GAME_NOT_STARTED))
	if not result.get("ok", false):
		return _failed(result)
	var candidate: Dictionary = result.get("state", {})
	var validation: Dictionary = GameStateValidator.validate_game_state(candidate)
	if not validation["ok"]:
		return _failed(_failure(validation["error"]))
	var old_phase: String = get_current_phase() if previous_phase.is_empty() else previous_phase
	var new_phase: String = candidate["current_phase"]
	state = candidate.duplicate(true)
	var safe: Dictionary = CampaignMarketView.command_result(state, result)
	if old_phase != PhaseIds.GAME_OVER and new_phase == PhaseIds.GAME_OVER:
		safe.merge(campaign.record_finished_match(state))
	state_changed.emit(CampaignMarketView.snapshot(state))
	if old_phase != new_phase:
		phase_changed.emit(new_phase)
	if old_phase != PhaseIds.GAME_OVER and new_phase == PhaseIds.GAME_OVER:
		game_ended.emit(candidate["game_result"].duplicate(true))
	return safe
func _failed(result: Dictionary) -> Dictionary:
	var safe: Dictionary = CampaignMarketView.command_result(state, result)
	if not safe.has("log_entries"):
		safe["log_entries"] = []
	action_failed.emit(str(safe.get("error", ValidationErrors.INVALID_STATE)), safe.duplicate(true))
	return safe
func _failure(error: String) -> Dictionary:
	return {"ok": false, "error": error, "state": {}, "log_entries": []}
func _selector_failure() -> Dictionary:
	return {"ok": false, "error": ValidationErrors.GAME_NOT_STARTED}
func _view_failure() -> Dictionary:
	return {"ok": false, "error": ValidationErrors.GAME_NOT_STARTED, "view": {}}
