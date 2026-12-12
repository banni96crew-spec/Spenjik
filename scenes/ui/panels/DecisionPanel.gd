class_name DecisionPanel
extends VBoxContainer

signal command_finished(result: Dictionary)

var _decision: Dictionary = {}
@onready var choices: OptionButton = %DefenseChoices
@onready var discard: OptionButton = %DefenseDiscard
@onready var accept: Button = %DefenseAccept
@onready var decline: Button = %DefenseDecline
@onready var prompt: Label = %DecisionPrompt


func _ready() -> void:
	choices.item_selected.connect(_on_selected)
	accept.pressed.connect(_on_accept)
	decline.pressed.connect(func() -> void:
		command_finished.emit(GameStateManager.resolve_pending_decision(GameIds.PLAYER_HUMAN))
	)


func refresh(view: Dictionary) -> void:
	_decision = GameStateManager.get_pending_decision().get("decision", {})
	visible = not _decision.is_empty()
	if not visible:
		return
	var ritual: bool = _decision["kind"] == "ritual"
	prompt.text = "Perform a ritual or decline" if ritual else "Choose a defense or decline"
	accept.text = "PAY FOR RITUAL" if ritual else "USE DEFENSE"
	if _decision["kind"] == "holding":
		prompt.text = "Remember this destroyed card for next market?"
		accept.text = "REMEMBER CARD"
	var definitions: Dictionary = view.get("card_definitions", {})
	choices.clear()
	discard.clear()
	for option: Dictionary in _decision["options"]:
		var definition: Dictionary = definitions.get(option["card_id"], {})
		choices.add_item("%s · %d Nal" % [definition.get("title", option["card_id"]), option["cost"]])
	for card_id: String in _decision["discard_card_ids"]:
		discard.add_item(str(definitions.get(card_id, {}).get("title", card_id)))
		discard.set_item_metadata(discard.item_count - 1, card_id)
	if choices.item_count > 0:
		choices.select(0)
		_on_selected(0)


func _on_selected(index: int) -> void:
	discard.visible = _decision["options"][index].get("discard_required", false)


func _on_accept() -> void:
	if choices.selected < 0:
		return
	var discarded: String = str(discard.get_item_metadata(discard.selected)) if discard.visible and discard.selected >= 0 else ""
	command_finished.emit(GameStateManager.resolve_pending_decision(
		GameIds.PLAYER_HUMAN, _decision["options"][choices.selected]["instance_id"], discarded
	))
