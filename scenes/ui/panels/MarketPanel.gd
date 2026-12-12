class_name MarketPanel
extends PanelContainer

signal command_finished(result: Dictionary)

const CARD_SCENE := preload("res://scenes/ui/widgets/CardView.tscn")

var selected_card_id: String = ""
var selected_company_target: String = ""
var _card_definitions: Dictionary = {}

@onready var cards_row: HBoxContainer = %CardsRow
@onready var preview_label: Label = %PreviewLabel
@onready var reason_label: DisabledReasonLabel = %ReasonLabel
@onready var company_target: OptionButton = %CompanyTarget
@onready var ritual_panel: RitualPanel = %RitualPanel
@onready var special_panel: SpecialMarketPanel = %SpecialMarketPanel
@onready var buy_button: Button = %BuyButton
@onready var rebuild_button: Button = %RebuildButton
@onready var end_button: Button = %EndButton


func _ready() -> void:
	buy_button.pressed.connect(_on_buy)
	rebuild_button.pressed.connect(_on_rebuild)
	end_button.pressed.connect(_on_end_market)
	company_target.item_selected.connect(_on_company_target_selected)
	ritual_panel.command_finished.connect(func(result: Dictionary) -> void: command_finished.emit(result))
	special_panel.command_finished.connect(func(result: Dictionary) -> void: command_finished.emit(result))


func refresh(view: Dictionary) -> void:
	_clear_cards()
	_card_definitions = view.get("card_definitions", {})
	var result: Dictionary = GameStateManager.get_market_view(
		GameIds.PLAYER_HUMAN
	)
	if not result["ok"]:
		_show_failure(result["error"])
		return
	_fill_company_targets(result["view"]["economic_targets"])
	for card: Dictionary in _display_cards(result["view"]):
		if card.is_empty():
			var empty_slot := Label.new()
			empty_slot.text = "Empty faction slot"
			empty_slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_slot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty_slot.custom_minimum_size = CardVisualTokens.MARKET_CARD_SIZE
			cards_row.add_child(empty_slot)
			continue
		var widget: CardView = CARD_SCENE.instantiate()
		widget.custom_minimum_size = CardVisualTokens.MARKET_CARD_SIZE
		widget.size = CardVisualTokens.MARKET_CARD_SIZE
		widget.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		widget.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cards_row.add_child(widget)
		var enriched: Dictionary = _enrich_market_card(card)
		widget.set_card(enriched)
		widget.card_selected.connect(_on_card_selected)
		widget.set_selected(card["id"] == selected_card_id)
	if not _selection_exists(result["view"]["cards"]):
		selected_card_id = ""
		_clear_preview()
	else:
		_sync_selection_ui()
	end_button.disabled = bool(result["view"]["ready_for_action"])
	_refresh_rebuild()
	ritual_panel.refresh(view)
	special_panel.refresh(view)
	%FactionControls.visible = ritual_panel.visible or special_panel.visible


func _on_card_selected(card_id: String) -> void:
	selected_card_id = card_id
	company_target.visible = card_id == GameIds.CARD_FRONT_COMPANY
	_sync_selection_ui()
	for child: Node in cards_row.get_children():
		var widget := child as CardView
		if widget != null:
			widget.set_selected(widget.card_id == card_id)


func _enrich_market_card(card: Dictionary) -> Dictionary:
	var card_id: String = str(card.get("id", ""))
	var enriched: Dictionary = card.duplicate()
	var price: Dictionary = GameStateManager.get_card_price_preview(
		GameIds.PLAYER_HUMAN, card_id
	)
	var reason: String = GameStateManager.get_purchase_disabled_reason(
		GameIds.PLAYER_HUMAN, card_id
	)
	if price["ok"]:
		enriched["price"] = int(price["final_price"])
	enriched["affordable"] = reason == ValidationErrors.OK
	enriched["disabled"] = reason != ValidationErrors.OK
	enriched["context"] = "market"
	return enriched


