class_name ProvocationPanel
extends VBoxContainer

signal command_finished(result: Dictionary)

var _sources: Array = []
@onready var source: OptionButton = %ProvocationSource
@onready var first: OptionButton = %FirstMark
@onready var second: OptionButton = %SecondMark
@onready var opponent: OptionButton = %ProvocationOpponent
@onready var activate: Button = %ProvokeButton


func _ready() -> void:
	source.item_selected.connect(func(_index: int) -> void: _update())
	first.item_selected.connect(func(_index: int) -> void: _update())
	second.item_selected.connect(func(_index: int) -> void: _update())
	activate.pressed.connect(_activate)
	for id: String in GameIds.AI_PLAYER_IDS:
		opponent.add_item(UIViewFormatters.player_name(id))
		opponent.set_item_metadata(opponent.item_count - 1, id)


func refresh() -> void:
	var view: Dictionary = GameStateManager.get_provocation_view(GameIds.PLAYER_HUMAN)
	_sources = view.get("sources", [])
	visible = not _sources.is_empty()
	if not visible:
		return
	_fill(source, _sources, "Choose provocation")
	_fill(first, view.get("marks", []), "Choose marked building")
	_fill(second, view.get("marks", []), "No second building")
	_update()


func _update() -> void:
	var senior: bool = source.selected > 0 and _sources[source.selected - 1]["card_id"] == GameIds.CARD_STAND_FOR_THE_BLOCK
	second.visible = senior
	opponent.visible = not senior
	var reason: String = GameStateManager.get_provocation_view(GameIds.PLAYER_HUMAN).get("error", ValidationErrors.INVALID_STATE)
	activate.disabled = source.selected < 1 or first.selected < 1 or reason != ValidationErrors.OK
	if senior and second.selected > 0 and _value(first) == _value(second):
		activate.disabled = true
	activate.tooltip_text = ErrorTextMap.to_text(reason) if reason != ValidationErrors.OK else "Force the first suitable played attack toward a marked building."


func _activate() -> void:
	var marks: Array = [_value(first)]
	if second.visible and second.selected > 0:
		marks.append(_value(second))
	command_finished.emit(GameStateManager.activate_provocation(
		GameIds.PLAYER_HUMAN, _value(source), marks, _value(opponent)
	))


func _fill(options: OptionButton, values: Array, placeholder: String) -> void:
	var selected: String = _value(options)
	options.clear()
	options.add_item(placeholder)
	for value: Dictionary in values:
		options.add_item(value["title"])
		options.set_item_metadata(options.item_count - 1, value["instance_id"])
		if selected == value["instance_id"]:
			options.select(options.item_count - 1)


func _value(options: OptionButton) -> String:
	return str(options.get_item_metadata(options.selected)) if options.selected >= 0 and options.get_item_metadata(options.selected) != null else ""
