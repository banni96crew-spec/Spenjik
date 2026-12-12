class_name HeistTargetPanel
extends VBoxContainer

signal selection_changed

@onready var target: OptionButton = %HeistTarget
@onready var mode: OptionButton = %HeistMode
@onready var building: OptionButton = %HeistBuilding
var _definitions: Dictionary = {}


func _ready() -> void:
	for value: String in [AttackModes.STEAL_NAL, AttackModes.DESTROY_STASH, AttackModes.DESTROY_WORKSHOP]:
		mode.add_item(value.replace("_", " ").capitalize())
		mode.set_item_metadata(mode.item_count - 1, value)
	for options: OptionButton in [target, mode, building]:
		options.item_selected.connect(func(_index: int) -> void: selection_changed.emit())


func refresh(view: Dictionary, first_target: String) -> void:
	_definitions = view.get("card_definitions", {})
	var selected: String = _value(target)
	target.clear()
	target.add_item("Choose second opponent")
	for id: String in GameIds.AI_PLAYER_IDS:
		if id == first_target:
			continue
		target.add_item(UIViewFormatters.player_name(id))
		target.set_item_metadata(target.item_count - 1, id)
		if id == selected:
			target.select(target.item_count - 1)
	UIAttackTargets.populate(building, payload(), _definitions, true, _value(building))


func payload() -> Dictionary:
	return {"attacker_id": GameIds.PLAYER_HUMAN, "card_id": GameIds.CARD_GRAND_HEIST,
		"target_id": _value(target), "mode": _value(mode), "target_instance_id": _value(building)}


func _value(options: OptionButton) -> String:
	return str(options.get_item_metadata(options.selected)) if options.selected >= 0 and options.get_item_metadata(options.selected) != null else ""
