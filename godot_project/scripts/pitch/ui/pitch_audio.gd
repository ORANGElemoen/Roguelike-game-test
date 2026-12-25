class_name PitchAudio
extends RefCounted
## Forwards the pitch screens' sounds to the Audio autoload (AudioManager).
## The pitch scripts call this instead of naming Audio, because the test
## runners compile them with --script, where autoload names aren't known.


static func _node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null(^"Audio")


## Plays a sound effect. [param key] may leave off "sfx/" (the pitch
## screens name sounds by their short names). Until 25 Dec 2026 the short
## name went to AudioManager as it was, which finds no file, so every v0.3
## pitch sound was silent.
static func sfx(key: String, pitch: float = 1.0, db: float = 0.0, min_gap: float = 0.0) -> void:
	var au := _node()
	if au != null and au.has_method("sfx"):
		au.call("sfx", full_key(key), pitch, db, min_gap)


static func full_key(key: String) -> String:
	return key if "/" in key else "sfx/" + key


static func play_music(key: String) -> void:
	var au := _node()
	if au != null and au.has_method("play_music"):
		au.call("play_music", key)


static func play_sting(key: String) -> void:
	var au := _node()
	if au != null and au.has_method("play_sting"):
		au.call("play_sting", key)


## How much the climbing music's second layer plays (0..1).
static func set_intensity(t: float) -> void:
	var au := _node()
	if au != null and au.has_method("set_intensity"):
		au.call("set_intensity", t)
