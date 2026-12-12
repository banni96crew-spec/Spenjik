class_name CampaignSession
extends RefCounted

var _store: CampaignProfileStore
var _replaying := false
var _pending_results: Dictionary = {}


func _init(store: CampaignProfileStore = null) -> void:
	_store = CampaignProfileStore.new() if store == null else store


## Creates a story character, or records their first faction membership.
func register_character(character_id: String, faction_id: String = "") -> Dictionary:
	if not CampaignMatchContext.valid_id(character_id) or (
		not faction_id.is_empty() and faction_id not in FactionIds.ALL
	):
		return _failure()
	var loaded: Dictionary = _store.read()
	if not loaded["ok"]:
		return loaded
	var data: Dictionary = loaded["data"]
	var profile: Dictionary = data["profiles"].get(character_id, {})
	if profile.is_empty():
		profile = CampaignProfile.create(faction_id)
	elif faction_id.is_empty() or profile["faction_id"] == faction_id:
		return _success({"profile": profile})
	elif profile["faction_id"] != "":
		return _failure()
	else:
		profile["faction_id"] = faction_id
	data["profiles"][character_id] = profile
	var saved: Dictionary = _store.write(data)
	return _success({"profile": profile}) if saved["ok"] else saved


func get_profile(character_id: String) -> Dictionary:
	var loaded: Dictionary = _store.read()
	if not loaded["ok"]:
		return loaded
	var profile: Dictionary = loaded["data"]["profiles"].get(character_id, {})
	return _success({"profile": profile}) if not profile.is_empty() else _failure()


## Builds the match using the live profile or the eligibility snapshot recorded for replay.
func prepare_match(config: Dictionary) -> Dictionary:
	var context: Dictionary = {}
	var replay: bool = config.has("campaign_replay")
	if replay:
		if config.has("campaign") or not CampaignMatchContext.is_valid(config["campaign_replay"]):
			return _failure()
		context = config["campaign_replay"]
	elif config.has("campaign"):
		var requested: Dictionary = _live_context(config["campaign"])
		if not requested["ok"]:
			return requested
		context = requested["context"]
	var result: Dictionary = GameSetupCoordinator.start(config, context)
	if result["ok"]:
		_replaying = replay
	return result


func _live_context(request: Variant) -> Dictionary:
	if typeof(request) != TYPE_DICTIONARY or not CampaignMatchContext.has_identity(request):
		return _failure()
	var loaded: Dictionary = _store.read()
	if not loaded["ok"]:
		return loaded
	var match_id: String = request["match_id"]
	var data: Dictionary = loaded["data"]
	var profile: Dictionary = data["profiles"].get(request["character_id"], {})
	if profile.is_empty() or match_id in data["match_receipts"] or match_id in _pending_results:
		return _failure()
	var context: Dictionary = CampaignMatchContext.build(request, profile)
	return _success({"context": context}) if not context.is_empty() else _failure()


## Retains a finished result until its profile write succeeds, even if the match is reset.
func record_finished_match(state: Dictionary) -> Dictionary:
	if _replaying or not state.has("campaign_context"):
		return {}
	var context: Dictionary = state["campaign_context"]
	var match_id: String = context["match_id"]
	var event := {
		"match_id": match_id, "character_id": context["character_id"],
		"table_id": context["table_id"], "reward_eligible": context["reward_eligible"],
		"place": state["game_result"]["placement_ids"].find(GameIds.PLAYER_HUMAN) + 1,
	}
	_pending_results[match_id] = event
	return {"campaign_result": retry_match_result(match_id)}


func get_pending_results() -> Dictionary:
	return _pending_results.duplicate(true)


func retry_match_result(match_id: String) -> Dictionary:
	if match_id not in _pending_results:
		return _failure()
	var result: Dictionary = apply_match_result(_pending_results[match_id])
	if result["ok"]:
		_pending_results.erase(match_id)
	return result


## Accepts a trusted result envelope saved by the story host for retry.
func apply_match_result(event: Dictionary) -> Dictionary:
	if (
		not CampaignMatchContext.has_identity(event)
		or typeof(event.get("reward_eligible")) != TYPE_BOOL
		or typeof(event.get("place")) != TYPE_INT or event["place"] < 1 or event["place"] > 4
		or not StateShapeValidator.exact_keys(
			event, ["match_id", "character_id", "table_id", "reward_eligible", "place"], "match_result"
		)["ok"]
	):
		return _failure()
	var loaded: Dictionary = _store.read()
	if not loaded["ok"]:
		return loaded
	var data: Dictionary = loaded["data"]
	var id: String = event["match_id"]
	if id in data["match_receipts"]:
		return _prior_result(data["match_receipts"][id], event)
	var profile: Dictionary = data["profiles"].get(event["character_id"], {})
	if profile.is_empty():
		return _failure()
	var outcome: Dictionary = CampaignProfile.award_loyalty(
		profile, event["table_id"], event["place"], event["reward_eligible"]
	)
	outcome.merge(event)
	return _save_receipt(data, "match_receipts", id, event, outcome)


## Applies a verified story event. No quest completion is inferred by the arcade.
func confirm_quest(
	event_id: String, character_id: String, faction: String, number: int,
	leader_defeated: bool = false
) -> Dictionary:
	if (
		not CampaignMatchContext.valid_id(event_id) or faction not in FactionIds.ALL
		or number < 1 or number > 8
	):
		return _failure()
	var loaded: Dictionary = _store.read()
	if not loaded["ok"]:
		return loaded
	var data: Dictionary = loaded["data"]
	var event := {
		"character_id": character_id, "faction_id": faction, "quest_number": number,
		"leader_defeated": leader_defeated,
	}
	if event_id in data["quest_receipts"]:
		return _prior_result(data["quest_receipts"][event_id], event)
	var profile: Dictionary = data["profiles"].get(character_id, {})
	if profile.is_empty():
		return _failure()
	var reward_id: String = CampaignProfile.complete_quest(profile, faction, number, leader_defeated)
	if reward_id.is_empty():
		return _failure()
	return _save_receipt(data, "quest_receipts", event_id, event, {"card_id": reward_id})


func _save_receipt(
	data: Dictionary, key: String, id: String, event: Dictionary, outcome: Dictionary
) -> Dictionary:
	data[key][id] = {"event": event, "outcome": outcome}
	var saved: Dictionary = _store.write(data)
	return _success({"outcome": outcome, "duplicate": false}) if saved["ok"] else saved


static func _prior_result(receipt: Dictionary, event: Dictionary) -> Dictionary:
	if receipt["event"] != event:
		return _failure()
	return _success({"outcome": receipt["outcome"], "duplicate": true})


static func _success(fields: Dictionary) -> Dictionary:
	var result := {"ok": true, "error": ValidationErrors.OK}
	result.merge(fields)
	return result


static func _failure() -> Dictionary:
	return {"ok": false, "error": ValidationErrors.REQUIREMENT_NOT_MET}
