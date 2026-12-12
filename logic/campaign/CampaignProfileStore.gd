class_name CampaignProfileStore
extends RefCounted

const VERSION := 1
const DEFAULT_PATH := "user://campaign_profiles.dat"
const KEYS: Array[String] = ["version", "profiles", "match_receipts", "quest_receipts"]

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = ProjectSettings.globalize_path(path)


## Returns a detached copy of the current saved data, or an error for an invalid file.
func read() -> Dictionary:
	if not FileAccess.file_exists(_path):
		return {
			"ok": true, "error": ValidationErrors.OK,
			"data": {"version": VERSION, "profiles": {}, "match_receipts": {}, "quest_receipts": {}},
		}
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ)
	if file == null:
		return _failure(FileAccess.get_open_error())
	var data: Variant = file.get_var(false)
	var read_error: Error = file.get_error()
	var consumed_all: bool = file.get_position() == file.get_length()
	file.close()
	if read_error != OK or not consumed_all or not _valid_data(data):
		return _failure(ERR_FILE_CORRUPT)
	return {"ok": true, "error": ValidationErrors.OK, "data": data}


## Stages the complete update beside the save file before replacing the committed copy.
func write(data: Dictionary) -> Dictionary:
	var pending_path: String = _path + ".tmp"
	var file: FileAccess = FileAccess.open(pending_path, FileAccess.WRITE)
	if file == null:
		return _failure(FileAccess.get_open_error())
	var written: bool = file.store_var(data, false)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if not written or write_error != OK:
		DirAccess.remove_absolute(pending_path)
		return _failure(ERR_FILE_CANT_WRITE)
	var replaced: Error = DirAccess.rename_absolute(pending_path, _path)
	if replaced != OK:
		DirAccess.remove_absolute(pending_path)
		return _failure(replaced)
	return {"ok": true, "error": ValidationErrors.OK}


static func _valid_data(data: Variant) -> bool:
	if (
		typeof(data) != TYPE_DICTIONARY
		or not StateShapeValidator.exact_keys(data, KEYS, "campaign_save")["ok"]
		or data["version"] != VERSION or typeof(data["profiles"]) != TYPE_DICTIONARY
		or typeof(data["match_receipts"]) != TYPE_DICTIONARY
		or typeof(data["quest_receipts"]) != TYPE_DICTIONARY
	):
		return false
	for character_id: Variant in data["profiles"]:
		if not CampaignMatchContext.valid_id(character_id):
			return false
		if not CampaignProfile.is_valid(data["profiles"][character_id]):
			return false
	for key: String in ["match_receipts", "quest_receipts"]:
		for event_id: Variant in data[key]:
			var receipt: Variant = data[key][event_id]
			if (
				not CampaignMatchContext.valid_id(event_id) or typeof(receipt) != TYPE_DICTIONARY
				or typeof(receipt.get("event")) != TYPE_DICTIONARY
				or typeof(receipt.get("outcome")) != TYPE_DICTIONARY
				or receipt["event"].get("character_id") not in data["profiles"]
			):
				return false
	return true


static func _failure(storage_error: Error) -> Dictionary:
	return {"ok": false, "error": ValidationErrors.INVALID_STATE, "storage_error": storage_error}
