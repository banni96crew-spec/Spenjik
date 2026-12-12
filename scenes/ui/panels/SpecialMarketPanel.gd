class_name SpecialMarketPanel
extends VBoxContainer

signal command_finished(result: Dictionary)

var _exchange_id: String = ""
var _definitions: Dictionary = {}
@onready var first: OptionButton = %ExchangeFirst
@onready var second: OptionButton = %ExchangeSecond
@onready var binding: OptionButton = %ExchangeBinding
@onready var reason: Label = %ExchangeReason
@onready var activate: Button = %ExchangeActivate
@onready var holding: Button = %HoldingBuy


func _ready() -> void:
	for choices: OptionButton in [first, second, binding]:
		choices.item_selected.connect(_on_selection)
	activate.pressed.connect(func() -> void:
		command_finished.emit(GameStateManager.activate_exchange(
			GameIds.PLAYER_HUMAN, _exchange_id, _pair(), _bindings()
		))
	)
	holding.pressed.connect(func() -> void:
		command_finished.emit(GameStateManager.buy_holding_copy(GameIds.PLAYER_HUMAN))
	)


func refresh(view: Dictionary) -> void:
	_definitions = view.get("card_definitions", {})
	var result: Dictionary = GameStateManager.get_special_market_view(GameIds.PLAYER_HUMAN)
	var exchanges: Array = result.get("exchanges", [])
	_exchange_id = "" if exchanges.is_empty() else exchanges[0]["instance_id"]
	var window: Dictionary = result.get("holding", {})
	visible = not _exchange_id.is_empty() or not window.is_empty()
	holding.visible = not window.is_empty()
	if not window.is_empty():
		var definition: Dictionary = _definitions.get(window["card_id"], {})
		holding.text = "BUY BACK %s · %d NAL" % [definition.get("title", window["card_id"]), window["price"]]
		holding.disabled = window["error"] != ValidationErrors.OK
		holding.tooltip_text = ErrorTextMap.to_text(window["error"])
	for node: Control in [first, second, reason, activate]:
		node.visible = not _exchange_id.is_empty()
	_fill(first, result.get("cards", []), "id", "title")
	_fill(second, result.get("cards", []), "id", "title")
	var targets: Array = []
	for target: Dictionary in result.get("economic_targets", []):
		targets.append({
			"id": target["instance_id"],
			"title": "%s · %d" % [_definitions.get(target["card_id"], {}).get("title", target["card_id"]), targets.size() + 1],
		})
	_fill(binding, targets, "id", "title")
	_on_selection(0)


func _on_selection(_index: int) -> void:
	binding.visible = _pair().has(GameIds.CARD_FRONT_COMPANY)
	if _exchange_id.is_empty():
		return
	var result: Dictionary = GameStateManager.get_special_market_view(
		GameIds.PLAYER_HUMAN, _exchange_id, _pair(), _bindings()
	)
	var preview: Dictionary = result.get("preview", {})
	activate.disabled = not preview.get("ok", false)
	reason.text = "Pair price before personal discounts: %d / 22 Nal" % preview.get("threshold_price", 0)
	if activate.disabled:
		reason.text += "\n" + ErrorTextMap.to_text(preview.get("error", ValidationErrors.REQUIREMENT_NOT_MET))


func _pair() -> Array:
	return [_selected(first), _selected(second)]


func _bindings() -> Dictionary:
	return {GameIds.CARD_FRONT_COMPANY: _selected(binding)}


func _selected(options: OptionButton) -> String:
	return str(options.get_item_metadata(options.selected)) if options.selected >= 0 else ""


func _fill(options: OptionButton, choices: Array, id_key: String, title_key: String) -> void:
	var previous: String = _selected(options)
	options.clear()
	for choice: Dictionary in choices:
		options.add_item(str(choice[title_key]))
		options.set_item_metadata(options.item_count - 1, choice[id_key])
		if choice[id_key] == previous:
			options.select(options.item_count - 1)
