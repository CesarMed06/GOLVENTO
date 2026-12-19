class_name SaveManager
extends RefCounted

const DEFAULT_PATH := "user://golvento_save.json"
const CAREER_DIR := "user://careers"
const SLOT_COUNT := 3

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

static func slot_path(slot: int, directory: String = CAREER_DIR) -> String:
	return "%s/career_%d.json" % [directory, slot]

static func save_career(state: GameState, slot: int, directory: String = CAREER_DIR) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	return save_state(state, slot_path(slot, directory))

static func load_career(slot: int, directory: String = CAREER_DIR) -> GameState:
	return load_state(slot_path(slot, directory))

static func delete_career(slot: int, directory: String = CAREER_DIR) -> bool:
	var path := slot_path(slot, directory)
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK

static func career_slots(directory: String = CAREER_DIR) -> Array:
	var slots: Array = []
	for slot in range(1, SLOT_COUNT + 1):
		slots.append({"slot": slot, "state": load_career(slot, directory)})
	return slots

static func migrate_legacy_save(directory: String = CAREER_DIR, legacy_path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(legacy_path) or FileAccess.file_exists(slot_path(1, directory)):
		return false
	var legacy := load_state(legacy_path)
	if legacy == null or not save_career(legacy, 1, directory):
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path))
	return true
