class_name AIProvocationLogic


## Ranks only supplied legal opponents. Preview consumes no random.
static func tied_targets(state: Dictionary, player_id: String, legal_ids: Array) -> Array[String]:
	var best: Array = [-1, -1, -1]
	var tied: Array[String] = []
	for opponent: String in GameIds.PLAYER_IDS:
		if opponent == player_id or not legal_ids.has(opponent): continue
		var hand: Array[String] = AIActionLogic.war_cards_in_hand(state, opponent)
		var rank: Array = [hand.size(), 0, 0]
		for entry: Dictionary in state["combat_log"]:
			if entry["actor_id"] != opponent or entry["event_type"] not in [LogEventTypes.ATTACK_EXECUTED, LogEventTypes.ATTACK_BLOCKED]: continue
			rank[2] += 1
			rank[1] += int(entry["target_id"] == player_id)
		var comparison: int = 0
		for index: int in range(3):
			if rank[index] != best[index]:
				comparison = 1 if rank[index] > best[index] else -1
				break
		if comparison > 0:
			best = rank
			tied = [opponent]
		elif comparison == 0: tied.append(opponent)
	return tied


static func choose_target(state: Dictionary, player_id: String, legal_ids: Array) -> Dictionary:
	return SeededPicker.pick_best_tie(state["random"], tied_targets(state, player_id, legal_ids), "ai_provocation_target")


static func candidates(state: Dictionary, player_id: String, profile: AIProfileDefinition) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if state.get("current_phase") != PhaseIds.ACTION or state.get("active_action_player_id") != player_id or not FactionRuntime.pending(state).is_empty(): return results
	var marks: Array[Dictionary] = []
	for instance: Dictionary in CardInstances.owned(state, player_id):
		if instance["card_id"] in InstanceCombat.STASH_IDS + InstanceCombat.WORKSHOP_IDS:
			marks.append(instance)
	marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["vp"] > b["vp"] if a["vp"] != b["vp"] else a["instance_id"] < b["instance_id"])
	for source: Dictionary in CardInstances.owned(state, player_id):
		if source["card_id"] not in ProvocationLogic.CARDS or marks.is_empty(): continue
		if not FactionMarket.can_access(state, player_id, source["card_id"]): continue
		var marked: Array = [marks[0]["instance_id"]]
		var senior: bool = source["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK
		if senior and marks.size() > 1: marked.append(marks[1]["instance_id"])
		var legal: Array[String] = []
		for opponent: String in GameIds.PLAYER_IDS:
			if opponent != player_id and ProvocationLogic.activate(state, player_id, source["instance_id"], marked, opponent)["ok"]:
				legal.append(opponent)
		if legal.is_empty(): continue
		var vp: int = 0
		for id: String in marked:
			vp += CardInstances.find(state, id)["vp"]
		var item: Dictionary = AIFactionPolicy.candidate(state, player_id, profile, "provoke", source["card_id"], 0, vp if senior else 0, 0, source["instance_id"])
		item.merge({"source_id": source["instance_id"], "marks": marked, "opponents": legal, "senior": senior})
		results.append(item)
	return results


static func execute(state: Dictionary, candidate: Dictionary) -> Dictionary:
	var working: Dictionary = state.duplicate(true)
	var opponent: String = ""
	if not candidate["senior"]:
		var pick: Dictionary = choose_target(state, candidate["player_id"], candidate["opponents"])
		if not pick["ok"]: return {"ok": false, "error": ValidationErrors.INVALID_TARGET, "state": state}
		working["random"] = pick["random"]
		opponent = pick["selected"]
	return ProvocationLogic.activate(working, candidate["player_id"], candidate["source_id"], candidate["marks"], opponent)
