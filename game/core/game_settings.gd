class_name GameSettings
extends RefCounted

const PATH := "user://settings.cfg"

static var sound_enabled: bool = true
static var sound_volume: float = 0.65
static var fullscreen: bool = false
static var _loaded: bool = false

static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()

static func load_settings(path: String = PATH) -> void:
	_loaded = true
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	sound_enabled = bool(config.get_value("audio", "sound_enabled", true))
	sound_volume = clampf(float(config.get_value("audio", "sound_volume", 0.65)), 0.0, 1.0)
	fullscreen = bool(config.get_value("video", "fullscreen", false))

static func save_settings(path: String = PATH) -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "sound_enabled", sound_enabled)
	config.set_value("audio", "sound_volume", sound_volume)
	config.set_value("video", "fullscreen", fullscreen)
	return config.save(path) == OK
