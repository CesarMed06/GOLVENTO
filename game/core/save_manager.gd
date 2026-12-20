class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://golvento_save.json"
const CAREER_DIR := "user://careers"
const SLOT_COUNT := 3
const BACKUP_SUFFIX := ".bak"
const TEMP_SUFFIX := ".tmp"

static func save_state(state: GameState, path: String = DEFAULT_PATH) -> bool:
	if state == null:
		return false
	var payload := state.to_dict()
	if not GameState.is_valid_dict(payload):
		return false
	var temp_path := path + TEMP_SUFFIX
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var check := _read_payload(temp_path)
	if str(check["error"]) != "" or not GameState.is_valid_dict(check["data"]):
		_remove_path(temp_path)
		return false
	var target := ProjectSettings.globalize_path(path)
	var temp := ProjectSettings.globalize_path(temp_path)
	var backup := ProjectSettings.globalize_path(path + BACKUP_SUFFIX)
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + BACKUP_SUFFIX):
			DirAccess.remove_absolute(backup)
		if DirAccess.copy_absolute(target, backup) != OK:
			_remove_path(temp_path)
			return false
	if DirAccess.rename_absolute(temp, target) != OK:
		DirAccess.remove_absolute(target)
		if DirAccess.rename_absolute(temp, target) != OK:
			_remove_path(temp_path)
			return false
	return true

static func load_state_report(path: String = DEFAULT_PATH) -> Dictionary:
	var primary := _load_single(path)
	if primary["state"] != null:
		return {"state": primary["state"], "error": "", "recovered": false}
	var backup := _load_single(path + BACKUP_SUFFIX)
	if backup["state"] != null:
		return {"state": backup["state"], "error": "", "recovered": true}
	var error := str(primary["error"])
	if error == "missing":
		error = str(backup["error"])
	return {"state": null, "error": error, "recovered": false}

static func load_state(path: String = DEFAULT_PATH) -> GameState:
	return load_state_report(path)["state"] as GameState

static func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP_SUFFIX)

static func slot_path(slot: int, directory: String = CAREER_DIR) -> String:
	return "%s/career_%d.json" % [directory, slot]

static func save_career(state: GameState, slot: int, directory: String = CAREER_DIR) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	return save_state(state, slot_path(slot, directory))

static func load_career(slot: int, directory: String = CAREER_DIR) -> GameState:
	return load_state(slot_path(slot, directory))

static func delete_career(slot: int, directory: String = CAREER_DIR) -> bool:
	var path := slot_path(slot, directory)
	var removed := false
	for suffix in ["", TEMP_SUFFIX, BACKUP_SUFFIX]:
		if FileAccess.file_exists(path + suffix):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix)) == OK:
				removed = true
	return removed

static func career_slots(directory: String = CAREER_DIR) -> Array:
	var slots: Array = []
	for slot in range(1, SLOT_COUNT + 1):
		var report := load_state_report(slot_path(slot, directory))
		slots.append({"slot": slot, "state": report["state"], "error": report["error"]})
	return slots

static func migrate_legacy_save(directory: String = CAREER_DIR, legacy_path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(legacy_path) or has_save(slot_path(1, directory)):
		return false
	var legacy := load_state(legacy_path)
	if legacy == null or not save_career(legacy, 1, directory):
		return false
	_remove_path(legacy_path)
	return true

static func _load_single(path: String) -> Dictionary:
	var payload := _read_payload(path)
	if str(payload["error"]) != "":
		return {"state": null, "error": str(payload["error"])}
	var data: Dictionary = payload["data"]
	var version_value = data.get("version", 0)
	if not GameState._is_number(version_value):
		return {"state": null, "error": "corrupt"}
	var version := int(version_value)
	if version != GameState.SAVE_VERSION:
		var migrated := _migrate(data, version)
		if migrated.is_empty():
			return {"state": null, "error": "unsupported_version"}
		data = migrated
	if not GameState.is_valid_dict(data):
		return {"state": null, "error": "invalid"}
	return {"state": GameState.from_dict(data), "error": ""}

static func _read_payload(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"data": {}, "error": "missing"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"data": {}, "error": "unreadable"}
	var text := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {"data": {}, "error": "corrupt"}
	if typeof(parser.data) != TYPE_DICTIONARY:
		return {"data": {}, "error": "corrupt"}
	return {"data": parser.data, "error": ""}

static func _migrate(data: Dictionary, version: int) -> Dictionary:
	var migrated := data.duplicate(true)
	match version:
		0:
			migrated["version"] = 1
			return migrated
		GameState.SAVE_VERSION:
			return migrated
	return {}

static func _remove_path(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
