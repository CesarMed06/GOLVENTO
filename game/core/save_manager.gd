class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://golvento_save.json"

static func save_state(state: GameState, path: String = DEFAULT_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state.to_dict(), "\t"))
	file.close()
	return true

static func load_state(path: String = DEFAULT_PATH) -> GameState:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != GameState.SAVE_VERSION:
		return null
	return GameState.from_dict(data)

static func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)
