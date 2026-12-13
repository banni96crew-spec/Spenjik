class_name FactionAIReplayDriver


## Restores a test snapshot once; every subsequent gameplay command uses the facade.
static func play(initial: Dictionary, replay: bool = false) -> Dictionary:
	var config := {"game_seed": initial["game_seed"], "turf_level": initial["turf_level"], "selected_role_id": initial["selected_role_id"]}
	var offers: Dictionary = GameStateManager.generate_contract_offers(config)
	if not offers["ok"]: return offers
	config["selected_contract_id"] = offers["contract_offer_ids"][0]
	var context: Dictionary = initial["campaign_context"]
	if replay:
		config["campaign_replay"] = context.duplicate(true)
	else:
		var roster: Dictionary = {}
		for id: String in GameIds.AI_PLAYER_IDS: roster[id] = context["participants"][id]["faction_id"]
		config["campaign"] = {"match_id": context["match_id"], "character_id": context["character_id"], "table_id": context["table_id"], "bot_factions": roster}
	var started: Dictionary = GameStateManager.start_new_game(config)
	if not started["ok"]: return started
	GameStateManager.state = initial.duplicate(true)
	var checkpoints: Array[Dictionary] = []
	var commands: Array[Dictionary] = []
	var last_result: Dictionary = {}
	for _command: int in range(400):
		var state: Dictionary = GameStateManager.get_state_snapshot()
		if state["current_phase"] == PhaseIds.GAME_OVER:
			return {"ok": true, "state": state, "checkpoints": checkpoints, "commands": commands, "last_result": last_result}
		var command: Dictionary = _next_command(state)
		var result: Dictionary = ReplayScriptRunner._dispatch(state["game_seed"], command)
		if not result.get("ok", false):
			return {"ok": false, "error": result.get("error"), "command": command, "state": state}
		last_result = result
		commands.append(command)
		var after: Dictionary = GameStateManager.get_state_snapshot()
		if after["current_phase"] == PhaseIds.MARKET or after["round"] != state["round"] or after["current_phase"] == PhaseIds.GAME_OVER:
			checkpoints.append(comparable(after))
	return {"ok": false, "error": "test_command_limit", "state": GameStateManager.get_state_snapshot()}


static func comparable(state: Dictionary) -> Dictionary:
	return state.duplicate(true)


static func _next_command(state: Dictionary) -> Dictionary:
	var human: String = GameIds.PLAYER_HUMAN
	var pending: Dictionary = GameStateManager.get_pending_decision().get("decision", {})
	if not pending.is_empty(): return _command("resolve_pending_decision", {"player_id": human})
	match state["current_phase"]:
		PhaseIds.INCOME: return _command("advance_phase")
		PhaseIds.MARKET:
			for option: Dictionary in GameStateManager.get_ritual_options(human).get("options", []):
				if option["error"] == ValidationErrors.OK:
					return _command("perform_ritual", {"player_id": human, "instance_id": option["instance_id"]})
			return _command("end_market_for_player", {"player_id": human})
		PhaseIds.ACTION:
			if state["active_action_player_id"] == human: return _command("end_action_for_player", {"player_id": human})
			if not str(state["active_action_player_id"]).is_empty(): return _command("run_all_ai_actions")
			return _command("advance_phase")
		PhaseIds.STREET_DEAL:
			var contact: Dictionary = state["contacts"]["pending_offer"]
			if not contact.is_empty(): return _command("select_contact", {"player_id": human, "contact_id": contact["contact_offer_ids"][0]})
			if StreetDealPhaseFlow.is_complete(state): return _command("advance_phase")
			var deal: Dictionary = state["street_deals"]
			for option_id: String in [StreetDealOptionIds.OPTION_B, StreetDealOptionIds.OPTION_A]:
				if deal["option_availability"].get(option_id) == ValidationErrors.OK:
					return _command("select_street_deal", {"player_id": human, "deal_id": deal["current_deal_id"], "option_id": option_id})
	return _command("advance_phase")


static func _command(operation: String, payload: Dictionary = {}) -> Dictionary:
	return {"operation": operation, "payload": payload}
