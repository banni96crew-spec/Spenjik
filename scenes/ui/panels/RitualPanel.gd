class_name RitualPanel
extends VBoxContainer

signal command_finished(result: Dictionary)

var _options: Array = []
@onready var choices: OptionButton = %RitualChoices
@onready var reason: Label = %RitualReason
@onready var confirm: Button = %RitualConfirm


func _ready() -> void:
	choices.item_selected.connect(_on_selected)
	confirm.pressed.connect(_on_confirm)


func refresh(view: Dictionary) -> void:
	var result: Dictionary = GameStateManager.get_ritual_options(GameIds.PLAYER_HUMAN)
	_options = result.get("options", [])
	visible = not _options.is_empty()
	choices.clear()
	for option: Dictionary in _options:
		var definition: Dictionary = view.get("card_definitions", {}).get(option["card_id"], {})
		choices.add_item("%s · %d" % [definition.get("title", option["card_id"]), choices.item_count + 1])
	if visible:
		choices.select(0)
		_on_selected(0)


func _on_selected(index: int) -> void:
	var option: Dictionary = _options[index]
	reason.text = "%d Nal from wallet + %d from cup · +%d VP" % [
		option["wallet_cost"], option["cup_cost"], option["vp_gain"],
	]
	confirm.disabled = option["error"] != ValidationErrors.OK
	if confirm.disabled:
		reason.text += "\n" + ErrorTextMap.to_text(option["error"])


func _on_confirm() -> void:
	if choices.selected >= 0:
		command_finished.emit(GameStateManager.perform_ritual(
			GameIds.PLAYER_HUMAN, _options[choices.selected]["instance_id"]
		))
