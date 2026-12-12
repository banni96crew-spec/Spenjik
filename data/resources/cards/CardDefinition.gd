class_name CardDefinition
extends Resource

@export var id: String
@export var title: String
@export_enum("engine", "status", "defense", "war") var type: String
@export var base_price: int
@export_enum("table", "hand") var destination: String
@export var max_per_player: int = 0
@export var effect_summary: String
@export var faction_id: String = ""
@export var tier: int = 0
@export var quest_number: int = 0
@export var requires_faction_membership: bool = false
@export var max_purchases_per_match: int = 0


func requires_leader_victory() -> bool:
	return quest_number == 8
