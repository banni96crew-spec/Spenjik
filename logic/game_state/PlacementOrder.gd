class_name PlacementOrder

const SCORE_FIELDS := ["vp", "nal", "status_building_vp_value", "status_building_count"]


## Keeps the resolved winner first and applies ordinary tie breaks to the rest.
static func from_scores(scores: Array, winner_id: String) -> Array[String]:
	var remaining: Array[Dictionary] = []
	for score: Dictionary in scores:
		if score["player_id"] != winner_id:
			remaining.append(score)
	remaining.sort_custom(_ranks_before)
	var result: Array[String] = [winner_id]
	for score: Dictionary in remaining:
		result.append(score["player_id"])
	return result


static func _ranks_before(left: Dictionary, right: Dictionary) -> bool:
	for field: String in SCORE_FIELDS:
		if left[field] != right[field]:
			return left[field] > right[field]
	return GameIds.PLAYER_IDS.find(left["player_id"]) < GameIds.PLAYER_IDS.find(right["player_id"])
