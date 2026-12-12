class_name CardCatalog

const DEFINITIONS: Array[CardDefinition] = [
	preload("res://data/resources/cards/informant.tres"),
	preload("res://data/resources/cards/laundry.tres"),
	preload("res://data/resources/cards/accountant.tres"),
	preload("res://data/resources/cards/brothel.tres"),
	preload("res://data/resources/cards/stash.tres"),
	preload("res://data/resources/cards/workshop.tres"),
	preload("res://data/resources/cards/district_control.tres"),
	preload("res://data/resources/cards/cops.tres"),
	preload("res://data/resources/cards/cartel.tres"),
	preload("res://data/resources/cards/judge.tres"),
	preload("res://data/resources/cards/thug.tres"),
	preload("res://data/resources/cards/bruiser.tres"),
	preload("res://data/resources/cards/cleaner.tres"),
	preload("res://data/resources/cards/insider.tres"),
	preload("res://data/resources/cards/saboteur.tres"),
	preload("res://data/resources/cards/federal_raid.tres"),
	preload("res://data/resources/cards/raider.tres"),
	preload("res://data/resources/cards/barricade.tres"),
	preload("res://data/resources/cards/stolen_goods_fence.tres"),
	preload("res://data/resources/cards/seized_warehouse.tres"),
	preload("res://data/resources/cards/garage_ambush.tres"),
	preload("res://data/resources/cards/trophy_salvage.tres"),
	preload("res://data/resources/cards/grand_heist.tres"),
	preload("res://data/resources/cards/lookout.tres"),
	preload("res://data/resources/cards/protection_racket.tres"),
	preload("res://data/resources/cards/home_courtyard.tres"),
	preload("res://data/resources/cards/garage_talk.tres"),
	preload("res://data/resources/cards/under_our_protection.tres"),
	preload("res://data/resources/cards/common_fund.tres"),
	preload("res://data/resources/cards/district_authority.tres"),
	preload("res://data/resources/cards/stand_for_the_block.tres"),
	preload("res://data/resources/cards/money_changer.tres"),
	preload("res://data/resources/cards/fund_sign.tres"),
	preload("res://data/resources/cards/fake_invoice.tres"),
	preload("res://data/resources/cards/front_company.tres"),
	preload("res://data/resources/cards/controlling_stake.tres"),
	preload("res://data/resources/cards/shell_holding.tres"),
	preload("res://data/resources/cards/shadow_exchange.tres"),
	preload("res://data/resources/cards/leader_portrait.tres"),
	preload("res://data/resources/cards/accuser.tres"),
	preload("res://data/resources/cards/human_chain.tres"),
	preload("res://data/resources/cards/donation_cup.tres"),
	preload("res://data/resources/cards/meeting_house.tres"),
	preload("res://data/resources/cards/excommunication.tres"),
	preload("res://data/resources/cards/tithe.tres"),
	preload("res://data/resources/cards/apparition_day.tres"),
]


static func get_by_id(id: String) -> CardDefinition:
	for definition: CardDefinition in DEFINITIONS:
		if definition.id == id:
			return definition
	return null


static func has_id(id: String) -> bool:
	return get_by_id(id) != null


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for definition: CardDefinition in DEFINITIONS:
		ids.append(definition.id)
	return ids


static func get_all() -> Array[CardDefinition]:
	return DEFINITIONS.duplicate()


## Returns the unique reward defined for a faction quest, if one exists.
static func get_quest_reward(faction_id: String, quest_number: int) -> CardDefinition:
	var reward: CardDefinition = null
	for definition: CardDefinition in DEFINITIONS:
		if definition.faction_id != faction_id or definition.quest_number != quest_number:
			continue
		if reward != null:
			return null
		reward = definition
	return reward