func _sync_selection_ui() -> void:
	if selected_card_id.is_empty():
		return
	var price: Dictionary = GameStateManager.get_card_price_preview(
		GameIds.PLAYER_HUMAN, selected_card_id
	)
	var reason: String = GameStateManager.get_purchase_disabled_reason(
		GameIds.PLAYER_HUMAN, selected_card_id, selected_company_target
	)
	if price["ok"]:
		preview_label.text = "FINAL PRICE: %d NAL\n%s" % [
			int(price["final_price"]),
			_format_modifiers(price["modifiers"]),
		]
	else:
		preview_label.text = ErrorTextMap.to_text(price["error"])
	reason_label.set_reason(reason)
	if selected_card_id == GameIds.CARD_FRONT_COMPANY and selected_company_target.is_empty():
		preview_label.text += "\nChoose an owned Engine card."
	buy_button.disabled = reason != ValidationErrors.OK


func _on_buy() -> void:
	if selected_card_id.is_empty():
		reason_label.set_reason(ValidationErrors.REQUIREMENT_NOT_MET)
		return
	var result: Dictionary = GameStateManager.buy_card(
		GameIds.PLAYER_HUMAN, selected_card_id, selected_company_target
	)
	if result["ok"]:
		selected_card_id = ""
		selected_company_target = ""
		company_target.visible = false
	command_finished.emit(result)


func _refresh_rebuild() -> void:
	var reason: String = GameStateManager.get_rebuild_district_disabled_reason(
		GameIds.PLAYER_HUMAN
	)
	var preview: Dictionary = GameStateManager.get_rebuild_district_preview(
		GameIds.PLAYER_HUMAN
	)
	rebuild_button.disabled = reason != ValidationErrors.OK
	if preview["ok"]:
		rebuild_button.tooltip_text = "REBUILD: %d NAL" % int(
			preview["final_rebuild_price"]
		)
	else:
		rebuild_button.tooltip_text = ErrorTextMap.to_text(reason)


func _on_rebuild() -> void:
	command_finished.emit(GameStateManager.rebuild_district_control(
		GameIds.PLAYER_HUMAN
	))


func _on_end_market() -> void:
	command_finished.emit(GameStateManager.end_market_for_player(
		GameIds.PLAYER_HUMAN
	))


func _display_cards(view: Dictionary) -> Array[Dictionary]:
	var by_id: Dictionary = {}
	for card: Dictionary in view["cards"]:
		by_id[card["id"]] = card
	var displayed: Array[Dictionary] = []
	for card_id: String in view["market"].get("all_available_card_ids", []):
		displayed.append(by_id[card_id])
	for card_id: String in view["faction_slots"]:
		displayed.append(by_id.get(card_id, {}))
	return displayed


func _fill_company_targets(targets: Array) -> void:
	company_target.clear()
	company_target.add_item("Choose an Engine card")
	var selected_index: int = 0
	var counts: Dictionary = {}
	for target: Dictionary in targets:
		var card: Dictionary = _card_definitions.get(target["card_id"], {})
		var title: String = str(card.get("title", target["card_id"]))
		counts[title] = int(counts.get(title, 0)) + 1
		company_target.add_item("%s · %d" % [title, counts[title]])
		company_target.set_item_metadata(company_target.item_count - 1, target["instance_id"])
		if target["instance_id"] == selected_company_target:
			selected_index = company_target.item_count - 1
	company_target.select(selected_index)
	if selected_index == 0:
		selected_company_target = ""
	company_target.visible = selected_card_id == GameIds.CARD_FRONT_COMPANY


func _on_company_target_selected(index: int) -> void:
	selected_company_target = str(company_target.get_item_metadata(index)) if index > 0 else ""
	_sync_selection_ui()


func _selection_exists(cards: Array) -> bool:
	for card: Dictionary in cards:
		if card["id"] == selected_card_id:
			return true
	return false


func _format_modifiers(modifiers: Array) -> String:
	if modifiers.is_empty():
		return "No modifiers"
	var lines: Array[String] = []
	for modifier: Dictionary in modifiers:
		lines.append("%s: %+d" % [
			str(modifier.get("source", "modifier")).replace("_", " "),
			int(modifier.get("delta", 0)),
		])
	return "\n".join(lines)


func _clear_cards() -> void:
	for child: Node in cards_row.get_children():
		cards_row.remove_child(child)
		child.free()


func _clear_preview() -> void:
	preview_label.text = "Select a market card."
	reason_label.set_reason(ValidationErrors.OK)
	buy_button.disabled = true


func _show_failure(error: String) -> void:
	_clear_preview()
	reason_label.set_reason(error)
	end_button.disabled = true
	rebuild_button.disabled = true
