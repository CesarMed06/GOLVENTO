class_name Sfx
extends RefCounted

const SOUNDS := {
	"click": preload("res://assets/audio/sfx/click.wav"),
	"whistle": preload("res://assets/audio/sfx/whistle.wav"),
	"goal": preload("res://assets/audio/sfx/goal.wav"),
	"kick": preload("res://assets/audio/sfx/kick.wav"),
	"save": preload("res://assets/audio/sfx/save.wav"),
	"miss": preload("res://assets/audio/sfx/miss.wav"),
}

static var _pool: Array[AudioStreamPlayer] = []
static var _cursor: int = 0

static func play(sound: String) -> void:
	GameSettings.ensure_loaded()
	if not GameSettings.sound_enabled:
		return
	var stream := SOUNDS.get(sound) as AudioStream
	if stream == null:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	if _pool.is_empty() or not is_instance_valid(_pool[0]) or _pool[0].get_parent() == null:
		_pool.clear()
		for _index in range(4):
			var player := AudioStreamPlayer.new()
			tree.root.add_child(player)
			_pool.append(player)
		_cursor = 0
	var active := _pool[_cursor]
	_cursor = (_cursor + 1) % _pool.size()
	active.stream = stream
	active.volume_db = linear_to_db(clampf(GameSettings.sound_volume, 0.01, 1.0))
	active.play()
